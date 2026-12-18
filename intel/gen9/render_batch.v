module gen9

import drm

// Deferred 3D command batching: accumulates multiple draw calls into one
// render-ring batch with bump-allocated surface state, dynamic state, and
// vertex pools. Emits PIPELINE_SELECT + STATE_BASE_ADDRESS + URB + VF layout
// once per batch instead of once per draw, cutting execbuffer2 syscalls and
// GEM BO allocations dramatically under multi-draw workloads (mvcon, glamor).

const batch_pool_surf_size = u64(65536) // 64 KiB (~256 draws of 256B surface state)
const batch_pool_dyn_size = u64(65536) // 64 KiB (~200 draws of 320B dynamic state)
const batch_pool_vbo_size = u64(1048576) // 1 MiB (~21,845 vertices per batch)
const batch_cmd_size = u64(65536) // 64 KiB command buffer

struct PendingReloc {
	bo            &drm.Buffer
	offset        u32
	target        &drm.Buffer
	target_offset u32
	read_domain   u32
	write_domain  u32
}

struct RenderBatch {
mut:
	active       bool
	mgr_ptr      voidptr
	mgr          &drm.Bufmgr = unsafe { nil }
	batch        Batch
	surf_buf     drm.Buffer
	surf_data    []u32
	surf_relocs  []Reloc
	dyn_buf      drm.Buffer
	dyn_data     []u32
	vbo_buf      drm.Buffer
	vbo_ptr      voidptr
	vbo_used     u64
	vbo_capacity u64
	held_bos     []drm.Buffer
	draw_count   int
	last_rt_ptr  voidptr
}

__global g_render_batch = RenderBatch{}

// Keep the underlying BO alive through submission without allocating a
// separate heap object for each binding.
fn (mut rb RenderBatch) hold_bo(b &drm.Buffer) {
	b.ref()
	rb.held_bos << *b
}

fn (mut rb RenderBatch) reset_resources() {
	if !rb.active {
		return
	}
	rb.batch.release()
	rb.batch.words.clear()
	rb.batch.relocs.clear()
	if rb.vbo_ptr != unsafe { nil } {
		rb.vbo_buf.unmap() or {}
		rb.vbo_ptr = unsafe { nil }
	}
	rb.vbo_buf.unref()
	rb.surf_buf.unref()
	rb.dyn_buf.unref()
	for b in rb.held_bos {
		b.unref()
	}
	rb.held_bos.clear()
	rb.surf_data.clear()
	rb.surf_relocs.clear()
	rb.dyn_data.clear()
	rb.vbo_used = 0
	rb.draw_count = 0
	rb.last_rt_ptr = unsafe { nil }
	rb.active = false
}

fn (mut rb RenderBatch) begin(mgr &drm.Bufmgr, vbo_size u64) ! {
	cache := get_shader_cache(mgr)!
	cmd_buf := mgr.alloc('mesa-v 3d batch', batch_cmd_size, 64)!
	surf_buf := mgr.alloc('mesa-v surf pool', batch_pool_surf_size, 4096) or {
		cmd_buf.unref()
		return err
	}
	dyn_buf := mgr.alloc('mesa-v dyn pool', batch_pool_dyn_size, 4096) or {
		cmd_buf.unref()
		surf_buf.unref()
		return err
	}
	vbo_buf := mgr.alloc('mesa-v vbo pool', vbo_size, 64) or {
		cmd_buf.unref()
		surf_buf.unref()
		dyn_buf.unref()
		return err
	}
	vbo_ptr := vbo_buf.map(true) or {
		cmd_buf.unref()
		surf_buf.unref()
		dyn_buf.unref()
		vbo_buf.unref()
		return err
	}

	// reset_resources clears the CPU staging arrays, retaining their capacity.
	rb.batch.buffer = cmd_buf
	rb.batch.ring = drm.exec_render
	rb.surf_buf = surf_buf
	rb.dyn_buf = dyn_buf
	rb.vbo_buf = vbo_buf
	rb.vbo_ptr = vbo_ptr
	rb.vbo_used = 0
	rb.vbo_capacity = vbo_size
	rb.draw_count = 0
	rb.last_rt_ptr = unsafe { nil }
	rb.mgr_ptr = mgr.ptr
	rb.mgr = mgr
	rb.active = true

	// Emit one-time batch preamble: invalidate caches, select 3D pipeline,
	// set STATE_BASE_ADDRESS, URB layout, VF elements, VS, and disabled stages.
	mut b := &rb.batch
	pre_flags := pc_cs_stall | pc_vf_cache_invalidate | pc_state_cache_invalidate | pc_constant_cache_invalidate | pc_texture_cache_invalidate | pc_instruction_cache_invalidate
	emit_pipe_control(mut b, pre_flags)
	b.emit(pipeline_select_3d)
	emit_state_base_address(mut b, &rb.surf_buf, &rb.dyn_buf, &cache.instr_buf)

	b.emit(h1(so_push_constant_alloc_vs, 2))
	b.emit(2)
	b.emit(h1(so_push_constant_alloc_ps, 2))
	b.emit((u32(2) << 16) | 2)
	vs_entries := u32(64)
	vs_start := u32(4)
	empty_start := u32(5)
	b.emit(h(so_urb_vs, 2))
	b.emit(vs_entries | (vs_start << 25))
	b.emit(h(so_urb_hs, 2))
	b.emit(empty_start << 25)
	b.emit(h(so_urb_ds, 2))
	b.emit(empty_start << 25)
	b.emit(h(so_urb_gs, 2))
	b.emit(empty_start << 25)

	emit_vertex_elements(mut b)
	b.emit(h(so_vf, 2))
	b.emit(0)
	b.emit(h(so_vf_instancing, 3))
	b.emit(0)
	b.emit(0)
	b.emit(h(so_vf_topology, 2))
	b.emit(4) // TRILIST

	emit_vs(mut b, 0)
	emit_disabled_stages(mut b)

	b.emit(h(so_clip, 4))
	b.emit(u32(1) << 10)
	b.emit((u32(1) << 31) | (u32(1) << 28) | (u32(1) << 26))
	b.emit(0)
	b.emit(h(so_sf, 4))
	b.emit((u32(1) << 1) | (u32(1) << 10))
	b.emit(0)
	b.emit(0)
	b.emit(h(so_wm, 2))
	b.emit((u32(1) << 31) | (u32(1) << 11))
	b.emit(h(so_wm_hz_op, 5))
	b.emit(0)
	b.emit(0)
	b.emit(0)
	b.emit(0)
	b.emit(h(so_multisample, 2))
	b.emit(0)
	b.emit(h(so_sample_mask, 2))
	b.emit(1)
}

#include "@VMODROOT/gl/trace_gl.h"

fn C.mv_trace_enabled() int
fn C.mv_trace(fmt &char, ...)

fn trace_cstr(s string) &char {
	return &char(s.str)
}

pub fn flush_render_batch() ! {
	if !g_render_batch.active || g_render_batch.draw_count == 0 {
		g_render_batch.reset_resources()
		return
	}
	mut rb := &g_render_batch
	defer {
		rb.reset_resources()
	}
	if C.mv_trace_enabled() != 0 {
		C.mv_trace(c'flush: draws=%d surf=%d dyn=%d vbo=%d cmd=%d bytes', rb.draw_count,
			rb.surf_data.len * 4, rb.dyn_data.len * 4, int(rb.vbo_used), rb.batch.words.len * 4)
	}

	// Unmap VBO pool before submission.
	if rb.vbo_ptr != unsafe { nil } {
		rb.vbo_buf.unmap()!
		rb.vbo_ptr = unsafe { nil }
	}

	// Upload surface state pool and emit its relocations BEFORE batch submission
	// (libdrm requires target BO relocs to be registered prior to batch relocs).
	if rb.surf_data.len > 0 {
		rb.surf_buf.write(rb.surf_data.data, u64(rb.surf_data.len * 4))!
		for r in rb.surf_relocs {
			rb.surf_buf.emit_reloc(r.offset, r.target, r.target_offset, r.read_domain, r.write_domain)!
		}
	}
	if rb.dyn_data.len > 0 {
		rb.dyn_buf.write(rb.dyn_data.data, u64(rb.dyn_data.len * 4))!
	}

	emit_pipe_control(mut rb.batch, pc_cs_stall | pc_render_target_cache_flush | pc_depth_cache_flush | pc_dc_flush_enable)
	rb.batch.finish()
	rb.batch.submit() or {
		C.mv_trace(c'flush: SUBMIT FAILED: %s', trace_cstr(err.msg()))
		return err
	}
	C.mv_trace(c'flush: submitted ok')
}

// reserve_batch_space makes sure the batch is active with room for a draw of
// `count` vertices, flushing/starting as needed. Returns the mapped VBO
// pointer where the caller writes its vertices (12 f32 per vertex).
pub fn reserve_batch_space(mgr &drm.Bufmgr, target &drm.Buffer, count int, textured bool, tex_ptr voidptr, masked bool, mask_ptr voidptr) !voidptr {
	_ = target
	vbo_bytes := u64(count) * 48
	mut rb := &g_render_batch
	need_flush := rb.active && (rb.mgr_ptr != mgr.ptr
		|| u64((rb.surf_data.len + 64) * 4) > batch_pool_surf_size
		|| u64((rb.dyn_data.len + 96) * 4) > batch_pool_dyn_size
		|| rb.vbo_used + vbo_bytes > rb.vbo_capacity
		|| u64((rb.batch.words.len + 128) * 4) > batch_cmd_size
		|| (textured && tex_ptr == rb.last_rt_ptr)
		|| (masked && mask_ptr == rb.last_rt_ptr))
	if need_flush {
		flush_render_batch()!
	}
	if !rb.active {
		// Size the pool to the draw so large meshes never write past its end.
		pool := if vbo_bytes > batch_pool_vbo_size { vbo_bytes } else { batch_pool_vbo_size }
		rb.begin(mgr, pool)!
	}
	return unsafe { voidptr(&u8(rb.vbo_ptr) + rb.vbo_used) }
}

// Enqueue a 3D triangle draw whose vertices were already written into the
// batch VBO pool by the caller (after reserve_batch_space).
pub fn enqueue_triangles_prepared(mgr &drm.Bufmgr, target &drm.Buffer, width u32, height u32, pitch u32, state DrawState, count int) ! {
	if width == 0 || height == 0 {
		return error('gen9: invalid target size')
	}
	if state.viewport[2] <= 0 || state.viewport[3] <= 0 {
		return error('gen9: empty viewport')
	}
	if count < 3 {
		return error('gen9: triangle draw needs at least 3 vertices')
	}
	vbo_bytes := u64(count) * 48

	textured := state.textured && state.tex_bo != unsafe { nil } && state.tex_width > 0 && state.tex_height > 0
	masked := textured && state.masked && state.mask_bo != unsafe { nil } && state.mask_width > 0 && state.mask_height > 0

	mut sc_min_x := u32(0)
	mut sc_min_y := u32(0)
	mut sc_max_x := width - 1
	mut sc_max_y := height - 1
	if state.scissor_enabled {
		ok, sx0, sy0, sx1, sy1 := clamp_scissor_rect(width, height, state.scissor, state.y_flip)
		if !ok {
			return
		}
		sc_min_x = sx0
		sc_min_y = sy0
		sc_max_x = sx1
		sc_max_y = sy1
	}

	// Reservation already performed all flushes before the caller wrote vertices.
	mut rb := &g_render_batch

	// Flush RT + depth caches between draws when switching targets or depth state.
	if rb.draw_count > 0 {
		emit_pipe_control(mut rb.batch, pc_cs_stall | pc_depth_cache_flush | pc_render_target_cache_flush | pc_dc_flush_enable | pc_texture_cache_invalidate)
	}
	rb.last_rt_ptr = target.ptr
	has_depth := state.depth_bo != unsafe { nil } && state.depth_pitch > 0
	if has_depth {
		rb.hold_bo(state.depth_bo)
	}

	cache := get_shader_cache(mgr)!
	ps_off := if masked {
		cache.ps_src_mask_off
	} else if textured && state.tex_layers != 0 {
		cache.ps_array_off
	} else if textured {
		cache.ps_tex_off
	} else {
		cache.ps_attr_off
	}

	// Bump-allocate surface state (64-byte aligned): SS0, SS1, SS2, BT (64 dwords = 256 bytes).
	for (rb.surf_data.len * 4) % 64 != 0 {
		rb.surf_data << 0
	}
	surf_base := u32(rb.surf_data.len * 4)
	ss_rt := make_surface_state(target, state.rt_format, width, height, pitch, scs_rgba)
	for i in 0 .. 16 {
		rb.surf_data << ss_rt[i]
	}
	if textured {
		ss_tex := make_texture_surface_state(state)
		for i in 0 .. 16 {
			rb.surf_data << ss_tex[i]
		}
	} else {
		for _ in 0 .. 16 {
			rb.surf_data << 0
		}
	}
	if masked {
		ss_mask := make_surface_state(state.mask_bo, state.mask_format, state.mask_width, state.mask_height, state.mask_pitch, state.mask_scs)
		for i in 0 .. 16 {
			rb.surf_data << ss_mask[i]
		}
	} else {
		for _ in 0 .. 16 {
			rb.surf_data << 0
		}
	}
	bt_off := surf_base + 192
	rb.surf_data << surf_base // BTI 0 -> SS0
	rb.surf_data << surf_base + 64 // BTI 1 -> SS1
	rb.surf_data << surf_base + 128 // BTI 2 -> SS2
	rb.surf_data << 0

	// Retain BO references until flush so destroyed textures/FBOs stay valid for relocs.
	// Reloc targets use the ORIGINAL drm.Buffer (libdrm keeps its own ref while
	// relocs are alive; the held copies only pin our V-side refs until flush).
	rb.hold_bo(target)
	rb.surf_relocs << Reloc{
		offset:        surf_base + 32
		target:        target
		target_offset: 0
		read_domain:   drm.domain_render
		write_domain:  drm.domain_render
	}
	if textured {
		rb.hold_bo(state.tex_bo)
		rb.surf_relocs << Reloc{
			offset:        surf_base + 96
			target:        state.tex_bo
			target_offset: 0
			read_domain:   drm.domain_sampler
			write_domain:  0
		}
	}
	if masked {
		rb.hold_bo(state.mask_bo)
		rb.surf_relocs << Reloc{
			offset:        surf_base + 160
			target:        state.mask_bo
			target_offset: 0
			read_domain:   drm.domain_sampler
			write_domain:  0
		}
	}

	// Bump-allocate dynamic state (64-byte aligned, 320 bytes).
	for (rb.dyn_data.len * 4) % 64 != 0 {
		rb.dyn_data << 0
	}
	dyn_base := u32(rb.dyn_data.len * 4)
	dyn_words := make_dynamic_state(width, height, state, sc_min_x, sc_min_y, sc_max_x, sc_max_y)
	for w in dyn_words {
		rb.dyn_data << w
	}

	// Vertex data was written by the caller into this batch VBO slice.
	vbo_off := u32(rb.vbo_used)
	rb.vbo_used += vbo_bytes

	// Emit per-draw state + 3DPRIMITIVE into the shared command buffer.
	mut b := &rb.batch
	b.emit(h(so_vertex_buffers, 5))
	b.emit((u32(48) & 0xfff) | (u32(1) << 14))
	b.emit_address(&rb.vbo_buf, vbo_off, drm.domain_render, 0)
	b.emit(u32(vbo_bytes))

	num_attrs := if textured { u32(2) } else { u32(1) }
	b.emit(h(so_sbe, 6))
	b.emit((u32(1) << 5) | (u32(1) << 11) | (u32(1) << 21) | (num_attrs << 22) | (u32(1) << 28) | (u32(1) << 29))
	b.emit(0)
	b.emit(0)
	b.emit(if textured { u32(0x0f) } else { u32(3) })
	b.emit(0)
	b.emit(h(so_sbe_swiz, 11))
	b.emit(u32(1) << 16)
	for _ in 0 .. 9 {
		b.emit(0)
	}

	b.emit(h(so_viewport_sf_clip, 2))
	b.emit(dyn_base + 192)
	b.emit(h(so_viewport_cc, 2))
	b.emit(dyn_base + 128)
	b.emit(h(so_scissor_state_pointers, 2))
	b.emit(dyn_base + 256)
	b.emit(h1(so_drawing_rectangle, 4))
	b.emit((sc_min_y << 16) | sc_min_x)
	b.emit((sc_max_y << 16) | sc_max_x)
	b.emit(0)

	emit_ps(mut b, ps_off, textured, masked)
	emit_ps_fragment_state(mut b, state)
	b.emit(h(so_cc_state_pointers, 2))
	b.emit((dyn_base + 64) | 1)
	b.emit(h(so_blend_state_pointers, 2))
	b.emit(dyn_base | 1)

	emit_raster(mut b, state)
	emit_wm_depth_stencil(mut b, state, has_depth)
	if has_depth {
		emit_depth_buffer(mut b, state.depth_bo, width, height, state.depth_pitch)
	} else {
		emit_depth_buffer(mut b, unsafe { nil }, width, height, 0)
	}

	b.emit(h(so_binding_table_pointers_ps, 2))
	b.emit(bt_off)
	b.emit(h(so_sampler_state_pointers_ps, 2))
	b.emit(if textured { dyn_base + 288 } else { u32(0) })

	b.emit(gfxpipe_header(3, 3, 0, 5))
	b.emit(4)
	b.emit(u32(count))
	b.emit(0)
	b.emit(1)
	b.emit(0)
	b.emit(0)

	rb.draw_count++
}

// Enqueue a 3D triangle draw into the deferred render batch.
pub fn enqueue_triangles_state(mgr &drm.Bufmgr, target &drm.Buffer, width u32, height u32, pitch u32, state DrawState, vertices []Vertex) ! {
	if width == 0 || height == 0 {
		return error('gen9: invalid target size')
	}
	if state.viewport[2] <= 0 || state.viewport[3] <= 0 {
		return error('gen9: empty viewport')
	}
	count := (vertices.len / 3) * 3
	if count < 3 {
		return error('gen9: triangle draw needs at least 3 vertices')
	}
	vbo_bytes := u64(count) * 48
	// Very large single draws (> 1 MiB vertices) fall back to immediate path.
	if vbo_bytes > batch_pool_vbo_size {
		flush_render_batch()!
		draw_triangles_state(mgr, target, width, height, pitch, state, vertices)!
		return
	}
	textured := state.textured && state.tex_bo != unsafe { nil } && state.tex_width > 0 && state.tex_height > 0
	masked := textured && state.masked && state.mask_bo != unsafe { nil } && state.mask_width > 0 && state.mask_height > 0
	vbo := reserve_batch_space(mgr, target, count, textured,
		if state.tex_bo != unsafe { nil } { state.tex_bo.ptr } else { unsafe { nil } }, masked,
		if state.mask_bo != unsafe { nil } { state.mask_bo.ptr } else { unsafe { nil } })!
	unsafe {
		mut dst := &f32(vbo)
		for i in 0 .. count {
			v := vertices[i]
			base := i * 12
			dst[base + 0] = v.x
			dst[base + 1] = v.y
			dst[base + 2] = v.z
			dst[base + 3] = v.w
			dst[base + 4] = v.r
			dst[base + 5] = v.g
			dst[base + 6] = v.b
			dst[base + 7] = v.a
			dst[base + 8] = v.u
			dst[base + 9] = v.v
			dst[base + 10] = v.u2
			dst[base + 11] = v.v2
		}
	}
	enqueue_triangles_prepared(mgr, target, width, height, pitch, state, count)!
}

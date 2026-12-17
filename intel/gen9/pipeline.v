module gen9

import drm
import math

// Gen9.SurfaceFormat R8G8B8A8_UNORM, matching the OpenGL RGBA8 pbuffer.
pub const surface_format_rgba8 = u32(0x0c7)

pub struct Vertex {
pub mut:
	x f32
	y f32
	z f32
	w f32
	r f32
	g f32
	b f32
	a f32
}

// 3D command sub-opcodes (Gen9, from Mesa gen9.xml).
const so_vs = u32(16)
const so_hs = u32(27)
const so_ds = u32(29)
const so_gs = u32(17)
const so_te = u32(28)
const so_streamout = u32(30)
const so_ps = u32(32)
const so_ps_extra = u32(79)
const so_ps_blend = u32(77)
const so_sbe = u32(31)
const so_sbe_swiz = u32(81)
const so_sf = u32(19)
const so_raster = u32(80)
const so_wm = u32(20)
const so_wm_depth_stencil = u32(78)
const so_clip = u32(18)
const so_vf = u32(12)
const so_vf_instancing = u32(73)
const so_vf_topology = u32(75)
const so_multisample = u32(13)
const so_sample_mask = u32(24)
const so_depth_buffer = u32(5)
const so_urb_vs = u32(48)
const so_urb_hs = u32(49)
const so_urb_ds = u32(50)
const so_urb_gs = u32(51)
const so_vertex_buffers = u32(8)
const so_vertex_elements = u32(9)
const so_binding_table_pointers_ps = u32(42)
const so_sampler_state_pointers_ps = u32(47)
const so_viewport_sf_clip = u32(33)
const so_viewport_cc = u32(35)
const so_cc_state_pointers = u32(14)
const so_blend_state_pointers = u32(36)
const so_drawing_rectangle = u32(0)
const so_push_constant_alloc_vs = u32(18)
const so_push_constant_alloc_ps = u32(22)

const pc_state_cache_invalidate = u32(1) << 2
const pc_constant_cache_invalidate = u32(1) << 3
const pc_vf_cache_invalidate = u32(1) << 4
const pc_dc_flush_enable = u32(1) << 5
const pc_instruction_cache_invalidate = u32(1) << 11
const pc_render_target_cache_flush = u32(1) << 12
const pc_cs_stall = u32(1) << 20

const pipeline_select_3d = u32(0x69040300)

fn gfxpipe_header(pipeline u32, opcode u32, subop u32, length u32) u32 {
	return u32(0x60000000) | ((pipeline & 3) << 27) | ((opcode & 7) << 24) | ((subop & 0xff) << 16) | (length & 0xffff)
}

fn h(subop u32, total u32) u32 {
	return gfxpipe_header(3, 0, subop, total - 2)
}

fn h1(subop u32, total u32) u32 {
	return gfxpipe_header(3, 1, subop, total - 2)
}

fn fbits(v f32) u32 {
	return math.f32_bits(v)
}

fn emit_pipe_control(mut b Batch, flags u32) {
	b.emit(gfxpipe_header(3, 2, 0, 4)) // 6 dwords
	b.emit(flags)
	b.emit(0) // address low
	b.emit(0) // address high
	b.emit(0) // immediate low
	b.emit(0) // immediate high
}

fn emit_state_base_address(mut b Batch, surf &drm.Buffer, dyn &drm.Buffer, instr &drm.Buffer) {
	b.emit(gfxpipe_header(0, 1, 1, 17)) // 19 dwords (Gen9 STATE_BASE_ADDRESS)
	// General state base: disabled base, modify enable set, MOCS 0.
	b.emit(1)
	b.emit(0)
	b.emit(0) // stateless data port MOCS
	// Surface state base.
	b.emit_address(surf, 1, drm.domain_render, 0)
	// Dynamic state base.
	b.emit_address(dyn, 1, drm.domain_render, 0)
	// Indirect object base: disabled.
	b.emit(0)
	b.emit(0)
	// Instruction state base.
	b.emit_address(instr, 1, drm.domain_render, 0)
	// Buffer sizes: 0xfffff pages, modify enable set.
	size_word := (u32(0xfffff) << 12) | 1
	b.emit(size_word) // general state
	b.emit(size_word) // dynamic state
	b.emit(size_word) // indirect object
	b.emit(size_word) // instruction
	// Bindless surface state base/size: disabled.
	b.emit(0)
	b.emit(0)
	b.emit(0)
}

fn make_surface_state(target &drm.Buffer, width u32, height u32, pitch u32) [16]u32 {
	mut s := [16]u32{}
	// SURFTYPE_2D, R8G8B8A8_UNORM, HALIGN_4/VALIGN_4, linear tile mode.
	s[0] = (u32(1) << 29) | (surface_format_rgba8 << 18) | (u32(1) << 16) | (u32(1) << 14)
	s[2] = ((width - 1) & 0x3fff) | (((height - 1) & 0x3fff) << 16)
	s[3] = (pitch - 1) & 0x3ffff
	// Identity RGBA shader channel selects.
	s[7] = (u32(7) << 16) | (u32(6) << 19) | (u32(5) << 22) | (u32(4) << 25)
	// Surface Base Address (DW8/DW9); prefilled for libdrm's presumed_offset
	// optimization and patched by the execbuffer relocation.
	addr := target.offset64()
	s[8] = u32(addr & 0xffffffff)
	s[9] = u32(addr >> 32)
	return s
}

fn make_dynamic_state(height u32, viewport [4]int) []u32 {
	mut d := []u32{len: 64} // 256 bytes
	// BLEND_STATE at offset 0 (3 dwords): header + one opaque entry.
	d[0] = 0
	d[1] = 0
	d[2] = (u32(1) << 0) | (u32(1) << 1) | (u32(2) << 2)
	// COLOR_CALC_STATE at offset 64: 6 zero dwords.
	// CC_VIEWPORT at offset 128: min depth 0.0, max depth 1.0.
	d[32] = fbits(0.0)
	d[33] = fbits(1.0)
	// SF_CLIP_VIEWPORT at offset 192: NDC -> screen, Y flipped. The GL
	// viewport origin is bottom-left; convert it to the surface's top-left.
	x0 := f32(viewport[0])
	y0 := f32(height) - (f32(viewport[1]) + f32(viewport[3]))
	vw := f32(viewport[2])
	vh := f32(viewport[3])
	d[48] = fbits(vw * 0.5)
	d[49] = fbits(-vh * 0.5)
	d[50] = fbits(1.0)
	d[51] = fbits(x0 + vw * 0.5)
	d[52] = fbits(y0 + vh * 0.5)
	d[53] = fbits(0.0)
	d[56] = fbits(-16.0)
	d[57] = fbits(16.0)
	d[58] = fbits(-16.0)
	d[59] = fbits(16.0)
	d[60] = fbits(x0)
	d[61] = fbits(x0 + vw - 1.0)
	d[62] = fbits(y0)
	d[63] = fbits(y0 + vh - 1.0)
	return d
}

fn emit_vertex_buffers(mut b Batch, vbo &drm.Buffer, pitch u32, size u32) {
	b.emit(h(so_vertex_buffers, 5))
	b.emit((pitch & 0xfff) | (u32(1) << 14)) // index 0, address modify enable, MOCS 0
	b.emit_address(vbo, 0, drm.domain_render, 0)
	b.emit(size)
}

fn emit_vertex_elements(mut b Batch) {
	b.emit(h(so_vertex_elements, 5))
	// Element 0: position, R32G32B32A32_FLOAT (format 0), offset 0, buffer 0.
	b.emit(u32(1) << 25)
	b.emit((u32(1) << 28) | (u32(1) << 24) | (u32(1) << 20) | (u32(1) << 16))
	// Element 1: colour, same format, offset 16 bytes, buffer 0.
	b.emit((u32(1) << 25) | 16)
	b.emit((u32(1) << 28) | (u32(1) << 24) | (u32(1) << 20) | (u32(1) << 16))
}

fn emit_vs(mut b Batch, kernel_off u32) {
	b.emit(h(so_vs, 9))
	b.emit(kernel_off)
	b.emit(0)
	b.emit(0) // exception/binding/sampler flags
	b.emit(0)
	b.emit(0) // scratch space
	b.emit((u32(2) << 11) | (u32(2) << 20)) // URB read length 2, dispatch GRF start 2
	b.emit(u32(1) | (u32(1) << 2) | (u32(1) << 10) | (u32(63) << 23)) // enable, SIMD8, stats, 64 threads
	b.emit(u32(2) << 16) // vertex URB output length 2
}

fn emit_disabled_stages(mut b Batch) {
	b.emit(h(so_hs, 9))
	for _ in 0 .. 8 {
		b.emit(0)
	}
	b.emit(h(so_ds, 11))
	for _ in 0 .. 10 {
		b.emit(0)
	}
	b.emit(h(so_gs, 10))
	for _ in 0 .. 9 {
		b.emit(0)
	}
	b.emit(h(so_te, 4))
	for _ in 0 .. 3 {
		b.emit(0)
	}
	b.emit(h(so_streamout, 5))
	for _ in 0 .. 4 {
		b.emit(0)
	}
}

fn emit_ps(mut b Batch, kernel_off u32) {
	b.emit(h(so_ps, 12))
	b.emit(kernel_off)
	b.emit(0)
	// Binding table entry count 1, sampler count 0.
	b.emit(u32(1) << 18)
	b.emit(0)
	b.emit(0) // scratch
	b.emit(u32(1) | (u32(63) << 23)) // 8 pixel dispatch, 64 threads
	b.emit(u32(4) << 16) // dispatch GRF start for constant/setup data
	b.emit(0)
	b.emit(0) // kernel 1
	b.emit(0)
	b.emit(0) // kernel 2
}

// Draws the vertices as a triangle list into the linear R8G8B8A8 target with a
// constant colour. The caller must wait on the target BO before reading it.
pub fn draw_triangles(mgr &drm.Bufmgr, target &drm.Buffer, width u32, height u32, pitch u32, viewport [4]int, vertices []Vertex) ! {
	if width == 0 || height == 0 {
		return error('gen9: invalid target size')
	}
	if viewport[2] <= 0 || viewport[3] <= 0 {
		return error('gen9: empty viewport')
	}
	count := (vertices.len / 3) * 3
	if count < 3 {
		return error('gen9: triangle draw needs at least 3 vertices')
	}

	// Shader code: VS at offset 0, PS at the next 64-byte boundary.
	instr_buf := mgr.alloc('mesa-v instructions', 4096, 4096)!
	defer {
		instr_buf.unref()
	}
	vs := build_vs_kernel()
	ps := build_ps_attr_kernel()
	mut code := []u32{}
	for word in vs {
		code << word
	}
	for code.len * 4 % 64 != 0 {
		code << 0
	}
	ps_off := u32(code.len * 4)
	for word in ps {
		code << word
	}
	instr_buf.write(code.data, u64(code.len * 4))!

	// Surface state + single-entry binding table at offset 64.
	surf_buf := mgr.alloc('mesa-v surface state', 4096, 4096)!
	defer {
		surf_buf.unref()
	}
	ss := make_surface_state(target, width, height, pitch)
	mut surf_words := []u32{len: 17}
	for i in 0 .. 16 {
		surf_words[i] = ss[i]
	}
	surf_words[16] = 0 // binding table entry 0 -> surface state offset 0
	surf_buf.write(surf_words.data, u64(surf_words.len * 4))!
	// The surface state's base address points at the render target. Emit this
	// relocation before the batch references surf_buf (libdrm forbids adding a
	// reloc to an object already used as a relocation target).
	surf_buf.emit_reloc(32, target, 0, drm.domain_render, drm.domain_render)!

	// Dynamic state: blend, colour calc, CC viewport, SF clip viewport.
	dyn_buf := mgr.alloc('mesa-v dynamic state', 4096, 4096)!
	defer {
		dyn_buf.unref()
	}
	dyn_words := make_dynamic_state(height, viewport)
	dyn_buf.write(dyn_words.data, u64(dyn_words.len * 4))!

	// Vertex buffer: vec4 position + vec4 colour per vertex.
	vbo := mgr.alloc('mesa-v vertices', u64(count) * 32, 64)!
	defer {
		vbo.unref()
	}
	mut vwords := []u32{len: count * 8}
	for i in 0 .. count {
		v := vertices[i]
		vwords[i * 8 + 0] = fbits(v.x)
		vwords[i * 8 + 1] = fbits(v.y)
		vwords[i * 8 + 2] = fbits(v.z)
		vwords[i * 8 + 3] = fbits(v.w)
		vwords[i * 8 + 4] = fbits(v.r)
		vwords[i * 8 + 5] = fbits(v.g)
		vwords[i * 8 + 6] = fbits(v.b)
		vwords[i * 8 + 7] = fbits(v.a)
	}
	vbo.write(vwords.data, u64(vwords.len * 4))!

	mut b := new_batch(mgr)!
	defer {
		b.release()
	}
	b.ring = drm.exec_render

	// Invalidate caches and switch to the 3D pipeline.
	pre_flags := pc_cs_stall | pc_vf_cache_invalidate | pc_state_cache_invalidate | pc_constant_cache_invalidate | pc_instruction_cache_invalidate
	emit_pipe_control(mut b, pre_flags)
	b.emit(pipeline_select_3d)
	emit_state_base_address(mut b, &surf_buf, &dyn_buf, &instr_buf)

	// Push-constant regions and URB layout.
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

	// Vertex fetch.
	emit_vertex_buffers(mut b, &vbo, 32, u32(count * 32))
	emit_vertex_elements(mut b)
	b.emit(h(so_vf, 2))
	b.emit(0)
	b.emit(h(so_vf_instancing, 3))
	b.emit(0)
	b.emit(0)
	b.emit(h(so_vf_topology, 2))
	b.emit(4) // TRILIST

	// Vertex stage, disabled tessellation/geometry stages.
	emit_vs(mut b, 0)
	emit_disabled_stages(mut b)

	// Clip, setup, rasterizer, SBE, WM.
	b.emit(h(so_clip, 4))
	b.emit(u32(1) << 10) // statistics
	b.emit((u32(1) << 31) | (u32(1) << 28) | (u32(1) << 26)) // clip enable, viewport/guardband clip
	b.emit(0)
	b.emit(h(so_sf, 4))
	b.emit((u32(1) << 1) | (u32(1) << 10)) // viewport transform enable, statistics
	b.emit(0)
	b.emit(0)
	b.emit(h(so_raster, 5))
	b.emit(u32(1) << 16) // cull mode NONE
	b.emit(0)
	b.emit(0)
	b.emit(0)
	b.emit(h(so_sbe, 6))
	b.emit((u32(1) << 5) | (u32(1) << 11) | (u32(1) << 21) | (u32(1) << 22) | (u32(1) << 28) | (u32(1) << 29))
	b.emit(0) // point sprite enable
	b.emit(0) // constant interpolation off (smooth)
	b.emit(3) // attr 0 active component format = XYZW
	b.emit(0) // attrs 16-31 disabled
	b.emit(h(so_sbe_swiz, 11))
	for _ in 0 .. 10 {
		b.emit(0)
	}
	b.emit(h(so_wm, 2))
	b.emit((u32(1) << 31) | (u32(1) << 11)) // statistics + perspective pixel barycentrics

	// Viewports and drawing rectangle.
	b.emit(h(so_viewport_sf_clip, 2))
	b.emit(192) // SF_CLIP_VIEWPORT offset in dynamic state
	b.emit(h(so_viewport_cc, 2))
	b.emit(128) // CC_VIEWPORT offset in dynamic state
	b.emit(h1(so_drawing_rectangle, 4))
	b.emit(0)
	b.emit(((height - 1) << 16) | (width - 1))
	b.emit(0)

	// Pixel stage.
	emit_ps(mut b, ps_off)
	b.emit(h(so_ps_extra, 2))
	b.emit((u32(1) << 31) | (u32(1) << 8)) // pixel shader valid + attribute enable
	b.emit(h(so_ps_blend, 2))
	b.emit(u32(1) << 30) // has writeable RT
	b.emit(h(so_cc_state_pointers, 2))
	b.emit(64 | 1) // COLOR_CALC_STATE offset 64, pointer valid
	b.emit(h(so_blend_state_pointers, 2))
	b.emit(0 | 1) // BLEND_STATE offset 0, pointer valid
	b.emit(h(so_wm_depth_stencil, 4))
	b.emit(0)
	b.emit(0)
	b.emit(0)
	b.emit(h(so_multisample, 2))
	b.emit(0)
	b.emit(h(so_sample_mask, 2))
	b.emit(1)
	b.emit(h(so_depth_buffer, 8))
	b.emit(u32(7) << 29) // SURFTYPE_NULL
	for _ in 0 .. 6 {
		b.emit(0)
	}

	// Binding table and sampler state pointers.
	b.emit(h(so_binding_table_pointers_ps, 2))
	b.emit(64)
	b.emit(h(so_sampler_state_pointers_ps, 2))
	b.emit(0)

	// 3DPRIMITIVE (TRILIST, sequential vertices).
	b.emit(gfxpipe_header(3, 3, 0, 5))
	b.emit(4)
	b.emit(u32(count))
	b.emit(0)
	b.emit(1)
	b.emit(0)
	b.emit(0)

	// Flush the render target and wait for the pipeline before the batch ends.
	emit_pipe_control(mut b, pc_cs_stall | pc_render_target_cache_flush | pc_dc_flush_enable)
	b.finish()
	b.submit()!
}

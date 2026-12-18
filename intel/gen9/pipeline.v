module gen9

import drm
import math

#include "@VMODROOT/gl/gl_teximage_shim.h"

fn C.mv_fill_u32(dst voidptr, value u32, count u64)

// Gen9 SurfaceFormat constants (from Mesa ISL / gen9).
pub const surface_format_bgra8 = u32(0x0c0) // B8G8R8A8_UNORM
pub const surface_format_rgba8 = u32(0x0c7) // R8G8B8A8_UNORM
pub const surface_format_r8 = u32(0x140) // R8_UNORM

// Shader Channel Select (SCS) values in RENDER_SURFACE_STATE DW7.
// 0=ZERO, 1=ONE, 4=RED, 5=GREEN, 6=BLUE, 7=ALPHA.
pub const scs_rgba = (u32(7) << 16) | (u32(6) << 19) | (u32(5) << 22) | (u32(4) << 25)
pub const scs_alpha_from_r = (u32(4) << 16) | (u32(1) << 19) | (u32(1) << 22) | (u32(1) << 25)
pub const scs_luminance_from_r = (u32(1) << 16) | (u32(4) << 19) | (u32(4) << 22) | (u32(4) << 25)
pub const scs_red_only = (u32(1) << 16) | (u32(0) << 19) | (u32(0) << 22) | (u32(4) << 25)
pub const scs_rrrr = (u32(4) << 16) | (u32(4) << 19) | (u32(4) << 22) | (u32(4) << 25)

// Gen9 hardware 3D_Color_Buffer_Blend_Factor encodings.
pub const blend_one = u32(0x01)
pub const blend_src_color = u32(0x02)
pub const blend_src_alpha = u32(0x03)
pub const blend_dst_alpha = u32(0x04)
pub const blend_dst_color = u32(0x05)
pub const blend_zero = u32(0x11)
pub const blend_inv_src_color = u32(0x12)
pub const blend_inv_src_alpha = u32(0x13)
pub const blend_inv_dst_alpha = u32(0x14)
pub const blend_inv_dst_color = u32(0x15)

// Gen9 3D_Compare_Function encodings (matches Mesa gen9).
pub const cmp_always = u32(0)
pub const cmp_never = u32(1)
pub const cmp_less = u32(2)
pub const cmp_equal = u32(3)
pub const cmp_lequal = u32(4)
pub const cmp_greater = u32(5)
pub const cmp_notequal = u32(6)
pub const cmp_gequal = u32(7)

// Gen9 CULLMODE encodings for 3DSTATE_RASTER.
pub const cull_both = u32(0)
pub const cull_none = u32(1)
pub const cull_front = u32(2)
pub const cull_back = u32(3)

pub struct Vertex {
pub mut:
	x  f32
	y  f32
	z  f32
	w  f32
	r  f32
	g  f32
	b  f32
	a  f32
	u  f32
	v  f32
	u2 f32
	v2 f32
}

pub struct DrawState {
pub mut:
	rt_format       u32  = surface_format_rgba8
	y_flip          bool = true
	viewport        [4]int
	scissor_enabled bool
	scissor         [4]int
	blend_enabled   bool
	blend_src       u32 = blend_one
	blend_dst       u32 = blend_zero
	blend_src_alpha u32 = blend_one
	blend_dst_alpha u32 = blend_zero
	depth_test      bool
	depth_write     bool
	depth_func      u32         = cmp_less
	depth_bo        &drm.Buffer = unsafe { nil }
	depth_pitch     u32
	cull_mode       u32 = cull_none
	front_cw        bool
	textured        bool
	tex_bo          &drm.Buffer = unsafe { nil }
	tex_width       u32
	tex_height      u32
	tex_layers      u32 // Nonzero for a 2D array, including a single-layer array.
	tex_pitch       u32
	tex_format      u32 = surface_format_rgba8
	tex_scs         u32 = scs_rgba
	tex_linear      bool
	tex_clamp_s     bool = true
	tex_clamp_t     bool = true
	alpha_cutout    f32 // discard fragment alpha below this reference; zero disables it
	masked          bool
	mask_bo         &drm.Buffer = unsafe { nil }
	mask_width      u32
	mask_height     u32
	mask_pitch      u32
	mask_format     u32 = surface_format_r8
	mask_scs        u32 = scs_rrrr
	mask_linear     bool
	mask_clamp      bool = true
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
const so_clear_params = u32(4)
const pc_depth_cache_flush = u32(1) << 0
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
const so_scissor_state_pointers = u32(15)
const so_blend_state_pointers = u32(36)
const so_drawing_rectangle = u32(0)
const so_push_constant_alloc_vs = u32(18)
const so_push_constant_alloc_ps = u32(22)

const pc_state_cache_invalidate = u32(1) << 2
const pc_constant_cache_invalidate = u32(1) << 3
const pc_vf_cache_invalidate = u32(1) << 4
const pc_dc_flush_enable = u32(1) << 5
const pc_texture_cache_invalidate = u32(1) << 10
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

fn make_surface_state(target &drm.Buffer, format u32, width u32, height u32, pitch u32, scs u32) [16]u32 {
	mut s := [16]u32{}
	// SURFTYPE_2D, HALIGN_4/VALIGN_4, linear tile mode.
	s[0] = (u32(1) << 29) | (format << 18) | (u32(1) << 16) | (u32(1) << 14)
	s[2] = ((width - 1) & 0x3fff) | (((height - 1) & 0x3fff) << 16)
	s[3] = (pitch - 1) & 0x3ffff
	s[7] = scs
	// Surface Base Address (DW8/DW9); prefilled for libdrm's presumed_offset
	// optimization and patched by the execbuffer relocation.
	addr := target.offset64()
	s[8] = u32(addr & 0xffffffff)
	s[9] = u32(addr >> 32)
	return s
}

// Base-level linear 2D arrays use VALIGN_4. QPitch is in units of four rows.
pub fn array_layer_rows(height u32) u32 {
	return (height + 3) & ~u32(3)
}

fn make_texture_surface_state(state DrawState) [16]u32 {
	mut s := make_surface_state(state.tex_bo, state.tex_format, state.tex_width, state.tex_height,
		state.tex_pitch, state.tex_scs)
	if state.tex_layers != 0 {
		s[0] |= u32(1) << 28 // Surface Array
		s[1] = array_layer_rows(state.tex_height) >> 2
		s[3] |= (state.tex_layers - 1) << 21 // Depth
	}
	return s
}

fn clamp_scissor_rect(width u32, height u32, scissor [4]int, y_flip bool) (bool, u32, u32, u32, u32) {
	if scissor[2] <= 0 || scissor[3] <= 0 {
		return false, 0, 0, 0, 0
	}
	mut x0 := scissor[0]
	mut y0 := if y_flip { int(height) - (scissor[1] + scissor[3]) } else { scissor[1] }
	mut x1 := scissor[0] + scissor[2] - 1
	mut y1 := if y_flip { int(height) - 1 - scissor[1] } else { scissor[1] + scissor[3] - 1 }
	if x1 < 0 || y1 < 0 || x0 >= int(width) || y0 >= int(height) {
		return false, 0, 0, 0, 0
	}
	if x0 < 0 {
		x0 = 0
	}
	if y0 < 0 {
		y0 = 0
	}
	if x1 >= int(width) {
		x1 = int(width) - 1
	}
	if y1 >= int(height) {
		y1 = int(height) - 1
	}
	if x0 > x1 || y0 > y1 {
		return false, 0, 0, 0, 0
	}
	return true, u32(x0), u32(y0), u32(x1), u32(y1)
}

fn make_dynamic_state(width u32, height u32, state DrawState, sc_min_x u32, sc_min_y u32, sc_max_x u32, sc_max_y u32) [80]u32 {
	mut d := [80]u32{}
	// BLEND_STATE at offset 0 (3 dwords): header + one entry.
	if state.alpha_cutout > 0 {
		d[0] = (u32(1) << 27) | (cmp_gequal << 24) // Alpha Test Enable / Function
		d[16] = 1 // COLOR_CALC_STATE: float32 alpha reference
		d[17] = fbits(state.alpha_cutout)
	}
	if state.blend_enabled {
		d[1] = (u32(1) << 31) | ((state.blend_src & 0x1f) << 26) | ((state.blend_dst & 0x1f) << 21) | ((state.blend_src_alpha & 0x1f) << 13) | ((state.blend_dst_alpha & 0x1f) << 8)
	} else {
		d[1] = 0
	}
	d[2] = (u32(1) << 0) | (u32(1) << 1) | (u32(2) << 2)
	// COLOR_CALC_STATE at offset 64: alpha reference and blend constants.
	// CC_VIEWPORT at offset 128: min depth 0.0, max depth 1.0.
	d[32] = fbits(0.0)
	d[33] = fbits(1.0)
	// SF_CLIP_VIEWPORT at offset 192: NDC -> surface coordinates.
	// OpenGL clip z in [-1, 1] maps to Gen9 depth [0, 1] via z_ndc * 0.5 + 0.5.
	x0 := f32(state.viewport[0])
	y0 := if state.y_flip {
		f32(height) - (f32(state.viewport[1]) + f32(state.viewport[3]))
	} else {
		f32(state.viewport[1])
	}
	vw := f32(state.viewport[2])
	vh := f32(state.viewport[3])
	d[48] = fbits(vw * 0.5)
	d[49] = fbits(if state.y_flip { -vh * 0.5 } else { vh * 0.5 })
	d[50] = fbits(0.5)
	d[51] = fbits(x0 + vw * 0.5)
	d[52] = fbits(y0 + vh * 0.5)
	d[53] = fbits(0.5)
	d[56] = fbits(-16.0)
	d[57] = fbits(16.0)
	d[58] = fbits(-16.0)
	d[59] = fbits(16.0)
	d[60] = fbits(x0)
	d[61] = fbits(x0 + vw - 1.0)
	d[62] = fbits(y0)
	d[63] = fbits(y0 + vh - 1.0)
	// SCISSOR_RECT at offset 256 (2 dwords).
	_ = width
	d[64] = (sc_min_y << 16) | sc_min_x
	d[65] = (sc_max_y << 16) | sc_max_x
	// SAMPLER_STATE 0 at offset 288 (4 dwords, 32-byte aligned).
	filt := if state.tex_linear { u32(1) } else { u32(0) } // 0=NEAREST, 1=LINEAR
	addr_s := if state.tex_clamp_s { u32(2) } else { u32(0) } // 2=CLAMP, 0=WRAP
	addr_t := if state.tex_clamp_t { u32(2) } else { u32(0) }
	d[72] = (filt << 17) | (filt << 14)
	d[73] = 0
	d[74] = 0
	d[75] = (addr_s << 6) | (addr_t << 3) | u32(2)
	// SAMPLER_STATE 1 at offset 304 (4 dwords) for optional mask texture.
	mfilt := if state.mask_linear { u32(1) } else { u32(0) }
	maddr := if state.mask_clamp { u32(2) } else { u32(0) }
	d[76] = (mfilt << 17) | (mfilt << 14)
	d[77] = 0
	d[78] = 0
	d[79] = (maddr << 6) | (maddr << 3) | maddr
	return d
}

fn emit_vertex_buffers(mut b Batch, vbo &drm.Buffer, pitch u32, size u32) {
	b.emit(h(so_vertex_buffers, 5))
	b.emit((pitch & 0xfff) | (u32(1) << 14)) // index 0, address modify enable, MOCS 0
	b.emit_address(vbo, 0, drm.domain_render, 0)
	b.emit(size)
}

fn emit_vertex_elements(mut b Batch) {
	b.emit(h(so_vertex_elements, 7))
	// Element 0: position, R32G32B32A32_FLOAT (format 0), offset 0, buffer 0.
	b.emit(u32(1) << 25)
	b.emit((u32(1) << 28) | (u32(1) << 24) | (u32(1) << 20) | (u32(1) << 16))
	// Element 1: colour, same format, offset 16 bytes, buffer 0.
	b.emit((u32(1) << 25) | 16)
	b.emit((u32(1) << 28) | (u32(1) << 24) | (u32(1) << 20) | (u32(1) << 16))
	// Element 2: texcoord, same format, offset 32 bytes, buffer 0.
	b.emit((u32(1) << 25) | 32)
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

fn emit_ps_fragment_state(mut b Batch, state DrawState) {
	b.emit(h(so_ps_extra, 2))
	b.emit((u32(1) << 31) | (u32(1) << 8)) // Valid and interpolated attributes.
	b.emit(h(so_ps_blend, 2))
	mut blend := u32(1) << 30 // Has Writeable RT
	if state.alpha_cutout > 0 {
		blend |= u32(1) << 8 // Alpha Test Enable
	}
	if state.blend_enabled {
		blend |= (u32(1) << 29) | ((state.blend_src & 0x1f) << 24) | ((state.blend_dst & 0x1f) << 19) | ((state.blend_src_alpha & 0x1f) << 14) | ((state.blend_dst_alpha & 0x1f) << 9)
	}
	b.emit(blend)
}

fn emit_ps(mut b Batch, kernel_off u32, textured bool, masked bool) {
	b.emit(h(so_ps, 12))
	b.emit(kernel_off)
	b.emit(0)
	// Binding table entry count (1, 2, or 3), sampler count (0, 1, or 1->1..4).
	if textured && masked {
		b.emit((u32(1) << 27) | (u32(3) << 18))
	} else if textured {
		b.emit((u32(1) << 27) | (u32(2) << 18))
	} else {
		b.emit(u32(1) << 18)
	}
	b.emit(0)
	b.emit(0) // scratch
	b.emit(u32(1) | (u32(63) << 23)) // 8 pixel dispatch, 64 threads
	b.emit(u32(4) << 16) // dispatch GRF start for constant/setup data
	b.emit(0)
	b.emit(0) // kernel 1
	b.emit(0)
	b.emit(0) // kernel 2
}

// Draws the vertices as a triangle list with full pipeline state (viewport,
// scissor, alpha blending, optional 2D texture). The caller must wait on the
// target BO before reading it.
pub fn draw_triangles_state(mgr &drm.Bufmgr, target &drm.Buffer, width u32, height u32, pitch u32, state DrawState, vertices []Vertex) ! {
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

	// Cached static shader instruction BO: VS at offset 0, PS attr / tex / src*mask at
	// 64-byte aligned offsets. Allocated and uploaded once per bufmgr.
	cache := get_shader_cache(mgr)!
	instr_buf := cache.instr_buf
	ps_off := if masked {
		cache.ps_src_mask_off
	} else if textured && state.tex_layers != 0 {
		cache.ps_array_off
	} else if textured {
		cache.ps_tex_off
	} else {
		cache.ps_attr_off
	}

	// Surface state: SS0 (RT) at 0, SS1 (source tex) at 64, SS2 (mask tex) at 128,
	// binding table at 192 (32-byte aligned).
	surf_buf := mgr.alloc('mesa-v surface state', 4096, 4096)!
	defer {
		surf_buf.unref()
	}
	ss_rt := make_surface_state(target, state.rt_format, width, height, pitch, scs_rgba)
	mut surf_words := []u32{len: 52}
	for i in 0 .. 16 {
		surf_words[i] = ss_rt[i]
	}
	if textured {
		ss_tex := make_texture_surface_state(state)
		for i in 0 .. 16 {
			surf_words[16 + i] = ss_tex[i]
		}
	}
	if masked {
		ss_mask := make_surface_state(state.mask_bo, state.mask_format, state.mask_width, state.mask_height, state.mask_pitch, state.mask_scs)
		for i in 0 .. 16 {
			surf_words[32 + i] = ss_mask[i]
		}
	}
	surf_words[48] = 0 // binding table entry 0 -> SS0 (offset 0)
	surf_words[49] = 64 // binding table entry 1 -> SS1 (offset 64)
	surf_words[50] = 128 // binding table entry 2 -> SS2 (offset 128)
	surf_buf.write(surf_words.data, u64(surf_words.len * 4))!
	// Emit surface relocations before the batch references surf_buf (libdrm
	// forbids adding a reloc to an object already used as a relocation target).
	surf_buf.emit_reloc(32, target, 0, drm.domain_render, drm.domain_render)!
	if textured {
		surf_buf.emit_reloc(96, state.tex_bo, 0, drm.domain_sampler, 0)!
	}
	if masked {
		surf_buf.emit_reloc(160, state.mask_bo, 0, drm.domain_sampler, 0)!
	}

	// Dynamic state: blend, colour calc, CC viewport, SF clip viewport, scissor, sampler.
	dyn_buf := mgr.alloc('mesa-v dynamic state', 4096, 4096)!
	defer {
		dyn_buf.unref()
	}
	dyn_words := make_dynamic_state(width, height, state, sc_min_x, sc_min_y, sc_max_x, sc_max_y)
	dyn_buf.write(&dyn_words[0], sizeof(dyn_words))!

	// Vertex buffer: vec4 position + vec4 colour + vec4 texcoord(u, v, 0, 1) per vertex (48 bytes).
	// Pack directly into mapped GEM memory to avoid an intermediate []u32 allocation and copy.
	vbo_size := u64(count) * 48
	vbo := mgr.alloc('mesa-v vertices', vbo_size, 64)!
	defer {
		vbo.unref()
	}
	vptr := vbo.map(true)!
	unsafe {
		mut dst := &f32(vptr)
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
	vbo.unmap()!

	mut b := new_batch(mgr)!
	defer {
		b.release()
	}
	b.ring = drm.exec_render

	// Invalidate caches and switch to the 3D pipeline.
	pre_flags := pc_cs_stall | pc_vf_cache_invalidate | pc_state_cache_invalidate | pc_constant_cache_invalidate | pc_texture_cache_invalidate | pc_instruction_cache_invalidate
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
	emit_vertex_buffers(mut b, &vbo, 48, u32(count * 48))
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
	emit_raster(mut b, state)
	num_attrs := if textured { u32(2) } else { u32(1) }
	b.emit(h(so_sbe, 6))
	b.emit((u32(1) << 5) | (u32(1) << 11) | (u32(1) << 21) | (num_attrs << 22) | (u32(1) << 28) | (u32(1) << 29))
	b.emit(0) // point sprite enable
	b.emit(0) // constant interpolation off (smooth)
	b.emit(if textured { u32(0x0f) } else { u32(3) }) // XYZW for attr 0 (and attr 1 if textured)
	b.emit(0) // attrs 16-31 disabled
	b.emit(h(so_sbe_swiz, 11))
	b.emit(u32(1) << 16) // attr 0 <- src 0 (color), attr 1 <- src 1 (texcoord)
	for _ in 0 .. 9 {
		b.emit(0)
	}
	b.emit(h(so_wm, 2))
	// Statistics (31) | Perspective Pixel Barycentrics (11) | Early Depth/Stencil Control = NORMAL (0 << 9)
	// | Point Rasterization Rule = UPPER_RIGHT | Line End Cap Antialiasing = 0
	b.emit((u32(1) << 31) | (u32(1) << 11))
	b.emit(h(so_wm_hz_op, 5))
	b.emit(0)
	b.emit(0)
	b.emit(0)
	b.emit(0)

	// Viewports, scissor, and drawing rectangle.
	b.emit(h(so_viewport_sf_clip, 2))
	b.emit(192) // SF_CLIP_VIEWPORT offset in dynamic state
	b.emit(h(so_viewport_cc, 2))
	b.emit(128) // CC_VIEWPORT offset in dynamic state
	b.emit(h(so_scissor_state_pointers, 2))
	b.emit(256) // SCISSOR_RECT offset in dynamic state
	b.emit(h1(so_drawing_rectangle, 4))
	b.emit((sc_min_y << 16) | sc_min_x)
	b.emit((sc_max_y << 16) | sc_max_x)
	b.emit(0)

	// Pixel stage.
	emit_ps(mut b, ps_off, textured, masked)
	emit_ps_fragment_state(mut b, state)
	b.emit(h(so_cc_state_pointers, 2))
	b.emit(64 | 1) // COLOR_CALC_STATE offset 64, pointer valid
	b.emit(h(so_blend_state_pointers, 2))
	b.emit(0 | 1) // BLEND_STATE offset 0, pointer valid
	has_depth := state.depth_bo != unsafe { nil } && state.depth_pitch > 0
	emit_wm_depth_stencil(mut b, state, has_depth)
	b.emit(h(so_multisample, 2))
	b.emit(0)
	b.emit(h(so_sample_mask, 2))
	b.emit(1)
	emit_depth_buffer(mut b, state.depth_bo, width, height, state.depth_pitch)

	// Binding table and sampler state pointers.
	b.emit(h(so_binding_table_pointers_ps, 2))
	b.emit(192)
	b.emit(h(so_sampler_state_pointers_ps, 2))
	b.emit(if textured { u32(288) } else { u32(0) })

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

struct ShaderCache {
mut:
	mgr_ptr         voidptr
	instr_buf       drm.Buffer
	ps_attr_off     u32
	ps_tex_off      u32
	ps_array_off    u32
	ps_src_mask_off u32
	valid           bool
}

__global g_shader_cache = ShaderCache{}

fn emit_raster(mut b Batch, state DrawState) {
	// 3DSTATE_RASTER DW1 (gen9.xml bits 32..63):
	// bit 0 (32): Viewport Z Near Clip Test Enable
	// bit 16..17 (48..49): Cull Mode
	// bit 21 (53): Front Winding (1 = CCW)
	// bit 26 (58): Viewport Z Far Clip Test Enable
	eff_ccw := if state.y_flip { !state.front_cw } else { state.front_cw }
	mut dw1 := (state.cull_mode & 3) << 16
	if eff_ccw {
		dw1 |= u32(1) << 21
	}
	if state.depth_test || state.depth_write {
		dw1 |= (u32(1) << 0) | (u32(1) << 26)
	}
	b.emit(h(so_raster, 5))
	b.emit(dw1)
	b.emit(0)
	b.emit(0)
	b.emit(0)
}

const so_wm_hz_op = u32(82)

fn emit_wm_depth_stencil(mut b Batch, state DrawState, has_depth bool) {
	// Gen9 3DSTATE_WM_DEPTH_STENCIL (4 dwords, gen8/gen9.xml):
	// DW1: Depth Test Enable (bit 1), Depth Buffer Write Enable (bit 2),
	//      Depth Test Function (bits 7:5), Stencil bits in upper bits.
	// DW2-3: Backface stencil / ref values.
	mut dw1 := u32(0)
	if has_depth {
		if state.depth_test {
			dw1 |= u32(1) << 1 // Depth Test Enable
			dw1 |= (state.depth_func & 7) << 5 // Depth Test Function
		} else {
			dw1 |= cmp_always << 5
		}
		if state.depth_write {
			dw1 |= u32(1) << 0 // Depth Buffer Write Enable (bit 32 = DW1 bit 0)
		}
	}
	b.emit(h(so_wm_depth_stencil, 4))
	b.emit(dw1)
	b.emit(0)
	b.emit(0)
}

fn emit_depth_buffer(mut b Batch, depth_bo &drm.Buffer, width u32, height u32, pitch u32) {
	if depth_bo == unsafe { nil } || pitch == 0 {
		b.emit(h(so_depth_buffer, 8))
		b.emit(u32(7) << 29) // SURFTYPE_NULL
		for _ in 0 .. 6 {
			b.emit(0)
		}
		return
	}
	// Gen9 3DSTATE_DEPTH_BUFFER (8 dwords, gen9.xml):
	// DW1: Surface Type = SURFTYPE_2D (1 << 29) | Depth Write Enable (1 << 28)
	//      | Surface Format = D32_FLOAT (1 << 18) | Surface Pitch (bits 17:0 = pitch - 1)
	// DW2-3: Surface Base Address (64-bit)
	// DW4: Height (bits 31:18 = height - 1) | Width (bits 17:4 = width - 1)
	// DW5: Depth / Min Array Element / MOCS
	// DW6: 0
	// DW7: Render Target View Extent / Surface QPitch
	b.emit(h(so_depth_buffer, 8))
	b.emit((u32(1) << 29) | (u32(1) << 28) | (u32(1) << 18) | ((pitch - 1) & 0x3ffff))
	b.emit_address(depth_bo, 0, drm.domain_render, drm.domain_render)
	b.emit((((width - 1) & 0x3fff) << 4) | (((height - 1) & 0x3fff) << 18))
	b.emit(0)
	b.emit(0)
	b.emit(0)
	b.emit(h(u32(7), 5)) // 3DSTATE_HIER_DEPTH_BUFFER (subop 7, disabled)
	b.emit(0)
	b.emit(0)
	b.emit(0)
	b.emit(0)
	b.emit(h(u32(6), 5)) // 3DSTATE_STENCIL_BUFFER (subop 6, disabled)
	b.emit(0)
	b.emit(0)
	b.emit(0)
	b.emit(0)
	b.emit(h(so_clear_params, 3)) // 3DSTATE_CLEAR_PARAMS (subop 4, disabled)
	b.emit(0)
	b.emit(0)
}

// Clear a Y-tiled D32_FLOAT depth buffer via CPU write (since XY_COLOR_BLT is
// linear-only; Y-tile layout is 128-byte x 32-row tiles where every 4-byte
// pixel has identical clear value when clearing the full buffer!).
// Clear the depth buffer on-GPU using a full-screen 3D depth-only draw
// (or 3DSTATE_WM_HZ_OP / full-screen depth write) + CPU zero/fill fallback.
// Using GPU depth write guarantees Y-tile address swizzling + depth cache
// coherence with subsequent 3D draws without CPU GTT map coherency issues.
pub fn clear_depth_buffer(mgr &drm.Bufmgr, depth_bo &drm.Buffer, depth_val f32) ! {
	if depth_bo == unsafe { nil } {
		return
	}
	// First fill via GTT CPU map (libdrm's bo_map uses GTT mmap which handles
	// Y-tiling swizzling cleanly; flushing caches afterwards).
	depth_bo.wait(5_000_000_000) or {}
	ptr := depth_bo.map(true)!
	bits := math.f32_bits(depth_val)
	// Fill 32 bits at a time without a per-element V loop.
	C.mv_fill_u32(ptr, bits, depth_bo.size / 4)
	depth_bo.unmap()!
	// Emit a PIPE_CONTROL depth+render cache flush so GPU sees the clear.
	mut b := new_batch(mgr)!
	defer { b.release() }
	b.ring = drm.exec_render
	emit_pipe_control(mut b, pc_cs_stall | pc_depth_cache_flush | pc_render_target_cache_flush | pc_dc_flush_enable | pc_state_cache_invalidate)
	b.finish()
	b.submit()!
}

pub fn invalidate_shader_cache() {
	if g_shader_cache.valid {
		g_shader_cache.instr_buf.unref()
		g_shader_cache = ShaderCache{}
	}
}

fn get_shader_cache(mgr &drm.Bufmgr) !&ShaderCache {
	if g_shader_cache.valid && g_shader_cache.mgr_ptr == mgr.ptr {
		return &g_shader_cache
	}
	if g_shader_cache.valid {
		g_shader_cache.instr_buf.unref()
		g_shader_cache = ShaderCache{}
	}
	instr_buf := mgr.alloc('mesa-v instructions', 4096, 4096)!
	vs := build_vs_kernel()
	ps_attr := build_ps_attr_kernel()
	ps_tex := build_ps_tex_kernel()
	ps_src_mask := build_ps_src_mask_kernel()
	mut code := []u32{cap: 512}
	for word in vs {
		code << word
	}
	for code.len * 4 % 64 != 0 {
		code << 0
	}
	ps_attr_off := u32(code.len * 4)
	for word in ps_attr {
		code << word
	}
	for code.len * 4 % 64 != 0 {
		code << 0
	}
	ps_tex_off := u32(code.len * 4)
	for word in ps_tex {
		code << word
	}
	for code.len * 4 % 64 != 0 {
		code << 0
	}
	ps_src_mask_off := u32(code.len * 4)
	for word in ps_src_mask {
		code << word
	}
	for code.len * 4 % 64 != 0 {
		code << 0
	}
	ps_array_off := u32(code.len * 4)
	for word in build_ps_texture_kernel(true) {
		code << word
	}
	instr_buf.write(code.data, u64(code.len * 4)) or {
		instr_buf.unref()
		return err
	}
	g_shader_cache = ShaderCache{
		mgr_ptr:         mgr.ptr
		instr_buf:       instr_buf
		ps_attr_off:     ps_attr_off
		ps_tex_off:      ps_tex_off
		ps_array_off:    ps_array_off
		ps_src_mask_off: ps_src_mask_off
		valid:           true
	}
	return &g_shader_cache
}

// Draws the vertices as a triangle list into the linear R8G8B8A8 target with
// the given viewport. The caller must wait on the target BO before reading it.
pub fn draw_triangles(mgr &drm.Bufmgr, target &drm.Buffer, width u32, height u32, pitch u32, viewport [4]int, vertices []Vertex) ! {
	draw_triangles_state(mgr, target, width, height, pitch, DrawState{
		viewport: viewport
	}, vertices)!
}

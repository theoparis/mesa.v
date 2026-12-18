// Texture object completeness + pixel transfer state for the desktop GL
// symbol set (GLX indirect dispatch). The gen9 pipeline only samples 2D
// textures uploaded to GEM buffers, so 1D images are stored as degenerate
// 2D (height 1), 3D images are rejected, and pixel-transfer state is kept
// for completeness only (the upload path never applies it).
module gl

import intel.gen9

// tex2_-prefixed constants: slice-unique to avoid module-wide collisions.
const tex2_gl_texture_1d = u32(0x0de0)
const tex2_gl_texture_3d = u32(0x806f)

const tex2_gl_nearest = i32(0x2600)
const tex2_gl_linear = i32(0x2601)
const tex2_gl_nearest_mipmap_nearest = i32(0x2700)
const tex2_gl_linear_mipmap_nearest = i32(0x2701)
const tex2_gl_nearest_mipmap_linear = i32(0x2702)
const tex2_gl_linear_mipmap_linear = i32(0x2703)
const tex2_gl_repeat = i32(0x2901)
const tex2_gl_clamp = i32(0x2900)
const tex2_gl_clamp_to_edge = i32(0x812f)
const tex2_gl_clamp_to_border = i32(0x812d)

const tex2_gl_texture_mag_filter = u32(0x2800)
const tex2_gl_texture_min_filter = u32(0x2801)
const tex2_gl_texture_wrap_s = u32(0x2802)
const tex2_gl_texture_wrap_t = u32(0x2803)
const tex2_gl_texture_wrap_r = u32(0x8072)
const tex2_gl_texture_priority = u32(0x8056)
const tex2_gl_texture_resident = u32(0x8057)
const tex2_gl_texture_border_color = u32(0x1004)
const tex2_gl_texture_min_lod = u32(0x813a)
const tex2_gl_texture_max_lod = u32(0x813b)
const tex2_gl_texture_base_level = u32(0x813c)
const tex2_gl_texture_max_level = u32(0x813d)

const tex2_gl_texture_width = u32(0x1000)
const tex2_gl_texture_height = u32(0x1001)
const tex2_gl_texture_internal_format = u32(0x1003)
const tex2_gl_texture_red_size = u32(0x805c)
const tex2_gl_texture_green_size = u32(0x805d)
const tex2_gl_texture_blue_size = u32(0x805e)
const tex2_gl_texture_alpha_size = u32(0x805f)
const tex2_gl_texture_luminance_size = u32(0x8060)
const tex2_gl_texture_intensity_size = u32(0x8061)

const tex2_gl_texture_env = u32(0x2300)
const tex2_gl_texture_env_mode = u32(0x2200)
const tex2_gl_texture_env_color = u32(0x2201)
const tex2_gl_modulate = u32(0x2100)
const tex2_gl_decal = u32(0x2101)
const tex2_gl_replace = u32(0x1e01)
const tex2_gl_add = u32(0x0104)

// GL_BLEND (0x0be2) is also a TexEnv mode; gl_blend already holds it.

const tex2_gl_s = u32(0x2000)
const tex2_gl_t = u32(0x2001)
const tex2_gl_r = u32(0x2002)
const tex2_gl_q = u32(0x2003)
const tex2_gl_texture_gen_mode = u32(0x2500)
const tex2_gl_object_plane = u32(0x2501)
const tex2_gl_eye_plane = u32(0x2502)
const tex2_gl_eye_linear = u32(0x2400)
const tex2_gl_object_linear = u32(0x2401)
const tex2_gl_sphere_map = u32(0x2402)
const tex2_gl_normal_map = u32(0x8511)
const tex2_gl_reflection_map = u32(0x8512)

const tex2_gl_pixel_map_i_to_i = u32(0x0c70)
const tex2_gl_pixel_map_s_to_s = u32(0x0c71)
const tex2_gl_pixel_map_i_to_r = u32(0x0c72)
const tex2_gl_pixel_map_i_to_g = u32(0x0c73)
const tex2_gl_pixel_map_i_to_b = u32(0x0c74)
const tex2_gl_pixel_map_i_to_a = u32(0x0c75)
const tex2_gl_pixel_map_r_to_r = u32(0x0c76)
const tex2_gl_pixel_map_g_to_g = u32(0x0c77)
const tex2_gl_pixel_map_b_to_b = u32(0x0c78)
const tex2_gl_pixel_map_a_to_a = u32(0x0c79)

const tex2_gl_map_color = u32(0x0d10)
const tex2_gl_index_shift = u32(0x0d12)
const tex2_gl_index_offset = u32(0x0d13)
const tex2_gl_red_scale = u32(0x0d14)
const tex2_gl_red_bias = u32(0x0d15)
const tex2_gl_green_scale = u32(0x0d18)
const tex2_gl_green_bias = u32(0x0d19)
const tex2_gl_blue_scale = u32(0x0d1a)
const tex2_gl_blue_bias = u32(0x0d1b)
const tex2_gl_alpha_scale = u32(0x0d1c)
const tex2_gl_alpha_bias = u32(0x0d1d)
const tex2_gl_depth_scale = u32(0x0d1e)
const tex2_gl_depth_bias = u32(0x0d1f)

const tex2_gl_luminance_alpha = u32(0x190a)
const tex2_gl_color_index = u32(0x1900)
const tex2_gl_stencil_index = u32(0x1901)
const tex2_gl_depth_component = u32(0x1902)
const tex2_gl_bgr = u32(0x80e0)
const tex2_gl_bgra = u32(0x80e1)
const tex2_gl_unsigned_short = u32(0x1403)
const tex2_gl_unsigned_int = u32(0x1405)
const tex2_gl_bitmap = u32(0x1a00)

const tex2_rgb8_internal = u32(0x8051)
const tex2_rgba8_internal = u32(0x8058)

const tex2_max_texture_size = 4096
const tex2_max_pixel_map_table = 256
const tex2_env_int_scale = f64(2147483647.0)

// Per-texture parameters (Texture in state.v is off-limits), keyed by
// texture object id. Defaults follow the GL specification; the HW-visible
// min_linear/mag_linear/clamp_s/clamp_t fields on Texture are updated in
// parallel so the sampling path in gl.v sees the same policy.
struct Tex2Params {
mut:
	min_filter   i32
	mag_filter   i32
	wrap_s       i32
	wrap_t       i32
	wrap_r       i32
	border_color [4]f32
	priority     f32
	min_lod      f32
	max_lod      f32
	base_level   i32
	max_level    i32
}

fn tex2_new_params() &Tex2Params {
	return &Tex2Params{
		min_filter:   tex2_gl_linear_mipmap_linear
		mag_filter:   tex2_gl_nearest
		wrap_s:       tex2_gl_repeat
		wrap_t:       tex2_gl_repeat
		wrap_r:       tex2_gl_repeat
		border_color: [f32(0), 0, 0, 0]!
		priority:     1.0
		min_lod:      -1000.0
		max_lod:      1000.0
		base_level:   0
		max_level:    1000
	}
}

// Texture environment (GL_MODULATE default per spec).
struct Tex2Env {
mut:
	mode  u32
	color [4]f32
}

fn tex2_new_env() &Tex2Env {
	return &Tex2Env{
		mode:  tex2_gl_modulate
		color: [f32(0), 0, 0, 0]!
	}
}

// Texture coordinate generation state (EYE_LINEAR default per spec).
struct Tex2Gen {
mut:
	mode      u32
	obj_plane [4]f64
	eye_plane [4]f64
}

fn tex2_new_gen(coord u32) &Tex2Gen {
	mut g := &Tex2Gen{
		mode:      tex2_gl_eye_linear
		obj_plane: [f64(0), 0, 0, 0]!
		eye_plane: [f64(0), 0, 0, 0]!
	}
	idx := int(coord - tex2_gl_s)
	if idx >= 0 && idx < 4 {
		g.obj_plane[idx] = 1.0
		g.eye_plane[idx] = 1.0
	}
	return g
}

struct Tex2PixelMap {
mut:
	size   int
	values []f32
}

// Pixel transfer state; stored for completeness, never applied by the
// texture upload or blit paths.
struct Tex2PixelTransfer {
mut:
	map_color    bool
	index_shift  i32
	index_offset i32
	red_scale    f32
	red_bias     f32
	green_scale  f32
	green_bias   f32
	blue_scale   f32
	blue_bias    f32
	alpha_scale  f32
	alpha_bias   f32
	depth_scale  f32
	depth_bias   f32
}

fn tex2_new_pixel_transfer() &Tex2PixelTransfer {
	return &Tex2PixelTransfer{
		red_scale:   1.0
		green_scale: 1.0
		blue_scale:  1.0
		alpha_scale: 1.0
		depth_scale: 1.0
	}
}

// Single GL context in practice; module-wide state is acceptable here.
__global tex2_tex_params = map[u32]&Tex2Params{}
__global tex2_env_state = tex2_new_env()
__global tex2_gen_s = tex2_new_gen(tex2_gl_s)
__global tex2_gen_t = tex2_new_gen(tex2_gl_t)
__global tex2_gen_r = tex2_new_gen(tex2_gl_r)
__global tex2_gen_q = tex2_new_gen(tex2_gl_q)
__global tex2_pixel_maps = map[u32]&Tex2PixelMap{}
__global tex2_pixel_xfer = tex2_new_pixel_transfer()
__global tex2_zoom_x = f32(1.0)
__global tex2_zoom_y = f32(1.0)

fn tex2_texparams(id u32) &Tex2Params {
	if p := tex2_tex_params[id] {
		return p
	}
	p := tex2_new_params()
	tex2_tex_params[id] = p
	return p
}

fn tex2_gen_for(coord u32) &Tex2Gen {
	return match coord {
		tex2_gl_s { tex2_gen_s }
		tex2_gl_t { tex2_gen_t }
		tex2_gl_r { tex2_gen_r }
		tex2_gl_q { tex2_gen_q }
		else { tex2_gen_s }
	}
}

fn tex2_pixel_map_index(mp u32) ?int {
	return match mp {
		tex2_gl_pixel_map_i_to_i { 0 }
		tex2_gl_pixel_map_s_to_s { 1 }
		tex2_gl_pixel_map_i_to_r { 2 }
		tex2_gl_pixel_map_i_to_g { 3 }
		tex2_gl_pixel_map_i_to_b { 4 }
		tex2_gl_pixel_map_i_to_a { 5 }
		tex2_gl_pixel_map_r_to_r { 6 }
		tex2_gl_pixel_map_g_to_g { 7 }
		tex2_gl_pixel_map_b_to_b { 8 }
		tex2_gl_pixel_map_a_to_a { 9 }
		else { none }
	}
}

// Spec defaults: index maps are single-entry zero; color maps single-entry 1.
fn tex2_pixel_map_default(mp u32) []f32 {
	idx := tex2_pixel_map_index(mp) or { return [f32(0)]! }
	if idx < 6 {
		return [f32(0)]!
	}
	return [f32(1)]!
}

fn tex2_pixel_map_entry(mp u32) &Tex2PixelMap {
	if p := tex2_pixel_maps[mp] {
		return p
	}
	def := tex2_pixel_map_default(mp)
	p := &Tex2PixelMap{
		size:   def.len
		values: def.clone()
	}
	tex2_pixel_maps[mp] = p
	return p
}

fn tex2_iround(v f64) i32 {
	return i32(v + if v >= 0.0 { 0.5 } else { -0.5 })
}

fn tex2_clamp01(v f64) f64 {
	if v < 0.0 {
		return 0.0
	}
	if v > 1.0 {
		return 1.0
	}
	return v
}

// Read a w*h RGBA rectangle out of the read surface (GL_READ_BUFFER) with
// the same bottom-up flip / BGRA swap technique as glReadPixels in gl.v.
// CopyTexImage* take explicit window coords, so no raster pos is involved.
fn tex2_read_rect(x i32, y i32, w i32, h i32) ![]u8 {
	s := g_read_surface
	if s == unsafe { nil } {
		return error('no read surface')
	}
	wait_surface(s)!
	buf := s.active_buffer()
	mapped := buf.map(false)!
	mut out := []u8{len: int(w) * int(h) * 4}
	unsafe {
		src := &u8(mapped)
		dst := &u8(out.data)
		for row in 0 .. int(h) {
			// GL rows are bottom-up; the GEM surface is stored top-down.
			src_y := s.height - 1 - (int(y) + row)
			srow := src + u64(src_y) * u64(s.pitch) + u64(x) * 4
			drow := dst + u64(row) * u64(w) * 4
			if s.is_bgra {
				for col in 0 .. int(w) {
					off := col * 4
					drow[off + 0] = srow[off + 2]
					drow[off + 1] = srow[off + 1]
					drow[off + 2] = srow[off + 0]
					drow[off + 3] = srow[off + 3]
				}
			} else {
				C.memcpy(drow, srow, u64(w) * 4)
			}
		}
	}
	return out
}

// If the copy requested RGB, expand to RGBA8 (alpha forced opaque) so the
// hardware-visible format stays rgba8.
fn tex2_rgb_to_rgba(src []u8, w int, h int) []u8 {
	mut out := []u8{len: src.len}
	unsafe {
		s := &u8(src.data)
		d := &u8(out.data)
		for i in 0 .. w * h {
			d[i * 4 + 0] = s[i * 4 + 0]
			d[i * 4 + 1] = s[i * 4 + 1]
			d[i * 4 + 2] = s[i * 4 + 2]
			d[i * 4 + 3] = u8(255)
		}
	}
	return out
}

// True for the internal formats this implementation can back with an rgba8
// hardware surface: unsized 3/4, base GL_RGB/GL_RGBA, sized RGB8/RGBA8.
fn tex2_copy_internal_format_ok(internal_format u32) bool {
	return internal_format == u32(3) || internal_format == u32(4)
		|| internal_format == gl_rgb || internal_format == gl_rgba
		|| internal_format == tex2_rgb8_internal || internal_format == tex2_rgba8_internal
}

fn tex2_copy_internal_format_is_rgb(internal_format u32) bool {
	return internal_format == u32(3) || internal_format == gl_rgb
		|| internal_format == tex2_rgb8_internal
}

// Shared allocation + upload used by the 1D and copy paths: mirrors the
// inline body of glTexImage2D in gl.v (align-64 pitch, GEM alloc, map,
// upload_tex_rows), with a caller-supplied tightly-packed RGBA source.
fn tex2_upload_rgba(mut t &Texture, width int, height int, data voidptr) {
	if t.has_bo {
		t.bo.wait(gl_wait_timeout_ns) or {}
		t.bo.unref()
		t.has_bo = false
	}
	bpp, hw_fmt, hw_scs := tex_format_info(gl_rgba) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	pitch := ((u32(width) * bpp + 63) / 64) * 64
	size := u64(pitch) * u64(height)
	bo := g_current_display.mgr.alloc('gl texture', size, 4096) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	mapped := bo.map(true) or {
		bo.unref()
		set_gl_error(gl_out_of_memory)
		return
	}
	if data == unsafe { nil } {
		unsafe {
			C.memset(mapped, 0, size)
		}
	} else {
		upload_tex_rows(mapped, pitch, 0, 0, width, height, bpp, 4, 0, data)
	}
	bo.unmap() or {
		bo.unref()
		set_gl_error(gl_out_of_memory)
		return
	}
	t.width = width
	t.height = height
	t.pitch = pitch
	t.bpp = bpp
	t.hw_format = hw_fmt
	t.hw_scs = hw_scs
	t.bo = bo
	t.has_bo = true
}

// glTexImage1D: stored as a degenerate 2D image (height 1) through the same
// allocation/upload path as TexImage2D; the gen9 sampler state in gl.v reads
// the single bound texture, so the 1D image is sampled identically.
@[export: 'glTexImage1D']
pub fn mv_gl_tex_image1_d(target u32, level i32, internalformat i32, width i32, border i32, format u32, typ u32, data voidptr) {
	_ = internalformat
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || g_current_display == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != tex2_gl_texture_1d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if level != 0 || border != 0 || width <= 0 || width > tex2_max_texture_size {
		set_gl_error(gl_invalid_value)
		return
	}
	if typ != gl_unsigned_byte {
		set_gl_error(gl_invalid_enum)
		return
	}
	bpp, hw_fmt, hw_scs := tex_format_info(format) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	if ctx.bound_texture_2d == 0 {
		set_gl_error(gl_invalid_operation)
		return
	}
	mut t := ensure_texture(mut ctx, ctx.bound_texture_2d)
	if t.has_bo {
		t.bo.wait(gl_wait_timeout_ns) or {}
		t.bo.unref()
		t.has_bo = false
	}
	pitch := ((u32(width) * bpp + 63) / 64) * 64
	size := u64(pitch)
	bo := g_current_display.mgr.alloc('gl texture', size, 4096) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	mapped := bo.map(true) or {
		bo.unref()
		set_gl_error(gl_out_of_memory)
		return
	}
	if data == unsafe { nil } {
		unsafe {
			C.memset(mapped, 0, size)
		}
	} else {
		upload_tex_rows(mapped, pitch, 0, 0, int(width), 1, bpp, ctx.unpack_alignment, 0, data)
	}
	bo.unmap() or {
		bo.unref()
		set_gl_error(gl_out_of_memory)
		return
	}
	t.width = int(width)
	t.height = 1
	t.pitch = pitch
	t.bpp = bpp
	t.hw_format = hw_fmt
	t.hw_scs = hw_scs
	t.bo = bo
	t.has_bo = true
}

// glTexSubImage1D: 1D subupdate mirroring the TexSubImage2D path.
@[export: 'glTexSubImage1D']
pub fn mv_gl_tex_sub_image1_d(target u32, level i32, xoffset i32, width i32, format u32, typ u32, data voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || g_current_display == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != tex2_gl_texture_1d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if level != 0 || xoffset < 0 || width < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if typ != gl_unsigned_byte {
		set_gl_error(gl_invalid_enum)
		return
	}
	bpp, _, _ := tex_format_info(format) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	if ctx.bound_texture_2d == 0 || data == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	t := ctx.textures[ctx.bound_texture_2d] or {
		set_gl_error(gl_invalid_operation)
		return
	}
	if !t.has_bo || bpp != t.bpp || xoffset + width > t.width {
		set_gl_error(gl_invalid_value)
		return
	}
	if width == 0 {
		return
	}
	t.bo.wait(gl_wait_timeout_ns) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	mapped := t.bo.map(true) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	upload_tex_rows(mapped, t.pitch, int(xoffset), 0, int(width), 1, bpp, ctx.unpack_alignment, 0, data)
	t.bo.unmap() or {
		set_gl_error(gl_out_of_memory)
	}
}

// 3D textures have no hardware path (no 3D sampling state in gen9 setup).
// Parameters are validated per spec, then the operation is rejected.
@[export: 'glTexImage3D']
pub fn mv_gl_tex_image3_d(target u32, level i32, internalformat i32, width i32, height i32, depth i32, border i32, format u32, typ u32, data voidptr) {
	_ = internalformat
	_ = data
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target == gl_texture_2d_array {
		if level != 0 {
			return
		}
		if border != 0 || width <= 0 || height <= 0 || depth <= 0 || width > tex2_max_texture_size
			|| height > tex2_max_texture_size || depth > 2048 {
			set_gl_error(gl_invalid_value)
			return
		}
		id := ctx.bound_textures_array[ctx.active_tex_unit]
		if id == 0 {
			set_gl_error(gl_invalid_operation)
			return
		}
		mut t := ensure_texture(mut ctx, id)
		if t.has_bo {
			t.bo.wait(gl_wait_timeout_ns) or {}
			t.bo.unref()
			t.has_bo = false
		}
		// Float/half uploads (e.g. anim lookup tables) have no Gen9 CPU bridge:
		// accept without allocating so draws fall back to vertex colors.
		if typ == gl_float || typ == 0x140b || typ == 0x8d61 {
			t.width = int(width)
			t.height = int(height)
			t.layers = int(depth)
			return
		}
		bpp, hw_fmt, hw_scs := tex_format_info(format) or {
			set_gl_error(gl_invalid_enum)
			return
		}
		pitch := ((u32(width) * bpp + 63) / 64) * 64
		layer_size := u64(pitch) * u64(gen9.array_layer_rows(u32(height)))
		bo := g_current_display.mgr.alloc('gl array texture', layer_size * u64(depth), 4096) or {
			set_gl_error(gl_out_of_memory)
			return
		}
		mapped := bo.map(true) or {
			bo.unref()
			set_gl_error(gl_out_of_memory)
			return
		}
		if data != unsafe { nil } {
			// array data is layer-major: each layer holds `height` rows
			src_stride := (u64(width) * u64(bpp) + 3) & ~u64(3)
			unsafe {
				dst := &u8(mapped)
				sp := &u8(data)
				for l in 0 .. int(depth) {
					for row in 0 .. int(height) {
						C.memcpy(dst + u64(l) * layer_size + u64(row) * u64(pitch),
							sp + u64(l) * u64(height) * src_stride + u64(row) * src_stride,
							u64(width) * u64(bpp))
					}
				}
			}
		}
		bo.unmap() or {}
		t.width = int(width)
		t.height = int(height)
		t.layers = int(depth)
		t.pitch = pitch
		t.bpp = bpp
		t.hw_format = hw_fmt
		t.hw_scs = if hw_fmt == gen9.surface_format_r8 && t.swizzle_a_red {
			gen9.scs_rrrr
		} else {
			hw_scs
		}
		t.bo = bo
		t.has_bo = true
		return
	}
	if target != tex2_gl_texture_3d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if level != 0 || border != 0 || width <= 0 || height <= 0 || depth <= 0
		|| width > tex2_max_texture_size || height > tex2_max_texture_size || depth > tex2_max_texture_size {
		set_gl_error(gl_invalid_value)
		return
	}
	if typ != gl_unsigned_byte {
		set_gl_error(gl_invalid_enum)
		return
	}
	tex_format_info(format) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	// 3D textures are unsupported by the hardware path.
	set_gl_error(gl_invalid_operation)
}

@[export: 'glTexSubImage3D']
pub fn mv_gl_tex_sub_image3_d(target u32, level i32, xoffset i32, yoffset i32, zoffset i32, width i32, height i32, depth i32, format u32, typ u32, data voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target == gl_texture_2d_array {
		id := ctx.bound_textures_array[ctx.active_tex_unit]
		t := ctx.textures[id] or { return }
		if !t.has_bo || typ != gl_unsigned_byte || level != 0 || zoffset < 0 || zoffset >= t.layers {
			return
		}
		bpp, _, _ := tex_format_info(format) or { return }
		if xoffset < 0 || yoffset < 0 || width <= 0 || height <= 0 || depth <= 0
			|| width > t.width - xoffset || height > t.height - yoffset || depth > t.layers - zoffset
			|| bpp != t.bpp {
			return
		}
		layer_stride := u64(t.pitch) * u64(gen9.array_layer_rows(u32(t.height)))
		t.bo.wait(gl_wait_timeout_ns) or {}
		mapped := t.bo.map(true) or { return }
		if data != unsafe { nil } {
			src_stride := (u64(width) * u64(bpp) + 3) & ~u64(3)
			unsafe {
				dst := &u8(mapped) + u64(zoffset) * layer_stride + u64(yoffset) * u64(t.pitch) + u64(xoffset) * u64(bpp)
				sp := &u8(data)
				for l in 0 .. int(depth) {
					for row in 0 .. int(height) {
						C.memcpy(dst + u64(l) * layer_stride + u64(row) * u64(t.pitch),
							sp + (u64(l) * u64(height) + u64(row)) * src_stride, u64(width) * u64(bpp))
					}
				}
			}
		}
		t.bo.unmap() or {}
		return
	}
	if target != tex2_gl_texture_3d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if level != 0 || xoffset < 0 || yoffset < 0 || zoffset < 0 || width < 0 || height < 0 || depth < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if typ != gl_unsigned_byte {
		set_gl_error(gl_invalid_enum)
		return
	}
	tex_format_info(format) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	// 3D textures are unsupported by the hardware path.
	set_gl_error(gl_invalid_operation)
}

@[export: 'glCopyTexSubImage3D']
pub fn mv_gl_copy_tex_sub_image3_d(target u32, level i32, xoffset i32, yoffset i32, zoffset i32, x i32, y i32, width i32, height i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != tex2_gl_texture_3d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if level != 0 || xoffset < 0 || yoffset < 0 || zoffset < 0 || width < 0 || height < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	// 3D textures are unsupported by the hardware path.
	set_gl_error(gl_invalid_operation)
}

// glCopyTexImage2D: reads the region straight out of the read surface
// (GL_READ_BUFFER, same source as glReadPixels; CopyTexImage* take explicit
// window coordinates) and uploads it as an rgba8 texture. Only RGB/RGBA
// internal formats are backed by the hardware surface formats.
@[export: 'glCopyTexImage2D']
pub fn mv_gl_copy_tex_image2_d(target u32, level i32, internalformat u32, x i32, y i32, width i32, height i32, border i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || g_current_display == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != gl_texture_2d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if level != 0 || border != 0 || width <= 0 || height <= 0
		|| width > tex2_max_texture_size || height > tex2_max_texture_size {
		set_gl_error(gl_invalid_value)
		return
	}
	if !tex2_copy_internal_format_ok(internalformat) {
		// Valid internal formats other than RGB(A) have no hardware backing.
		set_gl_error(gl_invalid_operation)
		return
	}
	if ctx.bound_texture_2d == 0 {
		set_gl_error(gl_invalid_operation)
		return
	}
	s := g_read_surface
	if s == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if x < 0 || y < 0 || x + width > s.width || y + height > s.height {
		set_gl_error(gl_invalid_value)
		return
	}
	rect := tex2_read_rect(x, y, width, height) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	mut data := voidptr(unsafe { rect.data })
	if tex2_copy_internal_format_is_rgb(internalformat) {
		rgba := tex2_rgb_to_rgba(rect, int(width), int(height))
		data = voidptr(unsafe { rgba.data })
	}
	mut t := ensure_texture(mut ctx, ctx.bound_texture_2d)
	tex2_upload_rgba(mut t, int(width), int(height), data)
}

// glCopyTexImage1D: same readback, degenerate 2D (height 1).
@[export: 'glCopyTexImage1D']
pub fn mv_gl_copy_tex_image1_d(target u32, level i32, internalformat u32, x i32, y i32, width i32, border i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || g_current_display == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != tex2_gl_texture_1d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if level != 0 || border != 0 || width <= 0 || width > tex2_max_texture_size {
		set_gl_error(gl_invalid_value)
		return
	}
	if !tex2_copy_internal_format_ok(internalformat) {
		// Valid internal formats other than RGB(A) have no hardware backing.
		set_gl_error(gl_invalid_operation)
		return
	}
	if ctx.bound_texture_2d == 0 {
		set_gl_error(gl_invalid_operation)
		return
	}
	s := g_read_surface
	if s == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if x < 0 || y < 0 || x + width > s.width || y + 1 > s.height {
		set_gl_error(gl_invalid_value)
		return
	}
	rect := tex2_read_rect(x, y, width, 1) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	mut data := voidptr(unsafe { rect.data })
	if tex2_copy_internal_format_is_rgb(internalformat) {
		rgba := tex2_rgb_to_rgba(rect, int(width), 1)
		data = voidptr(unsafe { rgba.data })
	}
	mut t := ensure_texture(mut ctx, ctx.bound_texture_2d)
	tex2_upload_rgba(mut t, int(width), 1, data)
}

// glCopyTexSubImage2D: readback goes into an existing rgba8 texture image.
@[export: 'glCopyTexSubImage2D']
pub fn mv_gl_copy_tex_sub_image2_d(target u32, level i32, xoffset i32, yoffset i32, x i32, y i32, width i32, height i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != gl_texture_2d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if level != 0 || xoffset < 0 || yoffset < 0 || width < 0 || height < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if ctx.bound_texture_2d == 0 {
		set_gl_error(gl_invalid_operation)
		return
	}
	t := ctx.textures[ctx.bound_texture_2d] or {
		set_gl_error(gl_invalid_operation)
		return
	}
	if !t.has_bo {
		set_gl_error(gl_invalid_operation)
		return
	}
	if width == 0 || height == 0 {
		return
	}
	// Only rgba8 destination images can take the RGBA readback verbatim;
	// r8 formats (alpha/luminance) would need a per-pixel conversion.
	if t.bpp != 4 || xoffset + width > t.width || yoffset + height > t.height {
		set_gl_error(gl_invalid_operation)
		return
	}
	s := g_read_surface
	if s == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if x < 0 || y < 0 || x + width > s.width || y + height > s.height {
		set_gl_error(gl_invalid_value)
		return
	}
	rect := tex2_read_rect(x, y, width, height) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	t.bo.wait(gl_wait_timeout_ns) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	mapped := t.bo.map(true) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	upload_tex_rows(mapped, t.pitch, int(xoffset), int(yoffset), int(width), int(height), 4, 4, 0, unsafe { rect.data })
	t.bo.unmap() or {
		set_gl_error(gl_out_of_memory)
	}
}

// glCopyTexSubImage1D: same subupdate, height 1.
@[export: 'glCopyTexSubImage1D']
pub fn mv_gl_copy_tex_sub_image1_d(target u32, level i32, xoffset i32, x i32, y i32, width i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != tex2_gl_texture_1d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if level != 0 || xoffset < 0 || width < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if ctx.bound_texture_2d == 0 {
		set_gl_error(gl_invalid_operation)
		return
	}
	t := ctx.textures[ctx.bound_texture_2d] or {
		set_gl_error(gl_invalid_operation)
		return
	}
	if !t.has_bo {
		set_gl_error(gl_invalid_operation)
		return
	}
	if width == 0 {
		return
	}
	if t.bpp != 4 || xoffset + width > t.width {
		set_gl_error(gl_invalid_operation)
		return
	}
	s := g_read_surface
	if s == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if x < 0 || y < 0 || x + width > s.width || y + 1 > s.height {
		set_gl_error(gl_invalid_value)
		return
	}
	rect := tex2_read_rect(x, y, width, 1) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	t.bo.wait(gl_wait_timeout_ns) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	mapped := t.bo.map(true) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	upload_tex_rows(mapped, t.pitch, int(xoffset), 0, int(width), 1, 4, 4, 0, unsafe { rect.data })
	t.bo.unmap() or {
		set_gl_error(gl_out_of_memory)
	}
}

// Shared TexParameter body: stores the full spec value in tex2_tex_params
// and mirrors the policy into the HW-visible Texture fields exactly like
// mv_gl_tex_parameteri in gl.v does.
fn tex2_set_tex_param(mut ctx &Context, pname u32, v [4]f32, color_ok bool) {
	if pname == tex2_gl_texture_border_color {
		if !color_ok {
			set_gl_error(gl_invalid_enum)
			return
		}
		mut p := tex2_texparams(ctx.bound_texture_2d)
		for i in 0 .. 4 {
			p.border_color[i] = v[i]
		}
		return
	}
	if pname != tex2_gl_texture_min_filter && pname != tex2_gl_texture_mag_filter
		&& pname != tex2_gl_texture_wrap_s && pname != tex2_gl_texture_wrap_t
		&& pname != tex2_gl_texture_wrap_r && pname != tex2_gl_texture_priority
		&& pname != tex2_gl_texture_min_lod && pname != tex2_gl_texture_max_lod
		&& pname != tex2_gl_texture_base_level && pname != tex2_gl_texture_max_level {
		set_gl_error(gl_invalid_enum)
		return
	}
	mut p := tex2_texparams(ctx.bound_texture_2d)
	// HW-visible mirror target; absent when the id was never ensured.
	mut hw := &Texture(unsafe { nil })
	if hw_t := ctx.textures[ctx.bound_texture_2d] {
		hw = hw_t
	}
	param := int(v[0])
	match pname {
		tex2_gl_texture_min_filter {
			match param {
				tex2_gl_nearest, tex2_gl_nearest_mipmap_nearest, tex2_gl_nearest_mipmap_linear {
					p.min_filter = param
					if hw != unsafe { nil } {
						hw.min_linear = false
					}
				}
				tex2_gl_linear, tex2_gl_linear_mipmap_nearest, tex2_gl_linear_mipmap_linear {
					p.min_filter = param
					if hw != unsafe { nil } {
						hw.min_linear = true
					}
				}
				else {
					set_gl_error(gl_invalid_enum)
				}
			}
		}
		tex2_gl_texture_mag_filter {
			if param != tex2_gl_nearest && param != tex2_gl_linear {
				set_gl_error(gl_invalid_enum)
				return
			}
			p.mag_filter = param
			if hw != unsafe { nil } {
				hw.mag_linear = (param == tex2_gl_linear)
			}
		}
		tex2_gl_texture_wrap_s {
			if !tex2_valid_wrap(param) {
				set_gl_error(gl_invalid_enum)
				return
			}
			p.wrap_s = param
			if hw != unsafe { nil } {
				hw.clamp_s = (param != tex2_gl_repeat)
			}
		}
		tex2_gl_texture_wrap_t {
			if !tex2_valid_wrap(param) {
				set_gl_error(gl_invalid_enum)
				return
			}
			p.wrap_t = param
			if hw != unsafe { nil } {
				hw.clamp_t = (param != tex2_gl_repeat)
			}
		}
		tex2_gl_texture_wrap_r {
			if !tex2_valid_wrap(param) {
				set_gl_error(gl_invalid_enum)
				return
			}
			p.wrap_r = param
		}
		tex2_gl_texture_priority {
			p.priority = tex2_clamp01(v[0])
		}
		tex2_gl_texture_min_lod {
			p.min_lod = v[0]
		}
		tex2_gl_texture_max_lod {
			p.max_lod = v[0]
		}
		tex2_gl_texture_base_level {
			p.base_level = tex2_iround(v[0])
		}
		tex2_gl_texture_max_level {
			p.max_level = tex2_iround(v[0])
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

fn tex2_valid_wrap(w i32) bool {
	return w == tex2_gl_clamp || w == tex2_gl_repeat || w == tex2_gl_clamp_to_edge
		|| w == tex2_gl_clamp_to_border
}

fn tex2_bound_or_default(mut ctx &Context) bool {
	// Matches mv_gl_tex_parameteri: nothing to do without a bound texture.
	return ctx.bound_texture_2d != 0
}

@[export: 'glTexParameterf']
pub fn mv_gl_tex_parameterf(target u32, pname u32, param f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != gl_texture_2d && target != tex2_gl_texture_1d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if !tex2_bound_or_default(mut ctx) {
		return
	}
	tex2_set_tex_param(mut ctx, pname, [param, 0.0, 0.0, 0.0]!, false)
}

@[export: 'glTexParameterfv']
pub fn mv_gl_tex_parameterfv(target u32, pname u32, params &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != gl_texture_2d && target != tex2_gl_texture_1d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	if !tex2_bound_or_default(mut ctx) {
		return
	}
	mut v := [f32(0), 0, 0, 0]!
	unsafe {
		for i in 0 .. 4 {
			v[i] = params[i]
		}
	}
	tex2_set_tex_param(mut ctx, pname, v, true)
}

@[export: 'glTexParameteriv']
pub fn mv_gl_tex_parameteriv(target u32, pname u32, params &i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != gl_texture_2d && target != tex2_gl_texture_1d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	if !tex2_bound_or_default(mut ctx) {
		return
	}
	mut v := [f32(0), 0, 0, 0]!
	unsafe {
		for i in 0 .. 4 {
			v[i] = f32(params[i])
		}
	}
	tex2_set_tex_param(mut ctx, pname, v, false)
}

struct Tex2Val {
mut:
	v [4]f64
	n int
}

fn tex2_tex_param_val(id u32, pname u32) ?Tex2Val {
	p := tex2_texparams(id)
	mut out := Tex2Val{}
	match pname {
		tex2_gl_texture_min_filter {
			out.v[0] = f64(p.min_filter)
			out.n = 1
		}
		tex2_gl_texture_mag_filter {
			out.v[0] = f64(p.mag_filter)
			out.n = 1
		}
		tex2_gl_texture_wrap_s {
			out.v[0] = f64(p.wrap_s)
			out.n = 1
		}
		tex2_gl_texture_wrap_t {
			out.v[0] = f64(p.wrap_t)
			out.n = 1
		}
		tex2_gl_texture_wrap_r {
			out.v[0] = f64(p.wrap_r)
			out.n = 1
		}
		tex2_gl_texture_priority {
			out.v[0] = f64(p.priority)
			out.n = 1
		}
		tex2_gl_texture_min_lod {
			out.v[0] = f64(p.min_lod)
			out.n = 1
		}
		tex2_gl_texture_max_lod {
			out.v[0] = f64(p.max_lod)
			out.n = 1
		}
		tex2_gl_texture_base_level {
			out.v[0] = f64(p.base_level)
			out.n = 1
		}
		tex2_gl_texture_max_level {
			out.v[0] = f64(p.max_level)
			out.n = 1
		}
		tex2_gl_texture_border_color {
			for i in 0 .. 4 {
				out.v[i] = f64(p.border_color[i])
			}
			out.n = 4
		}
		tex2_gl_texture_resident {
			// Everything is pinned in GEM memory, so all textures are resident.
			out.v[0] = 1.0
			out.n = 1
		}
		else {
			return none
		}
	}
	return out
}

@[export: 'glGetTexParameterfv']
pub fn mv_gl_get_tex_parameterfv(target u32, pname u32, params &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != gl_texture_2d && target != tex2_gl_texture_1d && target != tex2_gl_texture_3d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	q := tex2_tex_param_val(ctx.bound_texture_2d, pname) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	unsafe {
		for i in 0 .. q.n {
			params[i] = f32(q.v[i])
		}
	}
}

@[export: 'glGetTexParameteriv']
pub fn mv_gl_get_tex_parameteriv(target u32, pname u32, params &i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != gl_texture_2d && target != tex2_gl_texture_1d && target != tex2_gl_texture_3d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	q := tex2_tex_param_val(ctx.bound_texture_2d, pname) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	unsafe {
		for i in 0 .. q.n {
			if pname == tex2_gl_texture_border_color {
				params[i] = tex2_iround(q.v[i] * tex2_env_int_scale)
			} else {
				params[i] = tex2_iround(q.v[i])
			}
		}
	}
}

// Level queries answer from the single bound texture image; levels above 0
// (and images never uploaded) report zero per the incomplete-texture rules.
fn tex2_level_param_val(mut ctx &Context, target u32, level i32, pname u32) ?f64 {
	valid_target := target == gl_texture_2d || target == tex2_gl_texture_1d
		|| target == tex2_gl_texture_3d
	if !valid_target {
		return none
	}
	mut has_img := false
	mut w := 0
	mut h := 0
	if target != tex2_gl_texture_3d {
		// 3D targets never have an image; 1D/2D share the single bound slot.
		if t := ctx.textures[ctx.bound_texture_2d] {
			if t.has_bo && level == 0 {
				has_img = true
				w = t.width
				h = t.height
			}
		}
	}
	match pname {
		tex2_gl_texture_width {
			return if has_img { f64(w) } else { 0.0 }
		}
		tex2_gl_texture_height {
			return if has_img { f64(h) } else { 0.0 }
		}
		tex2_gl_texture_internal_format {
			return if has_img { f64(gl_rgba) } else { 0.0 }
		}
		tex2_gl_texture_red_size, tex2_gl_texture_green_size, tex2_gl_texture_blue_size,
		tex2_gl_texture_alpha_size, tex2_gl_texture_luminance_size, tex2_gl_texture_intensity_size {
			return if has_img { 8.0 } else { 0.0 }
		}
		else {
			return none
		}
	}
}

@[export: 'glGetTexLevelParameterfv']
pub fn mv_gl_get_tex_level_parameterfv(target u32, level i32, pname u32, params &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if level < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	v := tex2_level_param_val(mut ctx, target, level, pname) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	unsafe {
		params[0] = f32(v)
	}
}

@[export: 'glGetTexLevelParameteriv']
pub fn mv_gl_get_tex_level_parameteriv(target u32, level i32, pname u32, params &i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if level < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	v := tex2_level_param_val(mut ctx, target, level, pname) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	unsafe {
		params[0] = tex2_iround(v)
	}
}

// glGetTexImage: only the RGBA/unsigned-byte fast path is honored (the
// texel bytes in the GEM buffer are stored in RGBA order as uploaded); any
// other format/type combination would need a conversion chain the upload
// path does not implement.
@[export: 'glGetTexImage']
pub fn mv_gl_get_tex_image(target u32, level i32, format u32, typ u32, pixels voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != gl_texture_2d && target != tex2_gl_texture_1d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if level != 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if pixels == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	if format != gl_rgba {
		set_gl_error(gl_invalid_enum)
		return
	}
	if typ != gl_unsigned_byte {
		set_gl_error(gl_invalid_enum)
		return
	}
	if ctx.bound_texture_2d == 0 {
		set_gl_error(gl_invalid_operation)
		return
	}
	t := ctx.textures[ctx.bound_texture_2d] or {
		set_gl_error(gl_invalid_operation)
		return
	}
	if !t.has_bo || t.bpp != 4 {
		set_gl_error(gl_invalid_operation)
		return
	}
	t.bo.wait(gl_wait_timeout_ns) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	mapped := t.bo.map(false) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	mut alignment := u64(ctx.pack_alignment)
	if alignment == 0 {
		alignment = 4
	}
	row_bytes := u64(t.width) * 4
	row_stride := ((row_bytes + alignment - 1) / alignment) * alignment
	unsafe {
		dst := &u8(pixels)
		src := &u8(mapped)
		for row in 0 .. t.height {
			C.memcpy(dst + u64(row) * row_stride, src + u64(row) * u64(t.pitch), row_bytes)
		}
	}
	t.bo.unmap() or {
		set_gl_error(gl_out_of_memory)
	}
}

@[export: 'glIsTexture']
pub fn mv_gl_is_texture(texture u32) u8 {
	ctx := current_gl_context()
	if ctx == unsafe { nil } || texture == 0 {
		return u8(0)
	}
	if t := ctx.textures[texture] {
		_ = t
		return u8(1)
	}
	return u8(0)
}

@[export: 'glPrioritizeTextures']
pub fn mv_gl_prioritize_textures(n i32, textures &u32, priorities &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if n < 0 || (n > 0 && (textures == unsafe { nil } || priorities == unsafe { nil })) {
		set_gl_error(gl_invalid_value)
		return
	}
	unsafe {
		for i in 0 .. int(n) {
			id := textures[i]
			// Names that are not texture objects are silently ignored.
			if id == 0 {
				continue
			}
			mut known := false
			if t := ctx.textures[id] {
				_ = t
				known = true
			}
			if !known {
				continue
			}
			mut p := tex2_texparams(id)
			p.priority = tex2_clamp01(f64(priorities[i]))
		}
	}
}

@[export: 'glAreTexturesResident']
pub fn mv_gl_are_textures_resident(n i32, textures &u32, residences &u8) u8 {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return u8(0)
	}
	if n < 0 || (n > 0 && (textures == unsafe { nil } || residences == unsafe { nil })) {
		set_gl_error(gl_invalid_value)
		return u8(0)
	}
	unsafe {
		for i in 0 .. int(n) {
			residences[i] = u8(1)
		}
	}
	// All texture images are pinned GEM allocations: always fully resident.
	return u8(1)
}

fn tex2_valid_texenv_mode(mode u32) bool {
	return mode == tex2_gl_modulate || mode == tex2_gl_decal || mode == gl_blend
		|| mode == tex2_gl_replace || mode == tex2_gl_add
}

fn tex2_tex_env_color_from_int(v &i32) [4]f32 {
	mut out := [f32(0), 0, 0, 0]!
	unsafe {
		for i in 0 .. 4 {
			// Integer colors are unsigned-normalized: scale by the max GLint.
			out[i] = f32(tex2_clamp01(f64(v[i]) / tex2_env_int_scale))
		}
	}
	return out
}

@[export: 'glTexEnvf']
pub fn mv_gl_tex_envf(target u32, pname u32, param f32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != tex2_gl_texture_env {
		set_gl_error(gl_invalid_enum)
		return
	}
	if pname != tex2_gl_texture_env_mode {
		set_gl_error(gl_invalid_enum)
		return
	}
	mode := u32(int(param))
	if !tex2_valid_texenv_mode(mode) {
		set_gl_error(gl_invalid_enum)
		return
	}
	tex2_env_state.mode = mode
}

@[export: 'glTexEnvi']
pub fn mv_gl_tex_envi(target u32, pname u32, param i32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != tex2_gl_texture_env {
		set_gl_error(gl_invalid_enum)
		return
	}
	if pname != tex2_gl_texture_env_mode {
		set_gl_error(gl_invalid_enum)
		return
	}
	mode := u32(param)
	if !tex2_valid_texenv_mode(mode) {
		set_gl_error(gl_invalid_enum)
		return
	}
	tex2_env_state.mode = mode
}

@[export: 'glTexEnvfv']
pub fn mv_gl_tex_envfv(target u32, pname u32, params &f32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != tex2_gl_texture_env {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	if pname == tex2_gl_texture_env_mode {
		mode := u32(int(unsafe { params[0] }))
		if !tex2_valid_texenv_mode(mode) {
			set_gl_error(gl_invalid_enum)
			return
		}
		tex2_env_state.mode = mode
		return
	}
	if pname == tex2_gl_texture_env_color {
		unsafe {
			for i in 0 .. 4 {
				tex2_env_state.color[i] = tex2_clamp01(f64(params[i]))
			}
		}
		return
	}
	set_gl_error(gl_invalid_enum)
}

@[export: 'glTexEnviv']
pub fn mv_gl_tex_enviv(target u32, pname u32, params &i32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != tex2_gl_texture_env {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	if pname == tex2_gl_texture_env_mode {
		mode := u32(unsafe { params[0] })
		if !tex2_valid_texenv_mode(mode) {
			set_gl_error(gl_invalid_enum)
			return
		}
		tex2_env_state.mode = mode
		return
	}
	if pname == tex2_gl_texture_env_color {
		tex2_env_state.color = tex2_tex_env_color_from_int(params)
		return
	}
	set_gl_error(gl_invalid_enum)
}

@[export: 'glGetTexEnvfv']
pub fn mv_gl_get_tex_envfv(target u32, pname u32, params &f32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != tex2_gl_texture_env {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	if pname == tex2_gl_texture_env_mode {
		unsafe {
			params[0] = f32(tex2_env_state.mode)
		}
		return
	}
	if pname == tex2_gl_texture_env_color {
		unsafe {
			for i in 0 .. 4 {
				params[i] = tex2_env_state.color[i]
			}
		}
		return
	}
	set_gl_error(gl_invalid_enum)
}

@[export: 'glGetTexEnviv']
pub fn mv_gl_get_tex_enviv(target u32, pname u32, params &i32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != tex2_gl_texture_env {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	if pname == tex2_gl_texture_env_mode {
		unsafe {
			params[0] = i32(tex2_env_state.mode)
		}
		return
	}
	if pname == tex2_gl_texture_env_color {
		unsafe {
			for i in 0 .. 4 {
				params[i] = tex2_iround(tex2_env_state.color[i] * tex2_env_int_scale)
			}
		}
		return
	}
	set_gl_error(gl_invalid_enum)
}

fn tex2_valid_texgen_mode(coord u32, mode u32) bool {
	if mode == tex2_gl_eye_linear || mode == tex2_gl_object_linear {
		return true
	}
	// Sphere mapping and normal/reflection mapping apply only to s and t.
	if mode == tex2_gl_sphere_map || mode == tex2_gl_normal_map || mode == tex2_gl_reflection_map {
		return coord == tex2_gl_s || coord == tex2_gl_t
	}
	return false
}

fn tex2_texgen_scalar(coord u32, pname u32, param f64) bool {
	mut g := tex2_gen_for(coord)
	if pname != tex2_gl_texture_gen_mode {
		set_gl_error(gl_invalid_enum)
		return false
	}
	mode := u32(tex2_iround(param))
	if !tex2_valid_texgen_mode(coord, mode) {
		set_gl_error(gl_invalid_enum)
		return false
	}
	g.mode = mode
	return true
}

fn tex2_texgen_vector(coord u32, pname u32, params &f64) bool {
	mut g := tex2_gen_for(coord)
	if pname == tex2_gl_texture_gen_mode {
		return tex2_texgen_scalar(coord, pname, unsafe { params[0] })
	}
	if pname != tex2_gl_object_plane && pname != tex2_gl_eye_plane {
		set_gl_error(gl_invalid_enum)
		return false
	}
	unsafe {
		for i in 0 .. 4 {
			v := params[i]
			if pname == tex2_gl_object_plane {
				g.obj_plane[i] = v
			} else {
				g.eye_plane[i] = v
			}
		}
	}
	return true
}

@[export: 'glTexGend']
pub fn mv_gl_tex_gend(coord u32, pname u32, param f64) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if coord < tex2_gl_s || coord > tex2_gl_q {
		set_gl_error(gl_invalid_enum)
		return
	}
	tex2_texgen_scalar(coord, pname, param)
}

@[export: 'glTexGenf']
pub fn mv_gl_tex_genf(coord u32, pname u32, param f32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if coord < tex2_gl_s || coord > tex2_gl_q {
		set_gl_error(gl_invalid_enum)
		return
	}
	tex2_texgen_scalar(coord, pname, f64(param))
}

@[export: 'glTexGeni']
pub fn mv_gl_tex_geni(coord u32, pname u32, param i32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if coord < tex2_gl_s || coord > tex2_gl_q {
		set_gl_error(gl_invalid_enum)
		return
	}
	tex2_texgen_scalar(coord, pname, f64(param))
}

@[export: 'glTexGendv']
pub fn mv_gl_tex_gendv(coord u32, pname u32, params &f64) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if coord < tex2_gl_s || coord > tex2_gl_q {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	tex2_texgen_vector(coord, pname, params)
}

@[export: 'glTexGenfv']
pub fn mv_gl_tex_genfv(coord u32, pname u32, params &f32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if coord < tex2_gl_s || coord > tex2_gl_q {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut v := [f64(0), 0, 0, 0]!
	unsafe {
		for i in 0 .. 4 {
			v[i] = f64(params[i])
		}
	}
	tex2_texgen_vector(coord, pname, &v[0])
}

@[export: 'glTexGeniv']
pub fn mv_gl_tex_geniv(coord u32, pname u32, params &i32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if coord < tex2_gl_s || coord > tex2_gl_q {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut v := [f64(0), 0, 0, 0]!
	unsafe {
		for i in 0 .. 4 {
			v[i] = f64(params[i])
		}
	}
	tex2_texgen_vector(coord, pname, &v[0])
}

fn tex2_get_texgen(coord u32, pname u32, set fn (voidptr, int, f64), out voidptr) {
	g := tex2_gen_for(coord)
	match pname {
		tex2_gl_texture_gen_mode {
			set(out, 0, f64(g.mode))
		}
		tex2_gl_object_plane, tex2_gl_eye_plane {
			for i in 0 .. 4 {
				v := if pname == tex2_gl_object_plane { g.obj_plane[i] } else { g.eye_plane[i] }
				set(out, i, v)
			}
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

@[export: 'glGetTexGendv']
pub fn mv_gl_get_tex_gendv(coord u32, pname u32, params &f64) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if coord < tex2_gl_s || coord > tex2_gl_q {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	tex2_get_texgen(coord, pname, fn (p voidptr, i int, v f64) {
		unsafe {
			(&f64(p))[i] = v
		}
	}, voidptr(params))
}

@[export: 'glGetTexGenfv']
pub fn mv_gl_get_tex_genfv(coord u32, pname u32, params &f32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if coord < tex2_gl_s || coord > tex2_gl_q {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	tex2_get_texgen(coord, pname, fn (p voidptr, i int, v f64) {
		unsafe {
			(&f32(p))[i] = f32(v)
		}
	}, voidptr(params))
}

@[export: 'glGetTexGeniv']
pub fn mv_gl_get_tex_geniv(coord u32, pname u32, params &i32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if coord < tex2_gl_s || coord > tex2_gl_q {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	tex2_get_texgen(coord, pname, fn (p voidptr, i int, v f64) {
		unsafe {
			(&i32(p))[i] = tex2_iround(v)
		}
	}, voidptr(params))
}

fn tex2_pixel_transfer_set(pname u32, v f64, is_int bool) bool {
	mut p := tex2_pixel_xfer
	match pname {
		tex2_gl_map_color {
			p.map_color = (v != 0.0)
		}
		tex2_gl_index_shift {
			shift := tex2_iround(v)
			if shift < 0 || shift > 31 {
				set_gl_error(gl_invalid_value)
				return false
			}
			p.index_shift = shift
		}
		tex2_gl_index_offset {
			p.index_offset = tex2_iround(v)
		}
		tex2_gl_red_scale { p.red_scale = f32(v) }
		tex2_gl_red_bias { p.red_bias = f32(v) }
		tex2_gl_green_scale { p.green_scale = f32(v) }
		tex2_gl_green_bias { p.green_bias = f32(v) }
		tex2_gl_blue_scale { p.blue_scale = f32(v) }
		tex2_gl_blue_bias { p.blue_bias = f32(v) }
		tex2_gl_alpha_scale { p.alpha_scale = f32(v) }
		tex2_gl_alpha_bias { p.alpha_bias = f32(v) }
		tex2_gl_depth_scale { p.depth_scale = f32(v) }
		tex2_gl_depth_bias { p.depth_bias = f32(v) }
		else {
			_ = is_int
			set_gl_error(gl_invalid_enum)
			return false
		}
	}
	return true
}

@[export: 'glPixelTransferf']
pub fn mv_gl_pixel_transferf(pname u32, param f32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	tex2_pixel_transfer_set(pname, f64(param), false)
}

@[export: 'glPixelTransferi']
pub fn mv_gl_pixel_transferi(pname u32, param i32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	tex2_pixel_transfer_set(pname, f64(param), true)
}

@[export: 'glPixelZoom']
pub fn mv_gl_pixel_zoom(xfactor f32, yfactor f32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	tex2_zoom_x = xfactor
	tex2_zoom_y = yfactor
}

// Full validation shared by the three setters; error is raised here.
fn tex2_pixel_map_check(mp u32, mapsize i32) bool {
	if tex2_pixel_map_index(mp) == none {
		set_gl_error(gl_invalid_enum)
		return false
	}
	if mapsize < 1 || mapsize > tex2_max_pixel_map_table {
		set_gl_error(gl_invalid_value)
		return false
	}
	// Index lookup maps (I_TO_I, S_TO_S) must have power-of-two sizes.
	if mp == tex2_gl_pixel_map_i_to_i || mp == tex2_gl_pixel_map_s_to_s {
		if mapsize & (mapsize - 1) != 0 {
			set_gl_error(gl_invalid_value)
			return false
		}
	}
	return true
}

// Insert a validated map: no checks here, callers validate size and pointer.
fn tex2_pixel_map_insert(mp u32, mapsize int, values &f32) {
	mut p := tex2_pixel_map_entry(mp)
	mut vals := []f32{len: mapsize}
	unsafe {
		for i in 0 .. mapsize {
			vals[i] = values[i]
		}
	}
	p.values = vals
	p.size = mapsize
}

fn tex2_pixel_map_store(mp u32, mapsize i32, values &f32) bool {
	if !tex2_pixel_map_check(mp, mapsize) {
		return false
	}
	if values == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return false
	}
	tex2_pixel_map_insert(mp, int(mapsize), values)
	return true
}

@[export: 'glPixelMapfv']
pub fn mv_gl_pixel_mapfv(mp u32, mapsize i32, values &f32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	tex2_pixel_map_store(mp, mapsize, values)
}

@[export: 'glPixelMapuiv']
pub fn mv_gl_pixel_mapuiv(mp u32, mapsize i32, values &u32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	// Validate before allocating, so a bad size can never panic on conversion.
	if !tex2_pixel_map_check(mp, mapsize) {
		return
	}
	if values == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	// Convert the unsigned integers to the canonical float map storage.
	mut fvals := []f32{len: int(mapsize)}
	unsafe {
		for i in 0 .. int(mapsize) {
			fvals[i] = f32(f64(values[i]) / 4294967295.0)
		}
	}
	tex2_pixel_map_insert(mp, int(mapsize), unsafe { &f32(fvals.data) })
}

@[export: 'glPixelMapusv']
pub fn mv_gl_pixel_mapusv(mp u32, mapsize i32, values &u16) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if !tex2_pixel_map_check(mp, mapsize) || values == unsafe { nil } {
		if tex2_pixel_map_index(mp) != none && values == unsafe { nil } {
			set_gl_error(gl_invalid_value)
		}
		return
	}
	mut fvals := []f32{len: int(mapsize)}
	unsafe {
		for i in 0 .. int(mapsize) {
			fvals[i] = f32(f64(values[i]) / 65535.0)
		}
	}
	tex2_pixel_map_insert(mp, int(mapsize), unsafe { &f32(fvals.data) })
}

@[export: 'glGetPixelMapfv']
pub fn mv_gl_get_pixel_mapfv(mp u32, values &f32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if tex2_pixel_map_index(mp) == none {
		set_gl_error(gl_invalid_enum)
		return
	}
	if values == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	p := tex2_pixel_map_entry(mp)
	unsafe {
		for i in 0 .. p.size {
			values[i] = p.values[i]
		}
	}
}

@[export: 'glGetPixelMapuiv']
pub fn mv_gl_get_pixel_mapuiv(mp u32, values &u32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if tex2_pixel_map_index(mp) == none {
		set_gl_error(gl_invalid_enum)
		return
	}
	if values == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	p := tex2_pixel_map_entry(mp)
	unsafe {
		for i in 0 .. p.size {
			values[i] = u32(tex2_iround(tex2_clamp01(f64(p.values[i])) * 4294967295.0))
		}
	}
}

@[export: 'glGetPixelMapusv']
pub fn mv_gl_get_pixel_mapusv(mp u32, values &u16) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if tex2_pixel_map_index(mp) == none {
		set_gl_error(gl_invalid_enum)
		return
	}
	if values == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	p := tex2_pixel_map_entry(mp)
	unsafe {
		for i in 0 .. p.size {
			values[i] = u16(tex2_iround(tex2_clamp01(f64(p.values[i])) * 65535.0))
		}
	}
}

fn tex2_valid_pixel_format(format u32) bool {
	return format == gl_rgb || format == gl_rgba || format == gl_red || format == gl_alpha
		|| format == gl_luminance || format == tex2_gl_luminance_alpha
		|| format == tex2_gl_color_index || format == tex2_gl_stencil_index
		|| format == tex2_gl_depth_component || format == tex2_gl_bgr || format == tex2_gl_bgra
}

fn tex2_valid_pixel_type(typ u32) bool {
	return typ == gl_unsigned_byte || typ == tex2_gl_unsigned_short || typ == tex2_gl_unsigned_int
		|| typ == gl_float || typ == tex2_gl_bitmap
}

// glDrawPixels: the gen9 pipeline draws triangles and blits; there is no
// pixel rasterization path, so after spec validation the operation is
// rejected with GL_INVALID_OPERATION. Zero-sized draws are a legal no-op.
@[export: 'glDrawPixels']
pub fn mv_gl_draw_pixels(width i32, height i32, format u32, typ u32, pixels voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if width < 0 || height < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if width == 0 || height == 0 {
		return
	}
	if pixels == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	if !tex2_valid_pixel_format(format) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if !tex2_valid_pixel_type(typ) {
		set_gl_error(gl_invalid_enum)
		return
	}
	// No hardware path for pixel rasterization.
	set_gl_error(gl_invalid_operation)
}

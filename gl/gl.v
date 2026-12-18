module gl

import drm
import intel.gen9

fn C.mv_trace_enabled() int
fn C.mv_trace(fmt &char, ...)

fn trace_str(s string) &char {
	return &char(s.str)
}

// mesa-v is built as a shared library with V's Boehm GC embedded. When it is
// loaded into a foreign process that runs its own Boehm GC (e.g. a V app like
// vinecraft), both copies default to the same suspend/restart signals
// (SIGRTMIN+6/+5), and whichever registers last clobbers the other's
// stop-the-world handlers -> "Signals delivery fails constantly" aborts in
// the host app. Pin our copy to private high RT signals via -D defines that
// gc.c honors (`#ifndef SIG_SUSPEND` / `#ifndef SIG_THR_RESTART`).
#flag linux -DSIG_SUSPEND=44
#flag linux -DSIG_THR_RESTART=45

// Boehm in a shared library must never run stop-the-world inside the host
// process: with automatic collection disabled, our copy only services
// allocation (bounded after warm-up via the scratch pools below) and leaves
// the host application's GC fully in charge of the process.
fn C.GC_disable()

fn C.memcpy(dst voidptr, src voidptr, n u64) voidptr

const gl_no_error = u32(0)
const gl_invalid_enum = u32(0x0500)
const gl_invalid_value = u32(0x0501)
const gl_invalid_operation = u32(0x0502)
const gl_out_of_memory = u32(0x0505)

const gl_triangles = u32(0x0004)
const gl_quads = u32(0x0007)
const gl_color_buffer_bit = u32(0x00004000)
const gl_depth_buffer_bit = u32(0x00000100)
const gl_stencil_buffer_bit = u32(0x00000400)

const gl_zero = u32(0)
const gl_one = u32(1)
const gl_src_color = u32(0x0300)
const gl_one_minus_src_color = u32(0x0301)
const gl_src_alpha = u32(0x0302)
const gl_one_minus_src_alpha = u32(0x0303)
const gl_dst_alpha = u32(0x0304)
const gl_one_minus_dst_alpha = u32(0x0305)
const gl_dst_color = u32(0x0306)
const gl_one_minus_dst_color = u32(0x0307)

const gl_cull_face = u32(0x0b44)
const gl_depth_test = u32(0x0b71)
const gl_viewport = u32(0x0ba2)
const gl_blend = u32(0x0be2)
const gl_scissor_box = u32(0x0c10)
const gl_scissor_test = u32(0x0c11)
const gl_texture_cube_map_seamless = u32(0x884f)
const gl_polygon_offset_fill = u32(0x8037)
const gl_num_extensions = u32(0x821d)
const gl_unpack_alignment = u32(0x0cf5)
const gl_pack_alignment = u32(0x0d05)
const gl_max_texture_size = u32(0x0d33)
const gl_texture_2d = u32(0x0de1)
const gl_texture_2d_array = u32(0x8c1a)
const gl_modelview = u32(0x1700)
const gl_projection = u32(0x1701)
const gl_major_version = u32(0x821b)
const gl_minor_version = u32(0x821c)

const gl_vendor = u32(0x1f00)
const gl_renderer = u32(0x1f01)
const gl_version = u32(0x1f02)
const gl_extensions = u32(0x1f03)
const gl_shading_language_version = u32(0x8b8c)

const gl_unsigned_byte = u32(0x1401)
const gl_unsigned_int_8_8_8_8_rev = u32(0x8367)
const gl_float = u32(0x1406)
const gl_red = u32(0x1903)
const gl_alpha = u32(0x1906)
const gl_rgb = u32(0x1907)
const gl_rgba = u32(0x1908)
const gl_bgra = u32(0x80e1)
const gl_luminance = u32(0x1909)
const gl_unpack_row_length = u32(0x0cf2)
const gl_unpack_skip_rows = u32(0x0cf3)
const gl_unpack_skip_pixels = u32(0x0cf4)
const gl_pack_row_length = u32(0x0d02)
const gl_max_viewport_dims = u32(0x0d3a)
const gl_max_renderbuffer_size = u32(0x84e8)
const gl_texture_swizzle_r = u32(0x8e42)
const gl_texture_swizzle_a = u32(0x8e45)
const gl_clamp_to_border = i32(0x812d)

const gl_texture_mag_filter = u32(0x2800)
const gl_texture_min_filter = u32(0x2801)
const gl_texture_wrap_s = u32(0x2802)
const gl_texture_wrap_t = u32(0x2803)
const gl_nearest = i32(0x2600)
const gl_linear = i32(0x2601)
const gl_clamp = i32(0x2900)
const gl_repeat = i32(0x2901)
const gl_clamp_to_edge = i32(0x812f)

const gl_vertex_array = u32(0x8074)
const gl_color_array = u32(0x8076)
const gl_texture_coord_array = u32(0x8078)

fn C.memset(s voidptr, c int, n u64) voidptr

fn clamp_unit(v f32) f32 {
	if v < 0.0 {
		return 0.0
	}
	if v > 1.0 {
		return 1.0
	}
	return v
}

fn color_to_u8(v f32) u8 {
	return u8(int(clamp_unit(v) * 255.0 + 0.5))
}

fn pack_clear_color(c [4]f32, is_bgra bool) u32 {
	r := u32(color_to_u8(c[0]))
	g := u32(color_to_u8(c[1]))
	b := u32(color_to_u8(c[2]))
	a := u32(color_to_u8(c[3]))
	if is_bgra {
		return b | (g << 8) | (r << 16) | (a << 24)
	}
	// Linear RGBA surface: lowest byte is R, highest byte is A.
	return r | (g << 8) | (b << 16) | (a << 24)
}

const gl_extensions_str = c'GL_OES_EGL_image GL_ARB_framebuffer_object GL_EXT_framebuffer_object GL_ARB_vertex_array_object GL_OES_vertex_array_object GL_ARB_texture_border_clamp GL_OES_texture_border_clamp GL_ARB_texture_non_power_of_two GL_ARB_texture_rg GL_EXT_texture_format_BGRA8888 GL_ARB_map_buffer_range GL_ARB_texture_swizzle GL_EXT_unpack_subimage'

@[export: 'glGetString']
pub fn mv_gl_get_string(name u32) &char {
	if g_current_context == unsafe { nil } {
		return unsafe { &char(nil) }
	}
	return match name {
		gl_vendor { c'mesa-v' }
		gl_renderer { c'mesa-v Intel Iris (Gen9)' }
		gl_version { c'3.3 mesa-v 0.0.1' }
		gl_shading_language_version { c'3.30 mesa-v' }
		gl_extensions { gl_extensions_str }
		else {
			set_gl_error(gl_invalid_enum)
			unsafe { &char(nil) }
		}
	}
}

@[export: 'glGetError']
pub fn mv_gl_get_error() u32 {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return gl_no_error
	}
	err := ctx.last_error
	ctx.last_error = gl_no_error
	return err
}

@[export: 'glEnable']
pub fn mv_gl_enable(cap u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	match cap {
		gl_scissor_test { ctx.scissor_test_enabled = true }
		gl_blend { ctx.blend_enabled = true }
		gl_texture_2d { ctx.texture_2d_enabled = true }
		gl_depth_test { ctx.depth_test_enabled = true }
		gl_cull_face { ctx.cull_face_enabled = true }
		gl_polygon_offset_fill { ctx.polygon_offset_enabled = true }
		gl_texture_cube_map_seamless, 0x0b70, 0x0b90, 0x0bd0, 0x8037, 0x809d, 0x809e, 0x8642,
		0x8db9 {
			// Accept standard 3D caps (FOG/STENCIL_TEST/DITHER/POLYGON_OFFSET_FILL/MULTISAMPLE/SAMPLE_ALPHA_TO_COVERAGE/PROGRAM_POINT_SIZE/FRAMEBUFFER_SRGB/seamless cubemap).
		}
		else { set_gl_error(gl_invalid_enum) }
	}
}

@[export: 'glDisable']
pub fn mv_gl_disable(cap u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	match cap {
		gl_scissor_test { ctx.scissor_test_enabled = false }
		gl_blend { ctx.blend_enabled = false }
		gl_texture_2d { ctx.texture_2d_enabled = false }
		gl_depth_test { ctx.depth_test_enabled = false }
		gl_cull_face { ctx.cull_face_enabled = false }
		gl_polygon_offset_fill { ctx.polygon_offset_enabled = false }
		gl_texture_cube_map_seamless, 0x0b70, 0x0b90, 0x0bd0, 0x8037, 0x809d, 0x809e, 0x8642,
		0x8db9 {
		}
		else { set_gl_error(gl_invalid_enum) }
	}
}

fn gl_blend_to_gen9(factor u32) ?u32 {
	return match factor {
		gl_zero { gen9.blend_zero }
		gl_one { gen9.blend_one }
		gl_src_color { gen9.blend_src_color }
		gl_one_minus_src_color { gen9.blend_inv_src_color }
		gl_src_alpha { gen9.blend_src_alpha }
		gl_one_minus_src_alpha { gen9.blend_inv_src_alpha }
		gl_dst_alpha { gen9.blend_dst_alpha }
		gl_one_minus_dst_alpha { gen9.blend_inv_dst_alpha }
		gl_dst_color { gen9.blend_dst_color }
		gl_one_minus_dst_color { gen9.blend_inv_dst_color }
		else { none }
	}
}

@[export: 'glBlendFunc']
pub fn mv_gl_blend_func(sfactor u32, dfactor u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	src := gl_blend_to_gen9(sfactor) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	dst := gl_blend_to_gen9(dfactor) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	ctx.blend_src = src
	ctx.blend_dst = dst
	ctx.blend_src_alpha = src
	ctx.blend_dst_alpha = dst
}

@[export: 'glBlendFuncSeparate']
pub fn mv_gl_blend_func_separate(src_rgb u32, dst_rgb u32, src_alpha u32, dst_alpha u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	sr := gl_blend_to_gen9(src_rgb) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	dr := gl_blend_to_gen9(dst_rgb) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	sa := gl_blend_to_gen9(src_alpha) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	da := gl_blend_to_gen9(dst_alpha) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	ctx.blend_src = sr
	ctx.blend_dst = dr
	ctx.blend_src_alpha = sa
	ctx.blend_dst_alpha = da
}

@[export: 'glClearColor']
pub fn mv_gl_clear_color(red f32, green f32, blue f32, alpha f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	ctx.clear_color = [clamp_unit(red), clamp_unit(green), clamp_unit(blue), clamp_unit(alpha)]!
}

@[export: 'glClear']
pub fn mv_gl_clear(mask u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || g_current_display == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if (mask & (gl_color_buffer_bit | gl_depth_buffer_bit)) == 0 {
		return
	}
	rt := current_draw_target(ctx) or {
		set_gl_error(gl_invalid_operation)
		return
	}
	// Flush pending 3D draws before BLT/CPU clear so ordering is preserved.
	gen9.flush_render_batch() or {}
	if (mask & gl_depth_buffer_bit) != 0 {
		depth_bo, _ := unsafe { ensure_draw_depth_buffer(ctx, rt.width, rt.height) }
		if depth_bo != unsafe { nil } {
			ff_ready()
			gen9.clear_depth_buffer(&g_current_display.mgr, depth_bo, f32(g_ff_state.clear_depth)) or {}
		}
	}
	if (mask & gl_color_buffer_bit) == 0 {
		return
	}
	mut x := 0
	mut y := 0
	mut width := rt.width
	mut height := rt.height
	if ctx.scissor_test_enabled {
		x = ctx.scissor[0]
		y = ctx.scissor[1]
		width = ctx.scissor[2]
		height = ctx.scissor[3]
		if x < 0 {
			width += x
			x = 0
		}
		if y < 0 {
			height += y
			y = 0
		}
		if x + width > rt.width {
			width = rt.width - x
		}
		if y + height > rt.height {
			height = rt.height - y
		}
	}
	if width <= 0 || height <= 0 {
		return
	}
	// Default surfaces flip Y (GL bottom-left -> top-left scanout);
	// FBOs store GL y=0 directly at memory row 0.
	blt_y := if rt.is_fbo { y } else { rt.height - (y + height) }
	if rt.bpp == 1 {
		// R8 FBO clear via CPU map (XY_COLOR_BLT is 32-bit only here).
		rt.bo.wait(gl_wait_timeout_ns) or {}
		mapped := rt.bo.map(true) or {
			set_gl_error(gl_out_of_memory)
			return
		}
		val := int(color_to_u8(ctx.clear_color[0]))
		unsafe {
			base := &u8(mapped)
			for row in 0 .. height {
				C.memset(base + u64(blt_y + row) * u64(rt.pitch) + u64(x), val, u64(width))
			}
		}
		rt.bo.unmap() or {}
		return
	}
	color := pack_clear_color(ctx.clear_color, rt.is_bgra)
	mut batch := gen9.new_batch(&g_current_display.mgr) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	batch.ring = drm.exec_blt
	batch.emit_xy_color_blt(rt.bo, 0, u32(x), u32(blt_y), u32(width), u32(height), rt.pitch, color)
	batch.finish()
	batch.submit() or {
		batch.release()
		set_gl_error(gl_out_of_memory)
		return
	}
	batch.release()
}

@[export: 'glViewport']
pub fn mv_gl_viewport(x i32, y i32, width i32, height i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if width < 0 || height < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	ctx.viewport = [int(x), int(y), int(width), int(height)]!
}

@[export: 'glScissor']
pub fn mv_gl_scissor(x i32, y i32, width i32, height i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if width < 0 || height < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	ctx.scissor = [int(x), int(y), int(width), int(height)]!
}

@[export: 'glGetIntegerv']
pub fn mv_gl_get_integerv(pname u32, data &i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if data == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	match pname {
		gl_viewport {
			for i in 0 .. 4 {
				unsafe {
					data[i] = i32(ctx.viewport[i])
				}
			}
		}
		gl_scissor_box {
			for i in 0 .. 4 {
				unsafe {
					data[i] = i32(ctx.scissor[i])
				}
			}
		}
		gl_scissor_test {
			unsafe {
				data[0] = if ctx.scissor_test_enabled { 1 } else { 0 }
			}
		}
		gl_pack_alignment {
			unsafe {
				data[0] = i32(ctx.pack_alignment)
			}
		}
		gl_major_version {
			unsafe {
				data[0] = 3
			}
		}
		gl_minor_version {
			unsafe {
				data[0] = 3
			}
		}
		gl_num_extensions {
			unsafe {
				data[0] = i32(gl_extension_list.len)
			}
		}
		0x821e { // GL_CONTEXT_FLAGS
			unsafe {
				data[0] = ctx.gl_context_flags
			}
		}
		0x9126 { // GL_CONTEXT_PROFILE_MASK
			unsafe {
				data[0] = ctx.gl_profile_mask
			}
		}
		0x88ff { // GL_MAX_ARRAY_TEXTURE_LAYERS
			unsafe {
				data[0] = 256
			}
		}
		0x8872, 0x8b4d { // GL_MAX_TEXTURE_IMAGE_UNITS / GL_MAX_COMBINED_TEXTURE_IMAGE_UNITS
			unsafe {
				data[0] = 16
			}
		}
		0x8b4a { // GL_MAX_VERTEX_UNIFORM_COMPONENTS
			unsafe {
				data[0] = 4096
			}
		}
		0x8869 { // GL_MAX_VERTEX_ATTRIBS
			unsafe {
				data[0] = 16
			}
		}
		0x8cdf { // GL_MAX_COLOR_ATTACHMENTS
			unsafe {
				data[0] = 1
			}
		}
		0x851c { // GL_MAX_CUBE_MAP_TEXTURE_SIZE
			unsafe {
				data[0] = 4096
			}
		}
		0x8073 { // GL_MAX_3D_TEXTURE_SIZE
			unsafe {
				data[0] = 256
			}
		}
		0x84ff { // GL_MAX_TEXTURE_MAX_ANISOTROPY_EXT
			unsafe {
				data[0] = 1
			}
		}
		gl_max_texture_size, gl_max_renderbuffer_size {
			unsafe {
				data[0] = 4096
			}
		}
		0x80a9, 0x0d50 { // GL_SAMPLES / GL_SUBPIXEL_BITS
			unsafe {
				data[0] = 0
			}
		}
		0x8c8a { // GL_MAX_TEXTURE_LOD_BIAS
			unsafe {
				data[0] = 0
			}
		}
		0x8d57 { // GL_MAX_SAMPLES
			unsafe {
				data[0] = 1
			}
		}
		0x8b8d { // GL_CURRENT_PROGRAM
			unsafe {
				data[0] = i32(ctx.current_program)
			}
		}
		0x8a28 { // GL_UNIFORM_BUFFER_BINDING
			unsafe { data[0] = i32(ctx.bound_uniform_buf) }
		}
		0x8894, 0x8895 { // GL_ARRAY_BUFFER_BINDING / GL_ELEMENT_ARRAY_BUFFER_BINDING
			unsafe {
				data[0] = if pname == 0x8894 {
					i32(ctx.bound_array_buf)
				} else {
					i32(ctx.bound_element_buf)
				}
			}
		}
		0x8ca6, 0x8ca7, 0x8ca8, 0x8ca9 { // GL_FRAMEBUFFER_BINDING / DRAW / READ
			unsafe {
				data[0] = if pname == 0x8ca8 {
					i32(ctx.bound_read_fbo)
				} else {
					i32(ctx.bound_draw_fbo)
				}
			}
		}
		gl_max_viewport_dims {
			unsafe {
				data[0] = 4096
				data[1] = 4096
			}
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

@[export: 'glPixelStorei']
pub fn mv_gl_pixel_storei(pname u32, param i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	match pname {
		gl_pack_alignment {
			if param != 1 && param != 2 && param != 4 && param != 8 {
				set_gl_error(gl_invalid_value)
				return
			}
			ctx.pack_alignment = int(param)
		}
		gl_unpack_alignment {
			if param != 1 && param != 2 && param != 4 && param != 8 {
				set_gl_error(gl_invalid_value)
				return
			}
			ctx.unpack_alignment = int(param)
		}
		gl_unpack_row_length {
			if param < 0 {
				set_gl_error(gl_invalid_value)
				return
			}
			ctx.unpack_row_length = int(param)
		}
		gl_unpack_skip_rows {
			if param < 0 {
				set_gl_error(gl_invalid_value)
				return
			}
			ctx.unpack_skip_rows = int(param)
		}
		gl_unpack_skip_pixels {
			if param < 0 {
				set_gl_error(gl_invalid_value)
				return
			}
			ctx.unpack_skip_pixels = int(param)
		}
		gl_pack_row_length {
			if param < 0 {
				set_gl_error(gl_invalid_value)
				return
			}
			ctx.pack_row_length = int(param)
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

@[export: 'glReadPixels']
pub fn mv_gl_read_pixels(x i32, y i32, width i32, height i32, format u32, typ u32, pixels voidptr) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	rt := current_read_target(ctx) or {
		set_gl_error(gl_invalid_operation)
		return
	}
	dst_ptr := if ctx.bound_pixel_pack != 0 {
		pbo := ctx.buffers[ctx.bound_pixel_pack] or {
			set_gl_error(gl_invalid_operation)
			return
		}
		off := uint(pixels)
		if off < uint(pbo.data.len) {
			unsafe { voidptr(&pbo.data[0] + off) }
		} else {
			set_gl_error(gl_invalid_operation)
			return
		}
	} else {
		pixels
	}
	if dst_ptr == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	if width < 0 || height < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if format != gl_rgba && format != gl_bgra && format != gl_red && format != gl_alpha {
		set_gl_error(gl_invalid_enum)
		return
	}
	if typ != gl_unsigned_byte && typ != gl_unsigned_int_8_8_8_8_rev {
		set_gl_error(gl_invalid_enum)
		return
	}
	if x < 0 || y < 0 || x + width > rt.width || y + height > rt.height {
		set_gl_error(gl_invalid_value)
		return
	}
	gen9.flush_render_batch() or {}
	rt.bo.wait(gl_wait_timeout_ns) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	mapped := rt.bo.map(false) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	mut alignment := u64(ctx.pack_alignment)
	if alignment == 0 {
		alignment = 4
	}
	dst_bpp := if format == gl_red || format == gl_alpha { u64(1) } else { u64(4) }
	row_pixels := if ctx.pack_row_length > 0 { u64(ctx.pack_row_length) } else { u64(width) }
	row_bytes := u64(width) * dst_bpp
	row_stride := ((row_pixels * dst_bpp + alignment - 1) / alignment) * alignment
	want_bgra := (format == gl_bgra)
	unsafe {
		dst := &u8(dst_ptr)
		src := &u8(mapped)
		for row in 0 .. height {
			// Default surfaces are stored top-down; FBOs store GL y=0 at row 0.
			src_y := if rt.is_fbo { int(y) + row } else { rt.height - 1 - (int(y) + row) }
			drow := dst + u64(row) * row_stride
			srow := src + u64(src_y) * u64(rt.pitch) + u64(x) * u64(rt.bpp)
			if dst_bpp == 1 && rt.bpp == 1 {
				C.memcpy(drow, srow, row_bytes)
			} else if dst_bpp == 1 && rt.bpp == 4 {
				for col in 0 .. int(width) {
					drow[col] = if format == gl_alpha {
						srow[col * 4 + 3]
					} else {
						srow[col * 4 + 0]
					}
				}
			} else if want_bgra != rt.is_bgra {
				for col in 0 .. int(width) {
					off := col * 4
					drow[off + 0] = srow[off + 2]
					drow[off + 1] = srow[off + 1]
					drow[off + 2] = srow[off + 0]
					drow[off + 3] = srow[off + 3]
				}
			} else {
				C.memcpy(drow, srow, row_bytes)
			}
		}
	}
	rt.bo.unmap() or {
		set_gl_error(gl_out_of_memory)
	}
}

@[export: 'glFinish']
pub fn mv_gl_finish() {
	gen9.flush_render_batch() or {
		set_gl_error(gl_out_of_memory)
	}
	ctx := current_gl_context()
	if ctx != unsafe { nil } {
		if rt := current_draw_target(ctx) {
			rt.bo.wait(gl_wait_timeout_ns) or { set_gl_error(gl_out_of_memory) }
		}
		if rt := current_read_target(ctx) {
			rt.bo.wait(gl_wait_timeout_ns) or { set_gl_error(gl_out_of_memory) }
		}
		return
	}
	wait_surface(g_draw_surface) or {
		set_gl_error(gl_out_of_memory)
	}
	wait_surface(g_read_surface) or {
		set_gl_error(gl_out_of_memory)
	}
}

@[export: 'glFlush']
pub fn mv_gl_flush() {
	gen9.flush_render_batch() or {
		set_gl_error(gl_out_of_memory)
	}
}

@[export: 'glColor4f']
pub fn mv_gl_color4f(red f32, green f32, blue f32, alpha f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	ctx.color = [clamp_unit(red), clamp_unit(green), clamp_unit(blue), clamp_unit(alpha)]!
}

@[export: 'glColor3f']
pub fn mv_gl_color3f(red f32, green f32, blue f32) {
	mv_gl_color4f(red, green, blue, 1.0)
}

@[export: 'glColor4ub']
pub fn mv_gl_color4ub(red u8, green u8, blue u8, alpha u8) {
	mv_gl_color4f(f32(red) / 255.0, f32(green) / 255.0, f32(blue) / 255.0, f32(alpha) / 255.0)
}

@[export: 'glTexCoord2f']
pub fn mv_gl_tex_coord2f(s f32, t f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	ctx.texcoord = [s, t]!
}

fn mul_mat4(a [16]f32, b [16]f32) [16]f32 {
	mut out := [16]f32{}
	for col in 0 .. 4 {
		for row in 0 .. 4 {
			mut sum := f32(0)
			for k in 0 .. 4 {
				sum += a[k * 4 + row] * b[col * 4 + k]
			}
			out[col * 4 + row] = sum
		}
	}
	return out
}

fn transform_vec4(m [16]f32, x f32, y f32, z f32, w f32) (f32, f32, f32, f32) {
	return m[0] * x + m[4] * y + m[8] * z + m[12] * w, m[1] * x + m[5] * y + m[9] * z + m[13] * w, m[2] * x + m[6] * y + m[10] * z + m[14] * w, m[3] * x + m[7] * y + m[11] * z + m[15] * w
}

fn set_current_matrix(mut ctx Context, m [16]f32) {
	if ctx.matrix_mode == gl_projection {
		ctx.projection = m
	} else {
		ctx.modelview = m
	}
}

fn get_current_matrix(ctx &Context) [16]f32 {
	if ctx.matrix_mode == gl_projection {
		return ctx.projection
	}
	return ctx.modelview
}

@[export: 'glMatrixMode']
pub fn mv_gl_matrix_mode(mode u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if mode != gl_modelview && mode != gl_projection {
		set_gl_error(gl_invalid_enum)
		return
	}
	ctx.matrix_mode = mode
}

@[export: 'glLoadIdentity']
pub fn mv_gl_load_identity() {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	set_current_matrix(mut ctx, identity_mat4())
}

@[export: 'glLoadMatrixf']
pub fn mv_gl_load_matrixf(m &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if m == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut mat := [16]f32{}
	for i in 0 .. 16 {
		mat[i] = unsafe { m[i] }
	}
	set_current_matrix(mut ctx, mat)
}

@[export: 'glPushMatrix']
pub fn mv_gl_push_matrix() {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.matrix_mode == gl_projection {
		ctx.proj_stack << ctx.projection
	} else {
		ctx.mv_stack << ctx.modelview
	}
}

@[export: 'glPopMatrix']
pub fn mv_gl_pop_matrix() {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.matrix_mode == gl_projection {
		if ctx.proj_stack.len == 0 {
			set_gl_error(gl_invalid_operation)
			return
		}
		ctx.projection = ctx.proj_stack.pop()
	} else {
		if ctx.mv_stack.len == 0 {
			set_gl_error(gl_invalid_operation)
			return
		}
		ctx.modelview = ctx.mv_stack.pop()
	}
}

@[export: 'glOrtho']
pub fn mv_gl_ortho(left f64, right f64, bottom f64, top f64, near f64, far f64) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if left == right || bottom == top || near == far {
		set_gl_error(gl_invalid_value)
		return
	}
	rl := f32(right - left)
	tb := f32(top - bottom)
	fn_ := f32(far - near)
	ortho := [
		f32(2.0) / rl,
		0,
		0,
		0,
		0,
		f32(2.0) / tb,
		0,
		0,
		0,
		0,
		f32(-2.0) / fn_,
		0,
		-f32(right + left) / rl,
		-f32(top + bottom) / tb,
		-f32(far + near) / fn_,
		1,
	]!
	cur := get_current_matrix(ctx)
	set_current_matrix(mut ctx, mul_mat4(cur, ortho))
}

fn ensure_texture(mut ctx Context, id u32) &Texture {
	if id in ctx.textures {
		return ctx.textures[id] or { panic('unreachable') }
	}
	t := &Texture{
		id:        id
		hw_format: gen9.surface_format_rgba8
		hw_scs:    gen9.scs_rgba
		clamp_s:   true
		clamp_t:   true
	}
	ctx.textures[id] = t
	return t
}

fn upload_tex_rows(dst voidptr, dst_pitch u32, xoff int, yoff int, w int, h int, bpp u32, unpack_align int, unpack_row_len int, src voidptr) {
	upload_tex_rows_skip(dst, dst_pitch, xoff, yoff, w, h, bpp, unpack_align, unpack_row_len, 0, 0, src)
}

// unpack_skip_rows/pixels implement GL_UNPACK_SKIP_* (GL_EXT_unpack_subimage).
fn upload_tex_rows_skip(dst voidptr, dst_pitch u32, xoff int, yoff int, w int, h int, bpp u32, unpack_align int, unpack_row_len int, skip_rows int, skip_pixels int, src voidptr) {
	row_bytes := u64(w) * u64(bpp)
	row_pixels := if unpack_row_len > 0 { u64(unpack_row_len) } else { u64(w) }
	align := u64(if unpack_align > 0 { unpack_align } else { 4 })
	src_stride := ((row_pixels * u64(bpp) + align - 1) / align) * align
	unsafe {
		d := &u8(dst)
		s := &u8(src) + u64(skip_rows) * src_stride + u64(skip_pixels) * u64(bpp)
		for row in 0 .. h {
			C.memcpy(d + u64(yoff + row) * u64(dst_pitch) + u64(xoff) * u64(bpp), s + u64(row) * src_stride, row_bytes)
		}
	}
}

fn upload_tex_rows_rgb_to_rgba(dst voidptr, dst_pitch u32, xoff int, yoff int, w int, h int, unpack_align int, unpack_row_len int, src voidptr) {
	upload_tex_rows_rgb_to_rgba_skip(dst, dst_pitch, xoff, yoff, w, h, unpack_align, unpack_row_len, 0, 0, src)
}

fn upload_tex_rows_rgb_to_rgba_skip(dst voidptr, dst_pitch u32, xoff int, yoff int, w int, h int, unpack_align int, unpack_row_len int, skip_rows int, skip_pixels int, src voidptr) {
	row_pixels := if unpack_row_len > 0 { u64(unpack_row_len) } else { u64(w) }
	align := u64(if unpack_align > 0 { unpack_align } else { 4 })
	src_stride := ((row_pixels * 3 + align - 1) / align) * align
	unsafe {
		d := &u8(dst)
		s := &u8(src) + u64(skip_rows) * src_stride + u64(skip_pixels) * 3
		for row in 0 .. h {
			drow := d + u64(yoff + row) * u64(dst_pitch) + u64(xoff) * 4
			srow := s + u64(row) * src_stride
			for col in 0 .. w {
				drow[col * 4 + 0] = srow[col * 3 + 0]
				drow[col * 4 + 1] = srow[col * 3 + 1]
				drow[col * 4 + 2] = srow[col * 3 + 2]
				drow[col * 4 + 3] = 255
			}
		}
	}
}

fn resolve_unpack_ptr(ctx &Context, data voidptr) voidptr {
	if ctx.bound_pixel_unpack != 0 {
		if pbo := ctx.buffers[ctx.bound_pixel_unpack] {
			off := uint(data)
			if off < uint(pbo.data.len) {
				return unsafe { voidptr(&pbo.data[0] + off) }
			}
		}
		return unsafe { nil }
	}
	return data
}

@[export: 'glGenTextures']
pub fn mv_gl_gen_textures(n i32, textures &u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if n < 0 || textures == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	for i in 0 .. int(n) {
		id := ctx.next_texture_id
		ctx.next_texture_id++
		ensure_texture(mut ctx, id)
		unsafe {
			textures[i] = id
		}
	}
}

@[export: 'glDeleteTextures']
pub fn mv_gl_delete_textures(n i32, textures &u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if n < 0 || textures == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	for i in 0 .. int(n) {
		id := unsafe { textures[i] }
		if id == 0 {
			continue
		}
		for unit in 0 .. 16 {
			if ctx.bound_textures_2d[unit] == id {
				ctx.bound_textures_2d[unit] = 0
			}
			if ctx.bound_textures_array[unit] == id {
				ctx.bound_textures_array[unit] = 0
			}
		}
		ctx.bound_texture_2d = ctx.bound_textures_2d[ctx.active_tex_unit]
		if t := ctx.textures[id] {
			if t.has_bo {
				t.bo.wait(gl_wait_timeout_ns) or {}
				t.bo.unref()
			}
			ctx.textures.delete(id)
		}
	}
}

@[export: 'glActiveTexture']
pub fn mv_gl_active_texture(texture u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if texture < 0x84c0 || texture >= 0x84c0 + 16 {
		set_gl_error(gl_invalid_enum)
		return
	}
	ctx.active_tex_unit = int(texture - 0x84c0)
	ctx.bound_texture_2d = ctx.bound_textures_2d[ctx.active_tex_unit]
}

@[export: 'glBindTexture']
pub fn mv_gl_bind_texture(target u32, texture u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	is_supported_target := target == gl_texture_2d || target == gl_texture_2d_array || target == 0x8513 || target == 0x806f
	if !is_supported_target {
		set_gl_error(gl_invalid_enum)
		return
	}
	if texture != 0 {
		ensure_texture(mut ctx, texture)
	}
	if target == gl_texture_2d_array {
		ctx.bound_textures_array[ctx.active_tex_unit] = texture
	} else if target == gl_texture_2d {
		ctx.bound_texture_2d = texture
		ctx.bound_textures_2d[ctx.active_tex_unit] = texture
	}
}

@[export: 'glTexParameteri']
pub fn mv_gl_tex_parameteri(target u32, pname u32, param i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	is_supported_target := target == gl_texture_2d || target == gl_texture_2d_array || target == 0x8513 || target == 0x806f
	if !is_supported_target {
		set_gl_error(gl_invalid_enum)
		return
	}
	id := if target == gl_texture_2d_array {
		ctx.bound_textures_array[ctx.active_tex_unit]
	} else {
		ctx.bound_texture_2d
	}
	if id == 0 {
		return
	}
	mut t := ensure_texture(mut ctx, id)
	match pname {
		gl_texture_min_filter {
			// Accept mipmap minification modes (0x2700..0x2703) by mapping to nearest/linear.
			t.min_linear = (param == gl_linear || param == 0x2701 || param == 0x2703)
		}
		gl_texture_mag_filter {
			if param != gl_nearest && param != gl_linear {
				set_gl_error(gl_invalid_enum)
				return
			}
			t.mag_linear = (param == gl_linear)
		}
		gl_texture_wrap_s {
			t.clamp_s = (param == gl_clamp || param == gl_clamp_to_edge || param == gl_clamp_to_border)
		}
		gl_texture_wrap_t {
			t.clamp_t = (param == gl_clamp || param == gl_clamp_to_edge || param == gl_clamp_to_border)
		}
		gl_texture_swizzle_r {
			if t.hw_format == gen9.surface_format_r8 {
				if param == 0 {
					t.hw_scs = gen9.scs_rrrr
				} else if param == i32(gl_red) {
					t.hw_scs = gen9.scs_red_only
				}
			}
		}
		gl_texture_swizzle_a {
			if param == i32(gl_red) {
				t.swizzle_a_red = true
				if t.hw_format == gen9.surface_format_r8 {
					t.hw_scs = gen9.scs_rrrr
				}
			}
		}
		0x813d, 0x813c, 0x813a, 0x813b, 0x8072, 0x84fe {
			// GL_TEXTURE_MAX_LEVEL, GL_TEXTURE_BASE_LEVEL, MIN_LOD, MAX_LOD, WRAP_R, MAX_ANISOTROPY
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

fn tex_format_info(format u32) ?(u32, u32, u32) {
	return match format {
		gl_rgba { u32(4), gen9.surface_format_rgba8, gen9.scs_rgba }
		gl_rgb { u32(4), gen9.surface_format_rgba8, gen9.scs_rgba }
		gl_bgra { u32(4), gen9.surface_format_bgra8, gen9.scs_rgba }
		gl_alpha { u32(1), gen9.surface_format_r8, gen9.scs_alpha_from_r }
		gl_luminance { u32(1), gen9.surface_format_r8, gen9.scs_luminance_from_r }
		gl_red { u32(1), gen9.surface_format_r8, gen9.scs_red_only }
		else { none }
	}
}

@[export: 'mv_gl_tex_image_2d_impl']
pub fn mv_gl_tex_image_2d(target u32, level i32, internal_format i32, width i32, height i32, border i32, format u32, typ u32, data voidptr) {
	_ = internal_format
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || g_current_display == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != gl_texture_2d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if level > 0 {
		// Mipmap levels > 0 accepted as no-ops for base-level-only Gen9 textures.
		return
	}
	if level < 0 || border != 0 || width <= 0 || height <= 0 || width > 4096 || height > 4096 {
		set_gl_error(gl_invalid_value)
		return
	}
	// Float/half uploads have no Gen9 CPU-format bridge; accept them without
	// allocating so draws fall back to vertex colors instead of erroring.
	if typ == gl_float || typ == 0x140b || typ == 0x8d61 {
		mut tf := ensure_texture(mut ctx, ctx.bound_texture_2d)
		if tf.has_bo {
			tf.bo.wait(gl_wait_timeout_ns) or {}
			tf.bo.unref()
			tf.has_bo = false
		}
		tf.width = int(width)
		tf.height = int(height)
		return
	}
	if typ != gl_unsigned_byte && typ != gl_unsigned_int_8_8_8_8_rev {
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
	src_ptr := resolve_unpack_ptr(ctx, data)
	if src_ptr == unsafe { nil } {
		unsafe {
			C.memset(mapped, 0, size)
		}
	} else if format == gl_rgb {
		upload_tex_rows_rgb_to_rgba_skip(mapped, pitch, 0, 0, int(width), int(height), ctx.unpack_alignment, ctx.unpack_row_length, ctx.unpack_skip_rows, ctx.unpack_skip_pixels, src_ptr)
	} else {
		upload_tex_rows_skip(mapped, pitch, 0, 0, int(width), int(height), bpp, ctx.unpack_alignment, ctx.unpack_row_length, ctx.unpack_skip_rows, ctx.unpack_skip_pixels, src_ptr)
	}
	bo.unmap() or {
		bo.unref()
		set_gl_error(gl_out_of_memory)
		return
	}
	t.width = int(width)
	t.height = int(height)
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
}

@[export: 'glTexSubImage2D']
pub fn mv_gl_tex_sub_image_2d(target u32, level i32, xoffset i32, yoffset i32, width i32, height i32, format u32, typ u32, data voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || g_current_display == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != gl_texture_2d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if level > 0 {
		return
	}
	if level < 0 || xoffset < 0 || yoffset < 0 || width < 0 || height < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if typ != gl_unsigned_byte && typ != gl_unsigned_int_8_8_8_8_rev {
		set_gl_error(gl_invalid_enum)
		return
	}
	bpp, _, _ := tex_format_info(format) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	src_ptr := resolve_unpack_ptr(ctx, data)
	if ctx.bound_texture_2d == 0 || src_ptr == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	t := ctx.textures[ctx.bound_texture_2d] or {
		set_gl_error(gl_invalid_operation)
		return
	}
	if !t.has_bo || bpp != t.bpp || xoffset + width > t.width || yoffset + height > t.height {
		set_gl_error(gl_invalid_value)
		return
	}
	if width == 0 || height == 0 {
		return
	}
	gen9.flush_render_batch() or {}
	t.bo.wait(gl_wait_timeout_ns) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	mapped := t.bo.map(true) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	if format == gl_rgb {
		upload_tex_rows_rgb_to_rgba_skip(mapped, t.pitch, int(xoffset), int(yoffset), int(width), int(height), ctx.unpack_alignment, ctx.unpack_row_length, ctx.unpack_skip_rows, ctx.unpack_skip_pixels, src_ptr)
	} else {
		upload_tex_rows_skip(mapped, t.pitch, int(xoffset), int(yoffset), int(width), int(height), bpp, ctx.unpack_alignment, ctx.unpack_row_length, ctx.unpack_skip_rows, ctx.unpack_skip_pixels, src_ptr)
	}
	t.bo.unmap() or {
		set_gl_error(gl_out_of_memory)
	}
}

@[export: 'glClearTexImage']
pub fn mv_gl_clear_tex_image(texture u32, level i32, format u32, typ u32, data voidptr) {
	_ = format
	_ = typ
	ctx := current_gl_context()
	if ctx == unsafe { nil } || level != 0 {
		return
	}
	t := ctx.textures[texture] or { return }
	if !t.has_bo || t.width <= 0 || t.height <= 0 {
		return
	}
	if data == unsafe { nil } && t.bpp == 4 && g_current_display != unsafe { nil } {
		mut batch := gen9.new_batch(&g_current_display.mgr) or { return }
		batch.ring = drm.exec_blt
		batch.emit_xy_color_blt(&t.bo, 0, 0, 0, u32(t.width), u32(t.height), t.pitch, 0)
		batch.finish()
		batch.submit() or {}
		batch.release()
		return
	}
	t.bo.wait(gl_wait_timeout_ns) or {}
	mapped := t.bo.map(true) or { return }
	unsafe {
		C.memset(mapped, 0, u64(t.pitch) * u64(t.height))
	}
	t.bo.unmap() or {}
}

@[export: 'glEnableClientState']
pub fn mv_gl_enable_client_state(arr u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	match arr {
		gl_vertex_array { ctx.va_vertex_enabled = true }
		gl_color_array { ctx.va_color_enabled = true }
		gl_texture_coord_array { ctx.va_texcoord_enabled = true }
		else { set_gl_error(gl_invalid_enum) }
	}
}

@[export: 'glDisableClientState']
pub fn mv_gl_disable_client_state(arr u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	match arr {
		gl_vertex_array { ctx.va_vertex_enabled = false }
		gl_color_array { ctx.va_color_enabled = false }
		gl_texture_coord_array { ctx.va_texcoord_enabled = false }
		else { set_gl_error(gl_invalid_enum) }
	}
}

@[export: 'glVertexPointer']
pub fn mv_gl_vertex_pointer(size i32, typ u32, stride i32, ptr voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if size < 2 || size > 4 || stride < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if typ != gl_float {
		set_gl_error(gl_invalid_enum)
		return
	}
	ctx.va_vertex_size = size
	ctx.va_vertex_type = typ
	ctx.va_vertex_stride = stride
	ctx.va_vertex_ptr = ptr
	ctx.va_vertex_buffer = ctx.bound_array_buf
}

@[export: 'glColorPointer']
pub fn mv_gl_color_pointer(size i32, typ u32, stride i32, ptr voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if size < 3 || size > 4 || stride < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if typ != gl_float && typ != gl_unsigned_byte {
		set_gl_error(gl_invalid_enum)
		return
	}
	ctx.va_color_size = size
	ctx.va_color_type = typ
	ctx.va_color_stride = stride
	ctx.va_color_ptr = ptr
}

@[export: 'glTexCoordPointer']
pub fn mv_gl_tex_coord_pointer(size i32, typ u32, stride i32, ptr voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if size < 2 || size > 4 || stride < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if typ != gl_float {
		set_gl_error(gl_invalid_enum)
		return
	}
	ctx.va_texcoord_size = size
	ctx.va_texcoord_type = typ
	ctx.va_texcoord_stride = stride
	ctx.va_texcoord_ptr = ptr
}

fn read_va_vertex(ctx &Context, idx int) GlVertex {
	mut v := GlVertex{
		z: 0.0
		w: 1.0
		r: ctx.color[0]
		g: ctx.color[1]
		b: ctx.color[2]
		a: ctx.color[3]
		u: ctx.texcoord[0]
		v: ctx.texcoord[1]
	}
	// glVertexPointer captures the binding, not the current storage. Offset
	// zero is valid, including when BufferData replaces storage after setup.
	mut base := ctx.va_vertex_ptr
	if ctx.va_vertex_buffer != 0 {
		buf := ctx.buffers[ctx.va_vertex_buffer] or { return v }
		stride := if ctx.va_vertex_stride > 0 {
			ctx.va_vertex_stride
		} else {
			ctx.va_vertex_size * 4
		}
		off := uint(base)
		if idx < 0 || off > uint(buf.data.len)
			|| uint(idx) * uint(stride) + uint(ctx.va_vertex_size * 4) > uint(buf.data.len) - off {
			return v
		}
		base = unsafe { voidptr(&u8(buf.data.data) + off) }
	}
	if base != unsafe { nil } {
		stride := if ctx.va_vertex_stride > 0 {
			int(ctx.va_vertex_stride)
		} else {
			int(ctx.va_vertex_size) * 4
		}
		p := unsafe { &f32(voidptr(&u8(base) + idx * stride)) }
		unsafe {
			v.x = p[0]
			v.y = p[1]
			if ctx.va_vertex_size >= 3 {
				v.z = p[2]
			}
			if ctx.va_vertex_size >= 4 {
				v.w = p[3]
			}
		}
	}
	if ctx.va_color_enabled && ctx.va_color_ptr != unsafe { nil } {
		if ctx.va_color_type == gl_unsigned_byte {
			stride := if ctx.va_color_stride > 0 {
				int(ctx.va_color_stride)
			} else {
				int(ctx.va_color_size)
			}
			p := unsafe { &u8(ctx.va_color_ptr) + idx * stride }
			unsafe {
				v.r = f32(p[0]) / 255.0
				v.g = f32(p[1]) / 255.0
				v.b = f32(p[2]) / 255.0
				v.a = if ctx.va_color_size >= 4 { f32(p[3]) / 255.0 } else { f32(1.0) }
			}
		} else {
			stride := if ctx.va_color_stride > 0 {
				int(ctx.va_color_stride)
			} else {
				int(ctx.va_color_size) * 4
			}
			p := unsafe { &f32(voidptr(&u8(ctx.va_color_ptr) + idx * stride)) }
			unsafe {
				v.r = p[0]
				v.g = p[1]
				v.b = p[2]
				v.a = if ctx.va_color_size >= 4 { p[3] } else { f32(1.0) }
			}
		}
	}
	if ctx.va_texcoord_enabled && ctx.va_texcoord_ptr != unsafe { nil } {
		stride := if ctx.va_texcoord_stride > 0 {
			int(ctx.va_texcoord_stride)
		} else {
			int(ctx.va_texcoord_size) * 4
		}
		p := unsafe { &f32(voidptr(&u8(ctx.va_texcoord_ptr) + idx * stride)) }
		unsafe {
			v.u = p[0]
			v.v = p[1]
		}
	}
	return v
}

fn state_textured(ctx &Context) int {
	if ctx.texture_2d_enabled || (ctx.current_program != 0 && program_uses_texture(ctx)) {
		return 1
	}
	return 0
}

fn submit_primitives(mut ctx Context, mode u32, raw &[]GlVertex) {
	submit_draw(mut ctx, mode, raw, TriangleStream{})
}

fn submit_draw(mut ctx Context, mode u32, raw &[]GlVertex, stream TriangleStream) {
	if ctx.viewport[2] <= 0 || ctx.viewport[3] <= 0 || g_current_display == unsafe { nil } {
		C.mv_trace(c'submit: no viewport/display (vp=%d,%d dpy=%p)', ctx.viewport[2], ctx.viewport[3],
			g_current_display)
		return
	}
	rt := current_draw_target(ctx) or {
		C.mv_trace(c'submit: no draw target (draw_fbo=%d surf=%p)', int(ctx.bound_draw_fbo), g_draw_surface)
		return
	}
	if C.mv_trace_enabled() != 0 {
		C.mv_trace(c'submit mode=%d verts=%d rt=%dx%d pitch=%d fbo=%d tex=%d blend=%d scissor=%d prog=%d sc=%d,%d,%d,%d vp=%d,%d,%d,%d v0=%.1f,%.1f',
			int(mode), raw.len, rt.width, rt.height, int(rt.pitch), int(ctx.bound_draw_fbo),
			int(state_textured(ctx)), int(ctx.blend_enabled), int(ctx.scissor_test_enabled),
			int(ctx.current_program), ctx.scissor[0], ctx.scissor[1], ctx.scissor[2], ctx.scissor[3],
			ctx.viewport[0], ctx.viewport[1], ctx.viewport[2], ctx.viewport[3], raw[0].x, raw[0].y)
		for vi in 0 .. raw.len {
			rv := raw[vi]
			C.mv_trace(c'  v%d pos=(%.3f,%.3f) col=(%.2f,%.2f,%.2f,%.2f) uv=(%.4f,%.4f) uv2=(%.4f,%.4f)',
				vi, rv.x, rv.y, rv.r, rv.g, rv.b, rv.a, rv.u, rv.v, rv.u2, rv.v2)
		}
		if pr := ctx.programs[ctx.current_program] {
			mut fo := [f32(0), 0]!
			mut fsi := [f32(0), 0]!
			if pr.fill_offset_loc > 0 {
				if u := pr.uniforms[pr.fill_offset_loc] {
					fo = [u.fvals[0], u.fvals[1]]!
				}
			}
			if pr.fill_size_inv_loc > 0 {
				if u := pr.uniforms[pr.fill_size_inv_loc] {
					fsi = [u.fvals[0], u.fvals[1]]!
				}
			}
			cur := current_vao(ctx)
			C.mv_trace(c'  prog%d atlas_inv=%.8f fill_off=(%.1f,%.1f) fill_sz_inv=(%.8f,%.8f) vmat=%d fg=%d sampler=%d mask=%d attr0=%d attr1=%d attr2=%d',
				int(pr.id), pr.atlas_dim_inv, fo[0], fo[1], fsi[0], fsi[1], int(pr.v_matrix_loc),
				int(pr.solid_fg_loc), int(pr.sampler_loc), int(pr.mask_sampler_loc),
				int(cur.attribs[0].enabled), int(cur.attribs[1].enabled), int(cur.attribs[2].enabled))
			for ai in 0 .. 3 {
				at := cur.attribs[ai]
				if at.enabled {
					C.mv_trace(c'    attr%d size=%d type=0x%x stride=%d ptr=%p vbo=%d', ai, int(at.size), at.typ, int(at.stride), at.ptr, int(at.vbo_id))
					if at.vbo_id != 0 {
						if bo := ctx.buffers[at.vbo_id] {
							off := uint(at.ptr)
							if off + 32 <= uint(bo.data.len) {
								unsafe {
									vals := &i16(&bo.data[off])
									C.mv_trace(c'      data: %d %d %d %d %d %d %d %d %d %d %d %d', vals[0], vals[1], vals[2], vals[3],
										vals[4], vals[5], vals[6], vals[7], vals[8], vals[9], vals[10], vals[11])
								}
							}
						}
					}
				}
			}
		}
	}
	// Fixed-function matrix only applies when no program is bound: with a
	// program, the vertex shader computes gl_Position itself (glamor's
	// v_matrix), and re-applying the legacy modelview/projection would
	// transform the vertices twice (varying w -> perspective shear).
	fixed_transform := ctx.current_program == 0
	mvp := if fixed_transform { mul_mat4(ctx.projection, ctx.modelview) } else { [16]f32{} }
	// Number of output triangle-list vertices for this draw.
	tri_count := if stream.count > 0 {
		(stream.count / 3) * 3
	} else if mode == gl_triangles {
		(raw.len / 3) * 3
	} else if mode == gl_quads {
		(raw.len / 4) * 6
	} else {
		0
	}
	if tri_count < 3 {
		return
	}
	ff_ready()
	mut state := gen9.DrawState{
		rt_format:       rt.hw_format
		y_flip:          !rt.is_fbo
		viewport:        ctx.viewport
		scissor_enabled: ctx.scissor_test_enabled
		scissor:         ctx.scissor
		blend_enabled:   ctx.blend_enabled
		blend_src:       ctx.blend_src
		blend_dst:       ctx.blend_dst
		blend_src_alpha: ctx.blend_src_alpha
		blend_dst_alpha: ctx.blend_dst_alpha
		depth_test:      ctx.depth_test_enabled
		depth_write:     g_ff_state.depth_mask
		depth_func:      gl_cmp_to_gen9(g_ff_state.depth_func)
		cull_mode:       if ctx.cull_face_enabled {
			gl_cull_to_gen9(g_ff_state.cull_mode)
		} else {
			gen9.cull_none
		}
		front_cw:        g_ff_state.front_face == 0x0900 // GL_CW
	}
	if ctx.depth_test_enabled || g_ff_state.depth_mask {
		dbo, dpitch := unsafe { ensure_draw_depth_buffer(ctx, rt.width, rt.height) }
		if dbo != unsafe { nil } {
			state.depth_bo = dbo
			state.depth_pitch = dpitch
		}
	}
	mut use_tex := ctx.texture_2d_enabled
	mut tex_unit := ctx.active_tex_unit
	mut mask_unit := -1
	mut array_texture := false
	if ctx.current_program != 0 {
		if prog := ctx.programs[ctx.current_program] {
			use_tex = prog.uses_texture
			tex_unit = 0
			array_texture = prog.array_sampler.len != 0
			state.alpha_cutout = prog.cutout_ref()
			if prog.sampler_loc > 0 {
				if su := prog.uniforms[prog.sampler_loc] {
					if su.ivals[0] >= 0 && su.ivals[0] < 16 {
						tex_unit = int(su.ivals[0])
					}
				}
			}
			if prog.uses_mask && prog.mask_sampler_loc > 0 {
				if mu := prog.uniforms[prog.mask_sampler_loc] {
					if mu.ivals[0] >= 0 && mu.ivals[0] < 16 {
						mask_unit = int(mu.ivals[0])
					}
				}
			}
		}
	}
	tex_id := if array_texture {
		ctx.bound_textures_array[tex_unit]
	} else {
		ctx.bound_textures_2d[tex_unit]
	}
	if use_tex && tex_id != 0 {
		if t := ctx.textures[tex_id] {
			if t.has_bo && t.width > 0 && t.height > 0 {
				state.textured = true
				state.tex_bo = &t.bo
				state.tex_width = u32(t.width)
				state.tex_height = u32(t.height)
				state.tex_layers = if array_texture { u32(t.layers) } else { u32(0) }
				state.tex_pitch = t.pitch
				state.tex_format = t.hw_format
				state.tex_scs = t.hw_scs
				state.tex_linear = t.mag_linear || t.min_linear
				state.tex_clamp_s = t.clamp_s
				state.tex_clamp_t = t.clamp_t
				if sampler := ctx.samplers[ctx.bound_samplers[tex_unit]] {
					state.tex_linear = sampler.mag_linear || sampler.min_linear
					state.tex_clamp_s = sampler.clamp_s
					state.tex_clamp_t = sampler.clamp_t
				}
			}
		}
	}
	if state.textured && mask_unit >= 0 {
		mask_id := ctx.bound_textures_2d[mask_unit]
		if mask_id != 0 {
			if mt := ctx.textures[mask_id] {
				if mt.has_bo && mt.width > 0 && mt.height > 0 {
					state.masked = true
					state.mask_bo = &mt.bo
					state.mask_width = u32(mt.width)
					state.mask_height = u32(mt.height)
					state.mask_pitch = mt.pitch
					state.mask_format = mt.hw_format
					state.mask_scs = mt.hw_scs
					state.mask_linear = mt.mag_linear || mt.min_linear
					state.mask_clamp = mt.clamp_s
				}
			}
		}
	}
	if !state.textured || state.masked {
		state.alpha_cutout = 0
	}
	mgr := &g_current_display.mgr
	vbo := gen9.reserve_batch_space(mgr, rt.bo, tri_count, state.textured,
		if state.tex_bo != unsafe { nil } { state.tex_bo.ptr } else { unsafe { nil } }, state.masked,
		if state.mask_bo != unsafe { nil } { state.mask_bo.ptr } else { unsafe { nil } }) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	unsafe {
		mut dst := &f32(vbo)
		mut o := 0
		if stream.count > 0 {
			stream_triangles(ctx, stream, vbo, tri_count, array_texture)
		} else if mode == gl_triangles {
			for i in 0 .. tri_count {
				rv := raw[i]
				if fixed_transform {
					x, y, z, w := transform_vec4(mvp, rv.x, rv.y, rv.z, rv.w)
					dst[o + 0] = x
					dst[o + 1] = y
					dst[o + 2] = z
					dst[o + 3] = w
				} else {
					dst[o + 0] = rv.x
					dst[o + 1] = rv.y
					dst[o + 2] = rv.z
					dst[o + 3] = rv.w
				}
				dst[o + 4] = rv.r
				dst[o + 5] = rv.g
				dst[o + 6] = rv.b
				dst[o + 7] = rv.a
				dst[o + 8] = rv.u
				dst[o + 9] = rv.v
				dst[o + 10] = if array_texture { rv.layer } else { rv.u2 }
				dst[o + 11] = rv.v2
				o += 12
			}
		} else {
			// GL_QUADS -> two triangles per quad.
			quads := raw.len / 4
			for q in 0 .. quads {
				base := q * 4
				mut tv := [4][4]f32{}
				for k in 0 .. 4 {
					rv := raw[base + k]
					if fixed_transform {
						tx, ty, tz, tw := transform_vec4(mvp, rv.x, rv.y, rv.z, rv.w)
						tv[k] = [tx, ty, tz, tw]!
					} else {
						tv[k] = [rv.x, rv.y, rv.z, rv.w]!
					}
				}
				for e in [0, 1, 2, 0, 2, 3]! {
					v := tv[e]
					dst[o + 0] = v[0]
					dst[o + 1] = v[1]
					dst[o + 2] = v[2]
					dst[o + 3] = v[3]
					dst[o + 4] = raw[base + e].r
					dst[o + 5] = raw[base + e].g
					dst[o + 6] = raw[base + e].b
					dst[o + 7] = raw[base + e].a
					dst[o + 8] = raw[base + e].u
					dst[o + 9] = raw[base + e].v
					dst[o + 10] = if array_texture { raw[base + e].layer } else { raw[base + e].u2 }
					dst[o + 11] = raw[base + e].v2
					o += 12
				}
			}
		}
	}
	gen9.enqueue_triangles_prepared(mgr, rt.bo, u32(rt.width), u32(rt.height), rt.pitch, state, tri_count) or {
		C.mv_trace(c'submit FAILED: %s', trace_str(err.msg()))
		set_gl_error(gl_out_of_memory)
		return
	}
	C.mv_trace(c'submit ok: enqueued')
}

@[export: 'glDrawArrays']
pub fn mv_gl_draw_arrays(mode u32, first i32, count i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	is_line_or_point := mode == gl_lines || mode == gl_line_strip || mode == gl_line_loop || mode == gl_points
	if mode != gl_triangles && mode != gl_quads && mode != gl_triangle_strip && mode != gl_triangle_fan && !is_line_or_point {
		set_gl_error(gl_invalid_enum)
		return
	}
	if first < 0 || count < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if count == 0 {
		return
	}
	vao := current_vao(ctx)
	use_prog := ctx.current_program != 0 && vao.attribs[0].enabled
	if !use_prog && !ctx.va_vertex_enabled {
		C.mv_trace(c'drawArrays: no vertex source (prog=%d attr0=%d va=%d)',
			int(ctx.current_program), int(vao.attribs[0].enabled), int(ctx.va_vertex_enabled))
		return
	}
	if use_prog && mode == gl_triangles && C.mv_trace_enabled() == 0 {
		submit_draw(mut ctx, mode, []GlVertex{}, TriangleStream{ count: int(count), first: int(first) })
		return
	}
	ds := resolve_draw_program(ctx, vao)
	mut raw := []GlVertex{cap: int(count)}
	for i in 0 .. int(count) {
		if use_prog {
			raw << read_program_vertex(ctx, vao, int(first) + i, ds)
		} else {
			raw << read_va_vertex(ctx, int(first) + i)
		}
	}
	submit_vertex_array(mut ctx, mode, raw)
}

@[export: 'glBegin']
pub fn mv_gl_begin(mode u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if mode != gl_triangles && mode != gl_quads {
		set_gl_error(gl_invalid_enum)
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	ctx.in_begin = true
	ctx.begin_mode = mode
	ctx.vertices.clear()
}

@[export: 'glVertex4f']
pub fn mv_gl_vertex4f(x f32, y f32, z f32, w f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || !ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	ctx.vertices << GlVertex{
		x: x
		y: y
		z: z
		w: w
		r: ctx.color[0]
		g: ctx.color[1]
		b: ctx.color[2]
		a: ctx.color[3]
		u: ctx.texcoord[0]
		v: ctx.texcoord[1]
	}
}

@[export: 'glVertex3f']
pub fn mv_gl_vertex3f(x f32, y f32, z f32) {
	mv_gl_vertex4f(x, y, z, 1.0)
}

@[export: 'glVertex2f']
pub fn mv_gl_vertex2f(x f32, y f32) {
	mv_gl_vertex4f(x, y, 0.0, 1.0)
}

@[export: 'glEnd']
pub fn mv_gl_end() {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if !ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	mode := ctx.begin_mode
	ctx.in_begin = false
	submit_primitives(mut ctx, mode, ctx.vertices)
	ctx.vertices.clear()
}

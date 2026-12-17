module gl

import drm
import intel.gen9

fn C.memcpy(dst voidptr, src voidptr, n u64) voidptr

const gl_no_error = u32(0)
const gl_invalid_enum = u32(0x0500)
const gl_invalid_value = u32(0x0501)
const gl_invalid_operation = u32(0x0502)
const gl_out_of_memory = u32(0x0505)

const gl_triangles = u32(0x0004)
const gl_color_buffer_bit = u32(0x00004000)
const gl_depth_buffer_bit = u32(0x00000100)
const gl_stencil_buffer_bit = u32(0x00000400)

const gl_viewport = u32(0x0ba2)
const gl_scissor_box = u32(0x0c10)
const gl_scissor_test = u32(0x0c11)
const gl_max_texture_size = u32(0x0d33)
const gl_pack_alignment = u32(0x0d05)
const gl_major_version = u32(0x821b)
const gl_minor_version = u32(0x821c)

const gl_vendor = u32(0x1f00)
const gl_renderer = u32(0x1f01)
const gl_version = u32(0x1f02)
const gl_extensions = u32(0x1f03)

const gl_rgb = u32(0x1907)
const gl_rgba = u32(0x1908)
const gl_unsigned_byte = u32(0x1401)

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

fn pack_clear_color(c [4]f32) u32 {
	// Linear RGBA surface: lowest byte is R, highest byte is A.
	return u32(color_to_u8(c[0])) | (u32(color_to_u8(c[1])) << 8) | (u32(color_to_u8(c[2])) << 16) | (u32(color_to_u8(c[3])) << 24)
}

@[export: 'glGetString']
pub fn mv_gl_get_string(name u32) &char {
	if g_current_context == unsafe { nil } {
		return unsafe { &char(nil) }
	}
	return match name {
		gl_vendor { c'mesa-v' }
		gl_renderer { c'mesa-v Intel Iris (Gen9)' }
		gl_version { c'1.0 mesa-v' }
		gl_extensions { c'' }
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
	if cap == gl_scissor_test {
		ctx.scissor_test_enabled = true
		return
	}
	set_gl_error(gl_invalid_enum)
}

@[export: 'glDisable']
pub fn mv_gl_disable(cap u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if cap == gl_scissor_test {
		ctx.scissor_test_enabled = false
		return
	}
	set_gl_error(gl_invalid_enum)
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
	if ctx == unsafe { nil } || g_draw_surface == unsafe { nil } || g_current_display == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	// This increment has a color attachment only; depth/stencil bits are no-ops.
	if (mask & gl_color_buffer_bit) == 0 {
		return
	}
	s := g_draw_surface
	mut x := 0
	mut y := 0
	mut width := s.width
	mut height := s.height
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
		if x + width > s.width {
			width = s.width - x
		}
		if y + height > s.height {
			height = s.height - y
		}
	}
	if width <= 0 || height <= 0 {
		return
	}
	// GL's scissor origin is bottom-left; the linear GEM surface is top-left.
	blt_y := s.height - (y + height)
	color := pack_clear_color(ctx.clear_color)
	mut batch := gen9.new_batch(&g_current_display.mgr) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	batch.ring = drm.exec_blt
	batch.emit_xy_color_blt(s.buffer, 0, u32(x), u32(blt_y), u32(width), u32(height), s.pitch, color)
	batch.finish()
	batch.submit() or {
		batch.release()
		set_gl_error(gl_out_of_memory)
		return
	}
	batch.release()
	s.buffer.wait(gl_wait_timeout_ns) or {
		set_gl_error(gl_out_of_memory)
	}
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
				data[0] = 1
			}
		}
		gl_minor_version {
			unsafe {
				data[0] = 0
			}
		}
		gl_max_texture_size {
			unsafe {
				data[0] = 4096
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
	if pname != gl_pack_alignment {
		set_gl_error(gl_invalid_enum)
		return
	}
	if param != 1 && param != 2 && param != 4 && param != 8 {
		set_gl_error(gl_invalid_value)
		return
	}
	ctx.pack_alignment = int(param)
}

@[export: 'glReadPixels']
pub fn mv_gl_read_pixels(x i32, y i32, width i32, height i32, format u32, typ u32, pixels voidptr) {
	if g_current_context == unsafe { nil } || g_read_surface == unsafe { nil } {
		set_gl_error(gl_invalid_operation)
		return
	}
	if pixels == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	if width < 0 || height < 0 {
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
	s := g_read_surface
	if x < 0 || y < 0 || x + width > s.width || y + height > s.height {
		set_gl_error(gl_invalid_value)
		return
	}
	wait_surface(s) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	mapped := s.buffer.map(false) or {
		set_gl_error(gl_out_of_memory)
		return
	}
	mut alignment := u64(g_current_context.pack_alignment)
	if alignment == 0 {
		alignment = 4
	}
	row_bytes := u64(width) * 4
	row_stride := ((row_bytes + alignment - 1) / alignment) * alignment
	unsafe {
		dst := &u8(pixels)
		src := &u8(mapped)
		for row in 0 .. height {
			// GL rows are bottom-up; the GEM surface is stored top-down.
			src_y := s.height - 1 - (int(y) + row)
			C.memcpy(dst + u64(row) * row_stride, src + u64(src_y) * u64(s.pitch) + u64(x) * 4, row_bytes)
		}
	}
	s.buffer.unmap() or {
		set_gl_error(gl_out_of_memory)
	}
}

@[export: 'glFinish']
pub fn mv_gl_finish() {
	wait_surface(g_draw_surface) or {
		set_gl_error(gl_out_of_memory)
	}
	wait_surface(g_read_surface) or {
		set_gl_error(gl_out_of_memory)
	}
}

@[export: 'glFlush']
pub fn mv_gl_flush() {
	// Commands are submitted by the entry points that produce them; this is a
	// no-op until deferred batch submission is added.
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

@[export: 'glBegin']
pub fn mv_gl_begin(mode u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if mode != gl_triangles {
		set_gl_error(gl_invalid_enum)
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	ctx.in_begin = true
	ctx.begin_mode = mode
	ctx.vertices = []GlVertex{}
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
	count := (ctx.vertices.len / 3) * 3
	if count == 0 || ctx.viewport[2] <= 0 || ctx.viewport[3] <= 0 || g_draw_surface == unsafe { nil } || g_current_display == unsafe { nil } {
		ctx.in_begin = false
		ctx.vertices = []GlVertex{}
		return
	}
	mut verts := []gen9.Vertex{cap: count}
	for i in 0 .. count {
		v := ctx.vertices[i]
		verts << gen9.Vertex{
			x: v.x
			y: v.y
			z: v.z
			w: v.w
			r: v.r
			g: v.g
			b: v.b
			a: v.a
		}
	}
	s := g_draw_surface
	gen9.draw_triangles(&g_current_display.mgr, s.buffer, u32(s.width), u32(s.height), s.pitch, ctx.viewport, verts) or {
		set_gl_error(gl_out_of_memory)
	}
	ctx.in_begin = false
	ctx.vertices = []GlVertex{}
}

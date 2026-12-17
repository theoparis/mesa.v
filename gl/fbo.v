module gl

import drm
import intel.gen9

// Framebuffer Objects (GL_ARB_framebuffer_object / GL 3.0 core).
// Allows rendering (glClear, glDrawArrays, glDrawElements, glReadPixels)
// directly into any 2D texture BO (including EGLImage-backed GBM pixmaps).

const gl_framebuffer = u32(0x8d40)
const gl_read_framebuffer = u32(0x8ca8)
const gl_draw_framebuffer = u32(0x8ca9)
const gl_color_attachment0 = u32(0x8ce0)
const gl_framebuffer_complete = u32(0x8cd5)
const gl_framebuffer_incomplete_attachment = u32(0x8cd6)
const gl_framebuffer_incomplete_missing_attachment = u32(0x8cd7)

struct RenderTargetInfo {
	bo        &drm.Buffer
	width     int
	height    int
	pitch     u32
	hw_format u32
	is_bgra   bool
	bpp       u32
	is_fbo    bool
}

fn current_draw_target(ctx &Context) ?RenderTargetInfo {
	if ctx.bound_draw_fbo != 0 {
		fb := ctx.fbos[ctx.bound_draw_fbo] or { return none }
		if fb.color_tex_id == 0 {
			return none
		}
		t := ctx.textures[fb.color_tex_id] or { return none }
		if !t.has_bo || t.width <= 0 || t.height <= 0 {
			return none
		}
		return RenderTargetInfo{
			bo:        &t.bo
			width:     t.width
			height:    t.height
			pitch:     t.pitch
			hw_format: t.hw_format
			is_bgra:   t.hw_format == gen9.surface_format_bgra8
			bpp:       t.bpp
			is_fbo:    true
		}
	}
	if g_draw_surface == unsafe { nil } {
		return none
	}
	s := g_draw_surface
	return RenderTargetInfo{
		bo:        s.active_buffer()
		width:     s.width
		height:    s.height
		pitch:     s.pitch
		hw_format: if s.is_bgra { gen9.surface_format_bgra8 } else { gen9.surface_format_rgba8 }
		is_bgra:   s.is_bgra
		bpp:       4
		is_fbo:    false
	}
}

fn current_read_target(ctx &Context) ?RenderTargetInfo {
	if ctx.bound_read_fbo != 0 {
		fb := ctx.fbos[ctx.bound_read_fbo] or { return none }
		if fb.color_tex_id == 0 {
			return none
		}
		t := ctx.textures[fb.color_tex_id] or { return none }
		if !t.has_bo || t.width <= 0 || t.height <= 0 {
			return none
		}
		return RenderTargetInfo{
			bo:        &t.bo
			width:     t.width
			height:    t.height
			pitch:     t.pitch
			hw_format: t.hw_format
			is_bgra:   t.hw_format == gen9.surface_format_bgra8
			bpp:       t.bpp
			is_fbo:    true
		}
	}
	if g_read_surface == unsafe { nil } {
		return none
	}
	s := g_read_surface
	return RenderTargetInfo{
		bo:        s.active_buffer()
		width:     s.width
		height:    s.height
		pitch:     s.pitch
		hw_format: if s.is_bgra { gen9.surface_format_bgra8 } else { gen9.surface_format_rgba8 }
		is_bgra:   s.is_bgra
		bpp:       4
		is_fbo:    false
	}
}

fn ensure_fbo(mut ctx Context, id u32) &Framebuffer {
	if id in ctx.fbos {
		return ctx.fbos[id] or { panic('unreachable') }
	}
	fb := &Framebuffer{
		id: id
	}
	ctx.fbos[id] = fb
	return fb
}

@[export: 'glGenFramebuffers']
pub fn mv_gl_gen_framebuffers(n i32, framebuffers &u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if n < 0 || framebuffers == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	for i in 0 .. int(n) {
		id := ctx.next_fbo_id
		ctx.next_fbo_id++
		ensure_fbo(mut ctx, id)
		unsafe {
			framebuffers[i] = id
		}
	}
}

@[export: 'glDeleteFramebuffers']
pub fn mv_gl_delete_framebuffers(n i32, framebuffers &u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if n < 0 || framebuffers == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	for i in 0 .. int(n) {
		id := unsafe { framebuffers[i] }
		if id == 0 {
			continue
		}
		if ctx.bound_draw_fbo == id {
			ctx.bound_draw_fbo = 0
		}
		if ctx.bound_read_fbo == id {
			ctx.bound_read_fbo = 0
		}
		ctx.fbos.delete(id)
	}
}

@[export: 'glBindFramebuffer']
pub fn mv_gl_bind_framebuffer(target u32, framebuffer u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if framebuffer != 0 {
		ensure_fbo(mut ctx, framebuffer)
	}
	match target {
		gl_framebuffer {
			ctx.bound_draw_fbo = framebuffer
			ctx.bound_read_fbo = framebuffer
		}
		gl_draw_framebuffer {
			ctx.bound_draw_fbo = framebuffer
		}
		gl_read_framebuffer {
			ctx.bound_read_fbo = framebuffer
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

@[export: 'glFramebufferTexture2D']
pub fn mv_gl_framebuffer_texture_2d(target u32, attachment u32, textarget u32, texture u32, level i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	fbo_id := match target {
		gl_framebuffer, gl_draw_framebuffer { ctx.bound_draw_fbo }
		gl_read_framebuffer { ctx.bound_read_fbo }
		else {
			set_gl_error(gl_invalid_enum)
			return
		}
	}
	if fbo_id == 0 {
		set_gl_error(gl_invalid_operation)
		return
	}
	if attachment != gl_color_attachment0 {
		set_gl_error(gl_invalid_enum)
		return
	}
	if texture != 0 && textarget != gl_texture_2d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if level != 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	mut fb := ensure_fbo(mut ctx, fbo_id)
	fb.color_tex_id = texture
}

@[export: 'glCheckFramebufferStatus']
pub fn mv_gl_check_framebuffer_status(target u32) u32 {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return 0
	}
	fbo_id := match target {
		gl_framebuffer, gl_draw_framebuffer { ctx.bound_draw_fbo }
		gl_read_framebuffer { ctx.bound_read_fbo }
		else {
			set_gl_error(gl_invalid_enum)
			return 0
		}
	}
	if fbo_id == 0 {
		return gl_framebuffer_complete
	}
	fb := ctx.fbos[fbo_id] or { return gl_framebuffer_incomplete_missing_attachment }
	if fb.color_tex_id == 0 {
		return gl_framebuffer_incomplete_missing_attachment
	}
	t := ctx.textures[fb.color_tex_id] or { return gl_framebuffer_incomplete_attachment }
	if !t.has_bo || t.width <= 0 || t.height <= 0 {
		return gl_framebuffer_incomplete_attachment
	}
	return gl_framebuffer_complete
}

@[export: 'glIsFramebuffer']
pub fn mv_gl_is_framebuffer(framebuffer u32) u8 {
	ctx := current_gl_context()
	if ctx == unsafe { nil } || framebuffer == 0 {
		return 0
	}
	return if framebuffer in ctx.fbos { u8(1) } else { u8(0) }
}

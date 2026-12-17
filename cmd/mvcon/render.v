module main

import drm
import os

#flag -lEGL
#flag -lGL
#include "@VMODROOT/cmd/mvcon/gl_egl_decls.h"

const egl_surface_type = i32(0x3033)
const egl_pbuffer_bit = i32(0x0001)
const egl_window_bit = i32(0x0004)
const egl_renderable_type = i32(0x3040)
const egl_opengl_bit = i32(0x0008)
const egl_red_size = i32(0x3024)
const egl_green_size = i32(0x3023)
const egl_blue_size = i32(0x3022)
const egl_alpha_size = i32(0x3021)
const egl_none = i32(0x3038)
const egl_width = i32(0x3057)
const egl_height = i32(0x3056)
const egl_opengl_api = u32(0x30a2)
const egl_true = u32(1)

const gl_color_buffer_bit = u32(0x00004000)
const gl_quads = u32(0x0007)
const gl_blend = u32(0x0be2)
const gl_src_alpha = u32(0x0302)
const gl_one_minus_src_alpha = u32(0x0303)
const gl_projection = u32(0x1701)
const gl_modelview = u32(0x1700)
const gl_float = u32(0x1406)
const gl_rgba = u32(0x1908)
const gl_vertex_array = u32(0x8074)
const gl_color_array = u32(0x8076)
const gl_texture_coord_array = u32(0x8078)

fn C.eglGetDisplay(display_id voidptr) voidptr
fn C.eglInitialize(dpy voidptr, major voidptr, minor voidptr) u32
fn C.eglBindAPI(api u32) u32
fn C.eglChooseConfig(dpy voidptr, attrib_list voidptr, configs voidptr, config_size i32, num_config voidptr) u32
fn C.eglCreateContext(dpy voidptr, config voidptr, share_context voidptr, attrib_list voidptr) voidptr
fn C.eglCreatePbufferSurface(dpy voidptr, config voidptr, attrib_list voidptr) voidptr
fn C.eglCreateWindowSurface(dpy voidptr, config voidptr, win voidptr, attrib_list voidptr) voidptr
fn C.eglMakeCurrent(dpy voidptr, draw voidptr, read voidptr, ctx voidptr) u32
fn C.eglSwapBuffers(dpy voidptr, surface voidptr) u32
fn C.eglDestroySurface(dpy voidptr, surface voidptr) u32
fn C.eglDestroyContext(dpy voidptr, ctx voidptr) u32
fn C.eglTerminate(dpy voidptr) u32
fn C.eglGetError() u32

fn C.glViewport(x i32, y i32, width i32, height i32)
fn C.glEnable(cap u32)
fn C.glDisable(cap u32)
fn C.glBlendFunc(sfactor u32, dfactor u32)
fn C.glMatrixMode(mode u32)
fn C.glLoadIdentity()
fn C.glOrtho(left f64, right f64, bottom f64, top f64, near f64, far f64)
fn C.glClearColor(red f32, green f32, blue f32, alpha f32)
fn C.glClear(mask u32)
fn C.glEnableClientState(arr u32)
fn C.glDisableClientState(arr u32)
fn C.glVertexPointer(size i32, typ u32, stride i32, ptr voidptr)
fn C.glColorPointer(size i32, typ u32, stride i32, ptr voidptr)
fn C.glTexCoordPointer(size i32, typ u32, stride i32, ptr voidptr)
fn C.glDrawArrays(mode u32, first i32, count i32)
fn C.glFinish()
fn C.glReadPixels(x i32, y i32, width i32, height i32, format u32, typ u32, pixels voidptr)

@[heap]
pub struct Renderer {
pub mut:
	headless  bool
	kms       &drm.KmsDisplay      = unsafe { nil }
	native    &drm.KmsNativeHandle = unsafe { nil }
	dpy       voidptr
	ctx       voidptr
	surface   voidptr
	width     int
	height    int
	bg_pos    []f32
	bg_col    []u8
	glyph_pos []f32
	glyph_uv  []f32
	glyph_col []u8
}

pub fn new_renderer(headless bool, req_w int, req_h int, kms_dev string) !&Renderer {
	mut r := &Renderer{
		headless: headless
	}
	mut surf_bit := egl_pbuffer_bit
	mut native_dpy := unsafe { nil }
	if !headless {
		kms := drm.open_kms_display(kms_dev)!
		r.kms = kms
		r.native = &drm.KmsNativeHandle{
			magic: drm.kms_native_magic
			kms:   kms
		}
		r.width = kms.width
		r.height = kms.height
		surf_bit = egl_window_bit
		native_dpy = voidptr(r.native)
	} else {
		r.width = if req_w > 0 { req_w } else { 1280 }
		r.height = if req_h > 0 { req_h } else { 800 }
	}

	r.dpy = C.eglGetDisplay(native_dpy)
	if r.dpy == unsafe { nil } {
		r.destroy()
		return error('eglGetDisplay failed (0x${C.eglGetError().hex()})')
	}
	mut major := i32(0)
	mut minor := i32(0)
	if C.eglInitialize(r.dpy, voidptr(&major), voidptr(&minor)) != egl_true {
		err := C.eglGetError()
		r.destroy()
		return error('eglInitialize failed (0x${err.hex()})')
	}
	if C.eglBindAPI(egl_opengl_api) != egl_true {
		r.destroy()
		return error('eglBindAPI failed')
	}
	attrs := [
		egl_surface_type,
		surf_bit,
		egl_renderable_type,
		egl_opengl_bit,
		egl_red_size,
		i32(8),
		egl_green_size,
		i32(8),
		egl_blue_size,
		i32(8),
		egl_alpha_size,
		i32(8),
		egl_none,
	]
	mut config := voidptr(unsafe { nil })
	mut num_cfg := i32(0)
	if C.eglChooseConfig(r.dpy, attrs.data, voidptr(&config), 1, voidptr(&num_cfg)) != egl_true || num_cfg < 1 {
		r.destroy()
		return error('eglChooseConfig failed')
	}
	r.ctx = C.eglCreateContext(r.dpy, config, unsafe { nil }, unsafe { nil })
	if r.ctx == unsafe { nil } {
		err := C.eglGetError()
		r.destroy()
		return error('eglCreateContext failed (0x${err.hex()})')
	}
	if !headless {
		r.surface = C.eglCreateWindowSurface(r.dpy, config, voidptr(r.native), unsafe { nil })
	} else {
		pattrs := [egl_width, i32(r.width), egl_height, i32(r.height), egl_none]
		r.surface = C.eglCreatePbufferSurface(r.dpy, config, pattrs.data)
	}
	if r.surface == unsafe { nil } {
		err := C.eglGetError()
		r.destroy()
		return error('EGL surface creation failed (0x${err.hex()})')
	}
	if C.eglMakeCurrent(r.dpy, r.surface, r.surface, r.ctx) != egl_true {
		err := C.eglGetError()
		r.destroy()
		return error('eglMakeCurrent failed (0x${err.hex()})')
	}
	return r
}

fn push_quad_rect(mut pos []f32, mut col []u8, x0 f32, y0 f32, x1 f32, y1 f32, rgb u32) {
	cr := u8((rgb >> 16) & 0xff)
	cg := u8((rgb >> 8) & 0xff)
	cb := u8(rgb & 0xff)
	pos << x0
	pos << y0
	pos << x1
	pos << y0
	pos << x1
	pos << y1
	pos << x0
	pos << y1
	for _ in 0 .. 4 {
		col << cr
		col << cg
		col << cb
		col << u8(255)
	}
}

fn dim_rgb(rgb u32) u32 {
	r := ((rgb >> 16) & 0xff) * 2 / 3
	g := ((rgb >> 8) & 0xff) * 2 / 3
	b := (rgb & 0xff) * 2 / 3
	return (r << 16) | (g << 8) | b
}

pub fn (mut r Renderer) render_frame(term &Terminal, mut atlas GlyphAtlas, pad_x int, pad_y int) {
	C.glViewport(0, 0, i32(r.width), i32(r.height))
	C.glMatrixMode(gl_projection)
	C.glLoadIdentity()
	C.glOrtho(0, f64(r.width), f64(r.height), 0, -1, 1)
	C.glMatrixMode(gl_modelview)
	C.glLoadIdentity()

	bg_r := f32((default_bg >> 16) & 0xff) / 255.0
	bg_g := f32((default_bg >> 8) & 0xff) / 255.0
	bg_b := f32(default_bg & 0xff) / 255.0
	C.glClearColor(bg_r, bg_g, bg_b, 1.0)
	C.glClear(gl_color_buffer_bit)

	r.bg_pos.clear()
	r.bg_col.clear()
	r.glyph_pos.clear()
	r.glyph_uv.clear()
	r.glyph_col.clear()

	cur_x, cur_y, cur_vis := term.cursor_pos()
	cw := atlas.cell_w
	ch := atlas.cell_h

	for row in 0 .. term.rows {
		y0 := f32(pad_y + row * ch)
		y1 := y0 + f32(ch)
		for col in 0 .. term.cols {
			cell := term.visible_cell(col, row)
			mut fg := cell.fg
			mut bg := cell.bg
			if (cell.attrs & attr_inverse) != 0 {
				tmp := fg
				fg = bg
				bg = tmp
			}
			if (cell.attrs & attr_dim) != 0 {
				fg = dim_rgb(fg)
			}
			is_cursor := cur_vis && col == cur_x && row == cur_y
			if is_cursor {
				bg = default_cursor_bg
				fg = default_cursor_fg
			}

			x0 := f32(pad_x + col * cw)
			x1 := x0 + f32(cw)
			if bg != default_bg {
				push_quad_rect(mut r.bg_pos, mut r.bg_col, x0, y0, x1, y1, bg)
			}
			if (cell.attrs & attr_underline) != 0 {
				uy1 := y1 - 1.0
				uy0 := uy1 - 2.0
				push_quad_rect(mut r.bg_pos, mut r.bg_col, x0, uy0, x1, uy1, fg)
			}

			if cell.ch != ` ` && cell.ch != 0 {
				ge := atlas.get_glyph(cell.ch, (cell.attrs & attr_bold) != 0)
				if ge.valid {
					gx0 := x0 - f32(ge.left)
					gy0 := f32(pad_y + row * ch + atlas.baseline - ge.top)
					gx1 := gx0 + f32(ge.width)
					gy1 := gy0 + f32(ge.height)
					r.glyph_pos << gx0
					r.glyph_pos << gy0
					r.glyph_pos << gx1
					r.glyph_pos << gy0
					r.glyph_pos << gx1
					r.glyph_pos << gy1
					r.glyph_pos << gx0
					r.glyph_pos << gy1

					r.glyph_uv << ge.u0
					r.glyph_uv << ge.v0
					r.glyph_uv << ge.u1
					r.glyph_uv << ge.v0
					r.glyph_uv << ge.u1
					r.glyph_uv << ge.v1
					r.glyph_uv << ge.u0
					r.glyph_uv << ge.v1

					fr := u8((fg >> 16) & 0xff)
					fgg := u8((fg >> 8) & 0xff)
					fb := u8(fg & 0xff)
					for _ in 0 .. 4 {
						r.glyph_col << fr
						r.glyph_col << fgg
						r.glyph_col << fb
						r.glyph_col << u8(255)
					}
				}
			}
		}
	}

	if r.bg_pos.len > 0 {
		C.glDisable(gl_texture_2d)
		C.glDisable(gl_blend)
		C.glEnableClientState(gl_vertex_array)
		C.glEnableClientState(gl_color_array)
		C.glDisableClientState(gl_texture_coord_array)
		C.glVertexPointer(2, gl_float, 0, r.bg_pos.data)
		C.glColorPointer(4, gl_unsigned_byte, 0, r.bg_col.data)
		C.glDrawArrays(gl_quads, 0, i32(r.bg_pos.len / 2))
	}

	if r.glyph_pos.len > 0 {
		C.glEnable(gl_texture_2d)
		C.glBindTexture(gl_texture_2d, atlas.tex_id)
		C.glEnable(gl_blend)
		C.glBlendFunc(gl_src_alpha, gl_one_minus_src_alpha)
		C.glEnableClientState(gl_vertex_array)
		C.glEnableClientState(gl_color_array)
		C.glEnableClientState(gl_texture_coord_array)
		C.glVertexPointer(2, gl_float, 0, r.glyph_pos.data)
		C.glColorPointer(4, gl_unsigned_byte, 0, r.glyph_col.data)
		C.glTexCoordPointer(2, gl_float, 0, r.glyph_uv.data)
		C.glDrawArrays(gl_quads, 0, i32(r.glyph_pos.len / 2))
		C.glDisable(gl_blend)
		C.glDisable(gl_texture_2d)
		C.glDisableClientState(gl_texture_coord_array)
	}

	if r.headless {
		C.glFinish()
	} else {
		C.eglSwapBuffers(r.dpy, r.surface)
	}
}

pub fn (r &Renderer) dump_ppm(path string) ! {
	C.glFinish()
	mut pixels := []u8{len: r.width * r.height * 4}
	C.glReadPixels(0, 0, i32(r.width), i32(r.height), gl_rgba, gl_unsigned_byte, pixels.data)
	mut out := 'P6\n${r.width} ${r.height}\n255\n'.bytes()
	for y in 0 .. r.height {
		src_y := r.height - 1 - y
		for x in 0 .. r.width {
			idx := (src_y * r.width + x) * 4
			out << pixels[idx]
			out << pixels[idx + 1]
			out << pixels[idx + 2]
		}
	}
	os.write_file_array(path, out)!
}

pub fn (mut r Renderer) destroy() {
	if r.dpy != unsafe { nil } {
		C.eglMakeCurrent(r.dpy, unsafe { nil }, unsafe { nil }, unsafe { nil })
		if r.surface != unsafe { nil } {
			C.eglDestroySurface(r.dpy, r.surface)
			r.surface = unsafe { nil }
		}
		if r.ctx != unsafe { nil } {
			C.eglDestroyContext(r.dpy, r.ctx)
			r.ctx = unsafe { nil }
		}
		C.eglTerminate(r.dpy)
		r.dpy = unsafe { nil }
	}
	if r.kms != unsafe { nil } {
		r.kms.restore_and_close()
		r.kms = unsafe { nil }
	}
}

module main

import os
import text.shape

#flag -lEGL
#flag -lGL

const egl_surface_type = i32(0x3033)
const egl_pbuffer_bit = i32(0x0001)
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
const gl_scissor_test = u32(0x0c11)
const gl_texture_2d = u32(0x0de1)
const gl_src_alpha = u32(0x0302)
const gl_one_minus_src_alpha = u32(0x0303)
const gl_projection = u32(0x1701)
const gl_modelview = u32(0x1700)
const gl_unpack_alignment = u32(0x0cf5)
const gl_alpha = u32(0x1906)
const gl_rgba = u32(0x1908)
const gl_unsigned_byte = u32(0x1401)
const gl_texture_mag_filter = u32(0x2800)
const gl_texture_min_filter = u32(0x2801)
const gl_texture_wrap_s = u32(0x2802)
const gl_texture_wrap_t = u32(0x2803)
const gl_nearest = i32(0x2600)
const gl_linear = i32(0x2601)
const gl_clamp_to_edge = i32(0x812f)
const gl_no_error = u32(0)

const fb_width = 512
const fb_height = 256

fn C.eglGetDisplay(display_id voidptr) voidptr
fn C.eglInitialize(dpy voidptr, major voidptr, minor voidptr) u32
fn C.eglBindAPI(api u32) u32
fn C.eglChooseConfig(dpy voidptr, attrib_list voidptr, configs voidptr, config_size i32, num_config voidptr) u32
fn C.eglCreateContext(dpy voidptr, config voidptr, share_context voidptr, attrib_list voidptr) voidptr
fn C.eglCreatePbufferSurface(dpy voidptr, config voidptr, attrib_list voidptr) voidptr
fn C.eglMakeCurrent(dpy voidptr, draw voidptr, read voidptr, ctx voidptr) u32
fn C.eglDestroySurface(dpy voidptr, surface voidptr) u32
fn C.eglDestroyContext(dpy voidptr, ctx voidptr) u32
fn C.eglTerminate(dpy voidptr) u32
fn C.eglGetError() u32

fn C.glViewport(x i32, y i32, width i32, height i32)
fn C.glScissor(x i32, y i32, width i32, height i32)
fn C.glEnable(cap u32)
fn C.glDisable(cap u32)
fn C.glBlendFunc(sfactor u32, dfactor u32)
fn C.glMatrixMode(mode u32)
fn C.glLoadIdentity()
fn C.glOrtho(left f64, right f64, bottom f64, top f64, near f64, far f64)
fn C.glClearColor(red f32, green f32, blue f32, alpha f32)
fn C.glClear(mask u32)
fn C.glColor4f(red f32, green f32, blue f32, alpha f32)
fn C.glTexCoord2f(s f32, t f32)
fn C.glBegin(mode u32)
fn C.glVertex2f(x f32, y f32)
fn C.glEnd()
fn C.glPixelStorei(pname u32, param i32)
fn C.glGenTextures(n i32, textures &u32)
fn C.glDeleteTextures(n i32, textures &u32)
fn C.glBindTexture(target u32, texture u32)
fn C.glTexParameteri(target u32, pname u32, param i32)
fn C.glTexImage2D(target u32, level i32, internal_format i32, width i32, height i32, border i32, format u32, typ u32, data voidptr)
fn C.glTexSubImage2D(target u32, level i32, xoffset i32, yoffset i32, width i32, height i32, format u32, typ u32, data voidptr)
fn C.glFinish()
fn C.glReadPixels(x i32, y i32, width i32, height i32, format u32, typ u32, pixels voidptr)
fn C.glGetError() u32

fn hex(v u32) string {
	return '0x' + v.hex()
}

fn require(ok bool, what string) ! {
	if !ok {
		return error(what)
	}
}

// Top-left (x, y) pixel lookup from GL bottom-up glReadPixels buffer.
fn pixel_at(pixels []u8, x int, y int) [4]u8 {
	idx := ((fb_height - 1 - y) * fb_width + x) * 4
	return [pixels[idx], pixels[idx + 1], pixels[idx + 2], pixels[idx + 3]]!
}

fn require_pixel(pixels []u8, x int, y int, expected [4]u8, tol int, label string) ! {
	got := pixel_at(pixels, x, y)
	for c in 0 .. 4 {
		diff := int(got[c]) - int(expected[c])
		if diff < -tol || diff > tol {
			return error('${label} pixel (${x},${y}) ch ${c}: expected ${expected[c]}±${tol}, got ${got}')
		}
	}
}

fn write_ppm(path string, pixels []u8, width int, height int) ! {
	mut out := 'P6\n${width} ${height}\n255\n'.bytes()
	for y in 0 .. height {
		src_y := height - 1 - y
		for x in 0 .. width {
			i := (src_y * width + x) * 4
			out << pixels[i]
			out << pixels[i + 1]
			out << pixels[i + 2]
		}
	}
	os.write_file_array(path, out)!
}

fn draw_quad(x0 f32, y0 f32, x1 f32, y1 f32) {
	C.glBegin(gl_quads)
	C.glTexCoord2f(0.0, 0.0)
	C.glVertex2f(x0, y0)
	C.glTexCoord2f(1.0, 0.0)
	C.glVertex2f(x1, y0)
	C.glTexCoord2f(1.0, 1.0)
	C.glVertex2f(x1, y1)
	C.glTexCoord2f(0.0, 1.0)
	C.glVertex2f(x0, y1)
	C.glEnd()
}

fn find_mono_font() string {
	candidates := [
		'/usr/share/fonts/dejavu/DejaVuSansMono.ttf',
		'/usr/share/fonts/dejavu/DejaVuSans.ttf',
		'/usr/share/fonts/unifont/unifont.otf',
		'/usr/share/fonts/TTF/DejaVuSansMono.ttf',
	]
	for p in candidates {
		if os.is_file(p) {
			return p
		}
	}
	return ''
}

fn run() ! {
	dpy := C.eglGetDisplay(unsafe { nil })
	require(dpy != unsafe { nil }, 'eglGetDisplay failed')!
	mut major := i32(0)
	mut minor := i32(0)
	require(C.eglInitialize(dpy, voidptr(&major), voidptr(&minor)) == egl_true, 'eglInitialize failed: ${hex(C.eglGetError())}')!
	require(C.eglBindAPI(egl_opengl_api) == egl_true, 'eglBindAPI failed')!

	attrs := [
		egl_surface_type,
		egl_pbuffer_bit,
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
	mut num_config := i32(0)
	require(C.eglChooseConfig(dpy, attrs.data, voidptr(&config), 1, voidptr(&num_config)) == egl_true, 'eglChooseConfig failed')!
	require(num_config == 1, 'no EGL config')!
	mut ctx := C.eglCreateContext(dpy, config, unsafe { nil }, unsafe { nil })
	require(ctx != unsafe { nil }, 'eglCreateContext failed: ${hex(C.eglGetError())}')!
	pattrs := [egl_width, i32(fb_width), egl_height, i32(fb_height), egl_none]
	mut surface := C.eglCreatePbufferSurface(dpy, config, pattrs.data)
	require(surface != unsafe { nil }, 'eglCreatePbufferSurface failed: ${hex(C.eglGetError())}')!
	require(C.eglMakeCurrent(dpy, surface, surface, ctx) == egl_true, 'eglMakeCurrent failed')!

	C.glViewport(0, 0, fb_width, fb_height)
	C.glMatrixMode(gl_projection)
	C.glLoadIdentity()
	C.glOrtho(0, fb_width, fb_height, 0, -1, 1)
	C.glMatrixMode(gl_modelview)
	C.glLoadIdentity()

	// Clear to dark slate (#10141c -> 16, 20, 28, 255).
	C.glClearColor(f32(16.0 / 255.0), f32(20.0 / 255.0), f32(28.0 / 255.0), 1.0)
	C.glClear(gl_color_buffer_bit)

	// 1. Ortho quad (20..100, 20..100) in solid cyan.
	C.glColor4f(0.0, 1.0, 1.0, 1.0)
	draw_quad(20, 20, 100, 100)

	// 2. 3D hardware scissor: draw a wide yellow quad (120..220, 20..100) with
	// GL scissor restricted to GL x=140..180, y=(256-80)..(256-40) -> top-down 40..80.
	C.glEnable(gl_scissor_test)
	C.glScissor(140, fb_height - 80, 40, 40)
	C.glColor4f(1.0, 1.0, 0.0, 1.0)
	draw_quad(120, 20, 220, 100)
	C.glDisable(gl_scissor_test)

	// 3. Hardware alpha blending: blue base (240..320, 20..100), then 50% red over (260..300, 40..80).
	C.glColor4f(0.0, 0.0, 1.0, 1.0)
	draw_quad(240, 20, 320, 100)
	C.glEnable(gl_blend)
	C.glBlendFunc(gl_src_alpha, gl_one_minus_src_alpha)
	C.glColor4f(1.0, 0.0, 0.0, 0.5)
	draw_quad(260, 40, 300, 80)
	C.glDisable(gl_blend)

	// 4. GL_RGBA 2x2 texture with GL_NEAREST at (340..420, 20..100).
	mut rgba_tex := u32(0)
	C.glGenTextures(1, &rgba_tex)
	C.glBindTexture(gl_texture_2d, rgba_tex)
	C.glTexParameteri(gl_texture_2d, gl_texture_min_filter, gl_nearest)
	C.glTexParameteri(gl_texture_2d, gl_texture_mag_filter, gl_nearest)
	C.glTexParameteri(gl_texture_2d, gl_texture_wrap_s, gl_clamp_to_edge)
	C.glTexParameteri(gl_texture_2d, gl_texture_wrap_t, gl_clamp_to_edge)
	tex2x2 := [
		u8(255),
		0,
		0,
		255,
		0,
		255,
		0,
		255,
		0,
		0,
		255,
		255,
		255,
		255,
		255,
		255,
	]
	C.glPixelStorei(gl_unpack_alignment, 1)
	C.glTexImage2D(gl_texture_2d, 0, i32(gl_rgba), 2, 2, 0, gl_rgba, gl_unsigned_byte, tex2x2.data)
	C.glEnable(gl_texture_2d)
	C.glColor4f(1.0, 1.0, 1.0, 1.0)
	draw_quad(340, 20, 420, 100)
	C.glDisable(gl_texture_2d)

	// 5. GL_ALPHA (R8_UNORM + scs_alpha_from_r) glyph rendering via vlib/text.
	font_path := find_mono_font()
	require(font_path != '', 'no monospace TTF/OTF font found on system')!
	font := shape.load_font_file(font_path)!
	atlas_w := 512
	atlas_h := 128
	mut alpha_tex := u32(0)
	C.glGenTextures(1, &alpha_tex)
	C.glBindTexture(gl_texture_2d, alpha_tex)
	C.glTexParameteri(gl_texture_2d, gl_texture_min_filter, gl_linear)
	C.glTexParameteri(gl_texture_2d, gl_texture_mag_filter, gl_linear)
	C.glTexParameteri(gl_texture_2d, gl_texture_wrap_s, gl_clamp_to_edge)
	C.glTexParameteri(gl_texture_2d, gl_texture_wrap_t, gl_clamp_to_edge)
	C.glTexImage2D(gl_texture_2d, 0, i32(gl_alpha), atlas_w, atlas_h, 0, gl_alpha, gl_unsigned_byte, unsafe { nil })

	em_px := 36.0
	msg := 'Hello Gen9 Iris!'
	mut pen_x := f32(24.0)
	baseline_y := f32(180.0)
	mut atlas_x := 2
	C.glEnable(gl_texture_2d)
	C.glEnable(gl_blend)
	C.glBlendFunc(gl_src_alpha, gl_one_minus_src_alpha)
	C.glColor4f(0.2, 1.0, 0.4, 1.0) // bright green
	for ch in msg.runes() {
		gid := font.glyph_index(ch)
		adv := f32(font.glyph_advance(gid, em_px))
		bm := font.rasterize(gid, em_px, 0, 0)
		if !bm.is_empty() && atlas_x + bm.width + 2 < atlas_w && bm.height + 2 < atlas_h {
			C.glTexSubImage2D(gl_texture_2d, 0, atlas_x, 2, bm.width, bm.height, gl_alpha, gl_unsigned_byte, bm.coverage.data)
			u0 := f32(atlas_x) / f32(atlas_w)
			v0 := f32(2) / f32(atlas_h)
			u1 := f32(atlas_x + bm.width) / f32(atlas_w)
			v1 := f32(2 + bm.height) / f32(atlas_h)
			gx0 := pen_x - f32(bm.left)
			gy0 := baseline_y - f32(bm.top)
			gx1 := gx0 + f32(bm.width)
			gy1 := gy0 + f32(bm.height)
			C.glBegin(gl_quads)
			C.glTexCoord2f(u0, v0)
			C.glVertex2f(gx0, gy0)
			C.glTexCoord2f(u1, v0)
			C.glVertex2f(gx1, gy0)
			C.glTexCoord2f(u1, v1)
			C.glVertex2f(gx1, gy1)
			C.glTexCoord2f(u0, v1)
			C.glVertex2f(gx0, gy1)
			C.glEnd()
			atlas_x += bm.width + 2
		}
		pen_x += adv
	}
	C.glDisable(gl_blend)
	C.glDisable(gl_texture_2d)
	C.glFinish()

	err := C.glGetError()
	require(err == gl_no_error, 'GL error ${hex(err)}')!

	// Owned here, never moved: unsafe slice keeps -ownership happy with the
	// by-reference require_pixel helper.
	mut pixels := unsafe { []u8{len: fb_width * fb_height * 4} }
	C.glReadPixels(0, 0, fb_width, fb_height, gl_rgba, gl_unsigned_byte, pixels.data)

	// Verify background, ortho quad, 3D scissor, alpha blend, RGBA texture.
	require_pixel(pixels, 5, 5, [u8(16), 20, 28, 255]!, 1, 'background')!
	require_pixel(pixels, 60, 60, [u8(0), 255, 255, 255]!, 2, 'ortho quad')!
	require_pixel(pixels, 160, 60, [u8(255), 255, 0, 255]!, 2, 'scissor inside')!
	require_pixel(pixels, 130, 60, [u8(16), 20, 28, 255]!, 1, 'scissor outside left')!
	require_pixel(pixels, 160, 30, [u8(16), 20, 28, 255]!, 1, 'scissor outside top')!
	require_pixel(pixels, 250, 30, [u8(0), 0, 255, 255]!, 2, 'blend base blue')!
	require_pixel(pixels, 280, 60, [u8(128), 0, 128, 191]!, 4, 'blend 50% red over blue')!
	require_pixel(pixels, 360, 40, [u8(255), 0, 0, 255]!, 2, 'tex top-left red')!
	require_pixel(pixels, 400, 40, [u8(0), 255, 0, 255]!, 2, 'tex top-right green')!
	require_pixel(pixels, 360, 80, [u8(0), 0, 255, 255]!, 2, 'tex bottom-left blue')!
	require_pixel(pixels, 400, 80, [u8(255), 255, 255, 255]!, 2, 'tex bottom-right white')!

	// Verify glyph region has bright green pixels from R8_UNORM alpha texturing.
	mut glyph_lit := 0
	for y in 140 .. 200 {
		for x in 20 .. 460 {
			px := pixel_at(pixels, x, y)
			if px[1] > 180 && px[1] > px[0] * 2 {
				glyph_lit++
			}
		}
	}
	println('textest: glyph lit pixels = ${glyph_lit}')
	require(glyph_lit > 150, 'expected rendered green glyph pixels > 150, got ${glyph_lit}')!

	write_ppm('/tmp/mvtextest.ppm', pixels, fb_width, fb_height)!
	println('wrote /tmp/mvtextest.ppm (${fb_width}x${fb_height})')

	C.glDeleteTextures(1, &rgba_tex)
	C.glDeleteTextures(1, &alpha_tex)
	require(C.eglMakeCurrent(dpy, unsafe { nil }, unsafe { nil }, unsafe { nil }) == egl_true, 'eglMakeCurrent(none) failed')!
	require(C.eglDestroySurface(dpy, surface) == egl_true, 'eglDestroySurface failed')!
	require(C.eglDestroyContext(dpy, ctx) == egl_true, 'eglDestroyContext failed')!
	require(C.eglTerminate(dpy) == egl_true, 'eglTerminate failed')!
	println('mvtextest: PASS')
}

fn main() {
	run() or {
		eprintln('mvtextest: ${err}')
		exit(1)
	}
}

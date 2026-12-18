module main

import os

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
const gl_triangles = u32(0x0004)
const gl_quads = u32(0x0007)
const gl_float = u32(0x1406)
const gl_vertex_array = u32(0x8074)
const gl_rgba = u32(0x1908)
const gl_unsigned_byte = u32(0x1401)
const gl_no_error = u32(0)
const fb_width = 256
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
fn C.glClearColor(red f32, green f32, blue f32, alpha f32)
fn C.glClear(mask u32)
fn C.glColor3f(red f32, green f32, blue f32)
fn C.glBegin(mode u32)
fn C.glVertex2f(x f32, y f32)
fn C.glEnd()
fn C.glEnableClientState(array u32)
fn C.glDisableClientState(array u32)
fn C.glVertexPointer(size i32, typ u32, stride i32, ptr voidptr)
fn C.glDrawArrays(mode u32, first i32, count i32)
fn C.glFinish()
fn C.glReadPixels(x i32, y i32, width i32, height i32, format u32, typ u32, pixels voidptr)
fn C.glGetError() u32

fn require_pixel(pixels []u8, x int, y int, expected [4]u8, label string) ! {
	idx := ((fb_height - 1 - y) * fb_width + x) * 4
	for c in 0 .. 4 {
		diff := int(pixels[idx + c]) - int(expected[c])
		if diff < -3 || diff > 3 {
			return error('${label} pixel (${x},${y}) channel ${c}: expected ${expected[c]}, got ${pixels[idx + c]}')
		}
	}
}

fn hex(v u32) string {
	return '0x' + v.hex()
}

fn require(ok bool, what string) ! {
	if !ok {
		return error(what)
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

fn check_quad_draws(mut pixels []u8) ! {
	C.glViewport(0, 0, fb_width, fb_height)
	C.glClearColor(0, 0, 0, 1)
	C.glClear(gl_color_buffer_bit)
	C.glEnableClientState(gl_vertex_array)
	left := [f32(-0.75), -0.5, -0.25, -0.5, -0.25, 0.5, -0.75, 0.5]!
	C.glColor3f(1, 0, 0)
	C.glVertexPointer(2, gl_float, 0, voidptr(&left))
	C.glDrawArrays(gl_quads, 0, 4)

	// The expanded draw exceeds the 1 MiB batch VBO. Only the last quad
	// has area, so this tests the end of the reservation with little raster work.
	quad_count := 4096
	mut right := []f32{len: quad_count * 8}
	last := [f32(0.25), -0.5, 0.75, -0.5, 0.75, 0.5, 0.25, 0.5]!
	for i, v in last {
		right[right.len - last.len + i] = v
	}
	C.glColor3f(0, 1, 0)
	C.glVertexPointer(2, gl_float, 0, right.data)
	C.glDrawArrays(gl_quads, 0, quad_count * 4)
	C.glDisableClientState(gl_vertex_array)
	C.glFinish()
	C.glReadPixels(0, 0, fb_width, fb_height, gl_rgba, gl_unsigned_byte, pixels.data)
	err := C.glGetError()
	require(err == gl_no_error, 'quad draws: GL error ${hex(err)}')!

	red := [u8(255), 0, 0, 255]!
	green := [u8(0), 255, 0, 255]!
	require_pixel(pixels, 48, 80, red, 'small quad upper-left')!
	require_pixel(pixels, 80, 176, red, 'small quad lower-right')!
	require_pixel(pixels, 176, 80, green, 'large draw upper-left')!
	require_pixel(pixels, 208, 176, green, 'large draw lower-right')!
	require_pixel(pixels, 128, 128, [u8(0), 0, 0, 255]!, 'gap between quads')!
	println('quad draws (small and oversized): PASS')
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

	C.glViewport(32, 32, 192, 192)
	C.glClearColor(f32(0.05), f32(0.10), f32(0.20), f32(1.0))
	C.glClear(gl_color_buffer_bit)
	C.glBegin(gl_triangles)
	C.glColor3f(f32(1.0), f32(0.0), f32(0.0))
	C.glVertex2f(f32(0.0), f32(0.85))
	C.glColor3f(f32(0.0), f32(1.0), f32(0.0))
	C.glVertex2f(f32(-0.8), f32(-0.75))
	C.glColor3f(f32(0.0), f32(0.0), f32(1.0))
	C.glVertex2f(f32(0.8), f32(-0.75))
	C.glEnd()
	C.glFinish()

	//所有权 is held by this function and never transferred; take an owned copy so
	// -ownership moves are satisfied by the pass-by-reference helpers below.
	mut pixels := unsafe { []u8{len: fb_width * fb_height * 4} }
	C.glReadPixels(0, 0, fb_width, fb_height, gl_rgba, gl_unsigned_byte, pixels.data)
	err := C.glGetError()
	require(err == gl_no_error, 'GL error ${hex(err)}')!

	// Background at bottom-left; interpolated RGB across the 192x192 viewport
	// at GL (32,32), which is top-left (32,32) in the image.
	require_pixel(pixels, 0, 0, [u8(13), 26, 51, 255], 'background')!
	require_pixel(pixels, 128, 127, [u8(120), 66, 68, 255], 'centre')!
	require_pixel(pixels, 128, 55, [u8(240), 7, 8, 255], 'top vertex')!
	require_pixel(pixels, 65, 185, [u8(24), 219, 12, 255], 'bottom-left')!
	require_pixel(pixels, 190, 185, [u8(24), 12, 219, 255], 'bottom-right')!
	// Above the viewport would be inside the old full-surface triangle; it must
	// remain background because the viewport clips the primitive.
	require_pixel(pixels, 128, 25, [u8(13), 26, 51, 255], 'above viewport')!

	mut triangle_pixels := 0
	for i := 0; i < pixels.len; i += 4 {
		if pixels[i] != 13 || pixels[i + 1] != 26 || pixels[i + 2] != 51 {
			triangle_pixels++
		}
	}
	// Expected area in the 192x192 viewport ~= 0.5 * 153.6 * 153.6 = 11796.
	if triangle_pixels < 9000 || triangle_pixels > 14500 {
		return error('unexpected triangle area: ${triangle_pixels} pixels')
	}
	println('triangle pixels: ${triangle_pixels}')
	write_ppm('/tmp/mvtriangle.ppm', pixels, fb_width, fb_height)!
	println('wrote /tmp/mvtriangle.ppm (${fb_width}x${fb_height})')
	check_quad_draws(mut pixels)!
	require(C.eglMakeCurrent(dpy, unsafe { nil }, unsafe { nil }, unsafe { nil }) == egl_true, 'eglMakeCurrent(none) failed')!
	require(C.eglDestroySurface(dpy, surface) == egl_true, 'eglDestroySurface failed')!
	require(C.eglDestroyContext(dpy, ctx) == egl_true, 'eglDestroyContext failed')!
	require(C.eglTerminate(dpy) == egl_true, 'eglTerminate failed')!
	println('mvtriangle: PASS')
}

fn main() {
	run() or {
		eprintln('mvtriangle: ${err}')
		exit(1)
	}
}

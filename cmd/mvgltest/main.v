module main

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
const egl_depth_size = i32(0x3025)
const egl_stencil_size = i32(0x3026)
const egl_none = i32(0x3038)
const egl_width = i32(0x3057)
const egl_height = i32(0x3056)
const egl_opengl_api = u32(0x30a2)
const egl_true = u32(1)
const gl_color_buffer_bit = u32(0x00004000)
const gl_scissor_test = u32(0x0c11)
const gl_viewport = u32(0x0ba2)
const gl_scissor_box = u32(0x0c10)
const gl_rgba = u32(0x1908)
const gl_unsigned_byte = u32(0x1401)
const gl_version = u32(0x1f02)
const gl_renderer = u32(0x1f01)
const gl_vendor = u32(0x1f00)
const gl_no_error = u32(0)
const fb_width = 64
const fb_height = 64

fn C.eglGetDisplay(display_id voidptr) voidptr
fn C.eglInitialize(dpy voidptr, major voidptr, minor voidptr) u32
fn C.eglBindAPI(api u32) u32
fn C.eglChooseConfig(dpy voidptr, attrib_list voidptr, configs voidptr, config_size i32, num_config voidptr) u32
fn C.eglCreateContext(dpy voidptr, config voidptr, share_context voidptr, attrib_list voidptr) voidptr
fn C.eglCreatePbufferSurface(dpy voidptr, config voidptr, attrib_list voidptr) voidptr
fn C.eglMakeCurrent(dpy voidptr, draw voidptr, read voidptr, ctx voidptr) u32
fn C.eglGetProcAddress(name &char) voidptr
fn C.eglDestroySurface(dpy voidptr, surface voidptr) u32
fn C.eglDestroyContext(dpy voidptr, ctx voidptr) u32
fn C.eglTerminate(dpy voidptr) u32
fn C.eglGetError() u32

fn C.glGetString(name u32) &char
fn C.glGetError() u32
fn C.glGetIntegerv(pname u32, data voidptr)
fn C.glClearColor(red f32, green f32, blue f32, alpha f32)
fn C.glClear(mask u32)
fn C.glEnable(cap u32)
fn C.glDisable(cap u32)
fn C.glScissor(x i32, y i32, width i32, height i32)
fn C.glReadPixels(x i32, y i32, width i32, height i32, format u32, typ u32, pixels voidptr)
fn C.glFinish()

fn require(ok bool, what string) ! {
	if !ok {
		return error(what)
	}
}

fn expect_pixel(pixels []u8, x int, y int, width int, expected [4]u8) ! {
	idx := (y * width + x) * 4
	for c in 0 .. 4 {
		if pixels[idx + c] != expected[c] {
			return error('pixel (${x},${y}) channel ${c}: expected ${expected[c]}, got ${pixels[idx + c]}')
		}
	}
}

fn run() ! {
	dpy := C.eglGetDisplay(unsafe { nil })
	require(dpy != unsafe { nil }, 'eglGetDisplay failed')!
	mut major := i32(0)
	mut minor := i32(0)
	require(C.eglInitialize(dpy, voidptr(&major), voidptr(&minor)) == egl_true, 'eglInitialize failed: ${hex(C.eglGetError())}')!
	println('eglInitialize: ${major}.${minor}')
	require(C.eglBindAPI(egl_opengl_api) == egl_true, 'eglBindAPI failed')!

	config_attrs := [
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
		egl_depth_size,
		i32(0),
		egl_stencil_size,
		i32(0),
		egl_none,
	]
	mut config := voidptr(unsafe { nil })
	mut num_config := i32(0)
	require(C.eglChooseConfig(dpy, config_attrs.data, voidptr(&config), 1, voidptr(&num_config)) == egl_true, 'eglChooseConfig failed: ${hex(C.eglGetError())}')!
	require(num_config == 1 && config != unsafe { nil }, 'no matching EGL config')!

	mut ctx := C.eglCreateContext(dpy, config, unsafe { nil }, unsafe { nil })
	require(ctx != unsafe { nil }, 'eglCreateContext failed: ${hex(C.eglGetError())}')!

	pbuf_attrs := [
		egl_width,
		i32(64),
		egl_height,
		i32(64),
		egl_none,
	]
	mut surface := C.eglCreatePbufferSurface(dpy, config, pbuf_attrs.data)
	require(surface != unsafe { nil }, 'eglCreatePbufferSurface failed: ${hex(C.eglGetError())}')!
	require(C.eglMakeCurrent(dpy, surface, surface, ctx) == egl_true, 'eglMakeCurrent failed: ${hex(C.eglGetError())}')!

	version := unsafe { cstring_to_vstring(C.glGetString(gl_version)) }
	renderer := unsafe { cstring_to_vstring(C.glGetString(gl_renderer)) }
	vendor := unsafe { cstring_to_vstring(C.glGetString(gl_vendor)) }
	println('GL_VERSION: ${version}')
	println('GL_RENDERER: ${renderer}')
	println('GL_VENDOR: ${vendor}')
	require(C.eglGetProcAddress(c'glClear') != unsafe { nil }, 'eglGetProcAddress(glClear) failed')!
	require(C.eglGetProcAddress(c'glReadPixels') != unsafe { nil }, 'eglGetProcAddress(glReadPixels) failed')!

	// Full clear: (0.25, 0.5, 0.75, 1.0) -> RGBA bytes 64,128,191,255.
	width := fb_width
	height := fb_height
	base_color := [u8(64), 128, 191, 255]!
	C.glClearColor(f32(0.25), f32(0.5), f32(0.75), f32(1.0))
	C.glClear(gl_color_buffer_bit)
	C.glFinish()
	mut pixels := []u8{len: width * height * 4}
	C.glReadPixels(0, 0, width, height, gl_rgba, gl_unsigned_byte, pixels.data)
	for y in 0 .. height {
		for x in 0 .. width {
			expect_pixel(pixels, x, y, width, base_color)!
		}
	}
	println('glClear full: PASS')

	// Scissored clear: GL box (10,10,20,20) is bottom-left relative.
	C.glEnable(gl_scissor_test)
	C.glScissor(10, 10, 20, 20)
	C.glClearColor(f32(1.0), f32(0.0), f32(0.0), f32(1.0))
	C.glClear(gl_color_buffer_bit)
	C.glFinish()
	red := [u8(255), 0, 0, 255]!
	pixels = []u8{len: width * height * 4}
	C.glReadPixels(0, 0, width, height, gl_rgba, gl_unsigned_byte, pixels.data)
	for y in 0 .. height {
		for x in 0 .. width {
			inside := x >= 10 && x < 30 && y >= 10 && y < 30
			expect_pixel(pixels, x, y, width, if inside { red } else { base_color })!
		}
	}
	println('glClear scissor: PASS')

	mut vp := [4]i32{}
	C.glGetIntegerv(gl_viewport, voidptr(&vp))
	require(vp == [i32(0), 0, 64, 64]!, 'unexpected viewport ${vp}')!
	mut sc := [4]i32{}
	C.glGetIntegerv(gl_scissor_box, voidptr(&sc))
	require(sc == [i32(10), 10, 20, 20]!, 'unexpected scissor ${sc}')!
	C.glDisable(gl_scissor_test)
	require(C.glGetError() == gl_no_error, 'unexpected GL error')!

	require(C.eglMakeCurrent(dpy, unsafe { nil }, unsafe { nil }, unsafe { nil }) == egl_true, 'eglMakeCurrent(none) failed')!
	require(C.eglDestroySurface(dpy, surface) == egl_true, 'eglDestroySurface failed')!
	require(C.eglDestroyContext(dpy, ctx) == egl_true, 'eglDestroyContext failed')!
	require(C.eglTerminate(dpy) == egl_true, 'eglTerminate failed')!
	println('mvgltest: PASS')
}

fn hex(v u32) string {
	return '0x' + v.hex()
}

fn main() {
	run() or {
		eprintln('mvgltest: ${err}')
		exit(1)
	}
}

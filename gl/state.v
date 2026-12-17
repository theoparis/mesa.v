module gl

import drm

@[heap]
struct Config {}

@[heap]
struct Display {
mut:
	initialized bool
	fd          int
	mgr         drm.Bufmgr
	mgr_valid   bool
}

@[heap]
struct Surface {
mut:
	display &Display
	width   int
	height  int
	pitch   u32
	buffer  drm.Buffer
}

struct GlVertex {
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

@[heap]
struct Context {
mut:
	viewport [4]int
	scissor  [4]int
	// scissor_test_enabled mirrors glEnable(GL_SCISSOR_TEST).
	scissor_test_enabled bool
	clear_color          [4]f32
	color                [4]f32
	pack_alignment       int
	last_error           u32
	begin_mode           u32
	in_begin             bool
	vertices             []GlVertex
}

__global g_display = &Display(unsafe { nil })
__global g_config = &Config(unsafe { nil })
__global g_current_display = &Display(unsafe { nil })
__global g_draw_surface = &Surface(unsafe { nil })
__global g_read_surface = &Surface(unsafe { nil })
__global g_current_context = &Context(unsafe { nil })
__global g_egl_error = u32(0)
__global g_client_api = u32(0x30a2) // EGL_OPENGL_API

fn set_egl_error(code u32) {
	if g_egl_error == 0 {
		g_egl_error = code
	}
}

fn current_gl_context() &Context {
	return g_current_context
}

fn set_gl_error(code u32) {
	if g_current_context != unsafe { nil } && g_current_context.last_error == 0 {
		g_current_context.last_error = code
	}
}

const gl_wait_timeout_ns = i64(5_000_000_000)

fn wait_surface(s &Surface) ! {
	if s == unsafe { nil } {
		return
	}
	s.buffer.wait(gl_wait_timeout_ns)!
}

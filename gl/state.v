module gl

import drm
import intel.gen9

@[heap]
struct Config {}

@[heap]
struct Display {
mut:
	initialized bool
	fd          int
	owns_fd     bool
	kms         &drm.KmsDisplay = unsafe { nil }
	mgr         drm.Bufmgr
	mgr_valid   bool
}

@[heap]
struct Surface {
mut:
	display   &Display
	width     int
	height    int
	pitch     u32
	is_bgra   bool
	is_window bool
	buffer    drm.Buffer
	buffers   [2]drm.Buffer
	fb_ids    [2]u32
	back_idx  int
	kms       &drm.KmsDisplay = unsafe { nil }
}

fn (s &Surface) active_buffer() &drm.Buffer {
	if s.is_window {
		return &s.buffers[s.back_idx]
	}
	return &s.buffer
}

@[heap]
struct Texture {
mut:
	id         u32
	width      int
	height     int
	pitch      u32
	bpp        u32
	hw_format  u32
	hw_scs     u32
	min_linear bool
	mag_linear bool
	clamp_s    bool
	clamp_t    bool
	has_bo     bool
	bo         drm.Buffer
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
	u f32
	v f32
}

fn identity_mat4() [16]f32 {
	return [
		f32(1), 0, 0, 0,
		0, 1, 0, 0,
		0, 0, 1, 0,
		0, 0, 0, 1,
	]!
}

@[heap]
struct Context {
mut:
	viewport [4]int
	scissor  [4]int
	// scissor_test_enabled mirrors glEnable(GL_SCISSOR_TEST).
	scissor_test_enabled bool
	blend_enabled        bool
	blend_src            u32
	blend_dst            u32
	texture_2d_enabled   bool
	bound_texture_2d     u32
	next_texture_id      u32
	textures             map[u32]&Texture
	clear_color          [4]f32
	color                [4]f32
	texcoord             [2]f32
	pack_alignment       int
	unpack_alignment     int
	matrix_mode          u32
	modelview            [16]f32
	projection           [16]f32
	mv_stack             [][16]f32
	proj_stack           [][16]f32
	va_vertex_enabled    bool
	va_vertex_size       i32
	va_vertex_type       u32
	va_vertex_stride     i32
	va_vertex_ptr        voidptr
	va_color_enabled     bool
	va_color_size        i32
	va_color_type        u32
	va_color_stride      i32
	va_color_ptr         voidptr
	va_texcoord_enabled  bool
	va_texcoord_size     i32
	va_texcoord_type     u32
	va_texcoord_stride   i32
	va_texcoord_ptr      voidptr
	last_error           u32
	begin_mode           u32
	in_begin             bool
	vertices             []GlVertex
}

fn new_gl_context() &Context {
	return &Context{
		clear_color:      [f32(0), 0, 0, 0]!
		color:            [f32(1), 1, 1, 1]!
		blend_src:        gen9.blend_one
		blend_dst:        gen9.blend_zero
		next_texture_id:  1
		textures:         map[u32]&Texture{}
		pack_alignment:   4
		unpack_alignment: 4
		matrix_mode:      0x1700 // GL_MODELVIEW
		modelview:        identity_mat4()
		projection:       identity_mat4()
	}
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
	s.active_buffer().wait(gl_wait_timeout_ns)!
}

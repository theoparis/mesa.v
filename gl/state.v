module gl

import drm
import intel.gen9

@[heap]
struct Config {}

@[heap]
struct Display {
mut:
	initialized bool
	// Number of outstanding eglInitialize calls on this process-wide display.
	// Several users in one process (glamor on multiple screens, GLX, clients)
	// each eglInitialize the same display; eglTerminate only releases the
	// bufmgr once the last one is gone.
	init_count    int
	fd            int
	owns_fd       bool
	kms           &drm.KmsDisplay = unsafe { nil }
	x11_display   voidptr
	swap_interval int = 1
	mgr           drm.Bufmgr
	mgr_valid     bool
}

@[heap]
struct Surface {
mut:
	display     &Display
	width       int
	height      int
	pitch       u32
	is_bgra     bool
	is_window   bool
	buffer      drm.Buffer
	buffers     [2]drm.Buffer
	fb_ids      [2]u32
	back_idx    int
	kms         &drm.KmsDisplay = unsafe { nil }
	x11_win     voidptr
	depth_bo    drm.Buffer
	has_depth   bool
	depth_pitch u32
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
	id            u32
	width         int
	height        int
	layers        int
	pitch         u32
	bpp           u32
	hw_format     u32
	hw_scs        u32
	min_linear    bool
	mag_linear    bool
	clamp_s       bool
	clamp_t       bool
	swizzle_a_red bool
	has_bo        bool
	bo            drm.Buffer
}

struct GlVertex {
pub mut:
	x     f32
	y     f32
	z     f32
	w     f32
	r     f32
	g     f32
	b     f32
	a     f32
	u     f32
	v     f32
	u2    f32
	v2    f32
	layer f32
}

fn identity_mat4() [16]f32 {
	return [
		f32(1),
		0,
		0,
		0,
		0,
		1,
		0,
		0,
		0,
		0,
		1,
		0,
		0,
		0,
		0,
		1,
	]!
}

@[heap]
struct Framebuffer {
mut:
	id           u32
	color_tex_id u32
	color_rbo_id u32
	depth_rbo_id u32
	depth_bo     drm.Buffer
	has_depth    bool
	depth_pitch  u32
	depth_w      int
	depth_h      int
}

@[heap]
struct BufferObject {
mut:
	id      u32
	data    []u8
	mapped  bool
	map_off int
	map_len int
}

struct VertexAttribState {
mut:
	enabled    bool
	size       i32 = 4
	typ        u32 = 0x1406 // GL_FLOAT
	normalized bool
	stride     i32
	ptr        voidptr
	vbo_id     u32
	divisor    u32
}

@[heap]
struct VertexArrayObject {
mut:
	id      u32
	attribs [16]VertexAttribState
	ebo_id  u32
}

@[heap]
struct ShaderObject {
mut:
	id       u32
	typ      u32
	source   string
	compiled bool
	log      string
}

struct UniformValue {
mut:
	name  string
	loc   i32
	fvals [16]f32
	ivals [4]i32
	count int
}

@[heap]
struct ProgramObject {
mut:
	id                u32
	vs_id             u32
	fs_id             u32
	vs_src            string
	fs_src            string
	linked            bool
	log               string
	attrib_locs       map[string]u32
	uniform_locs      map[string]i32
	uniforms          map[i32]&UniformValue
	next_uniform      i32 = 1
	uses_texture      bool
	array_sampler     string
	alpha_cutout      AlphaCutout
	solid_fg_loc      i32 = -1
	v_matrix_loc      i32 = -1
	fill_offset_loc   i32 = -1
	fill_size_inv_loc i32 = -1
	sampler_loc       i32 = -1
	mask_sampler_loc  i32 = -1
	vp_matrix_loc     i32 = -1
	offset_loc        i32 = -1
	u_size_loc        i32 = -1
	tex_sampler_loc   i32 = -1
	uses_mask         bool
	atlas_dim_inv     f32 = 1.0
}

@[heap]
struct SamplerObject {
mut:
	id         u32
	min_linear bool
	mag_linear bool
	clamp_s    bool = true
	clamp_t    bool = true
}

@[heap]
struct RenderbufferObject {
mut:
	id     u32
	width  int
	height int
	format u32
	// Set by glEGLImageTargetRenderbufferStorageOES: the renderbuffer renders
	// into the EGLImage's BO instead of a texture-backed FBO.
	has_bo    bool
	bo        drm.Buffer
	pitch     u32
	hw_format u32
	hw_scs    u32
	is_bgra   bool
	bpp       u32
}

@[heap]
struct Context {
mut:
	gl_profile_mask  i32 = 2 // GL_CONTEXT_COMPATIBILITY_PROFILE_BIT
	gl_context_flags i32
	viewport         [4]int
	scissor          [4]int
	// scissor_test_enabled mirrors glEnable(GL_SCISSOR_TEST).
	scissor_test_enabled   bool
	blend_enabled          bool
	blend_src              u32
	blend_dst              u32
	blend_src_alpha        u32
	blend_dst_alpha        u32
	depth_test_enabled     bool
	cull_face_enabled      bool
	polygon_offset_enabled bool
	texture_2d_enabled     bool
	active_tex_unit        int
	bound_textures_2d      [16]u32
	bound_textures_array   [16]u32
	bound_texture_2d       u32
	next_texture_id        u32
	textures               map[u32]&Texture
	// FBOs
	next_fbo_id    u32 = 1
	bound_draw_fbo u32
	bound_read_fbo u32
	fbos           map[u32]&Framebuffer
	// VBOs / VAOs
	next_buffer_id     u32 = 1
	bound_array_buf    u32
	bound_element_buf  u32
	bound_pixel_pack   u32
	bound_pixel_unpack u32
	buffers            map[u32]&BufferObject
	next_vao_id        u32 = 1
	bound_vao          u32
	vaos               map[u32]&VertexArrayObject
	default_vao        &VertexArrayObject = unsafe { nil }
	// Shaders / Programs
	next_shader_id      u32 = 1
	shaders             map[u32]&ShaderObject
	programs            map[u32]&ProgramObject
	current_program     u32
	color_mask          [4]bool = [true, true, true, true]!
	unpack_row_length   int
	unpack_skip_rows    int
	unpack_skip_pixels  int
	pack_row_length     int
	next_sampler_id     u32 = 1
	samplers            map[u32]&SamplerObject
	bound_samplers      [16]u32
	next_rbo_id         u32 = 1
	rbos                map[u32]&RenderbufferObject
	bound_rbo           u32
	bound_uniform_buf   u32
	clear_color         [4]f32
	color               [4]f32
	texcoord            [2]f32
	pack_alignment      int
	unpack_alignment    int
	matrix_mode         u32
	modelview           [16]f32
	projection          [16]f32
	mv_stack            [][16]f32
	proj_stack          [][16]f32
	va_vertex_enabled   bool
	va_vertex_size      i32
	va_vertex_type      u32
	va_vertex_stride    i32
	va_vertex_ptr       voidptr
	va_vertex_buffer    u32
	va_color_enabled    bool
	va_color_size       i32
	va_color_type       u32
	va_color_stride     i32
	va_color_ptr        voidptr
	va_texcoord_enabled bool
	va_texcoord_size    i32
	va_texcoord_type    u32
	va_texcoord_stride  i32
	va_texcoord_ptr     voidptr
	last_error          u32
	begin_mode          u32
	in_begin            bool
	vertices            []GlVertex
}

fn new_gl_context() &Context {
	return &Context{
		clear_color:      [f32(0), 0, 0, 0]!
		color:            [f32(1), 1, 1, 1]!
		blend_src:        gen9.blend_one
		blend_dst:        gen9.blend_zero
		blend_src_alpha:  gen9.blend_one
		blend_dst_alpha:  gen9.blend_zero
		next_texture_id:  1
		textures:         map[u32]&Texture{}
		next_fbo_id:      1
		fbos:             map[u32]&Framebuffer{}
		next_buffer_id:   1
		buffers:          map[u32]&BufferObject{}
		next_vao_id:      1
		vaos:             map[u32]&VertexArrayObject{}
		default_vao:      &VertexArrayObject{ id: 0 }
		next_shader_id:   1
		shaders:          map[u32]&ShaderObject{}
		programs:         map[u32]&ProgramObject{}
		color_mask:       [true, true, true, true]!
		next_sampler_id:  1
		samplers:         map[u32]&SamplerObject{}
		next_rbo_id:      1
		rbos:             map[u32]&RenderbufferObject{}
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

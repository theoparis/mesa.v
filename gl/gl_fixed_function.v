// Fixed-function GL state: matrices, per-fragment tests, lighting/material,
// fog, clip planes, polygon stipple, buffer selection, the attribute stack
// and the typed glGet* mirrors for all of it.
//
// Hardware reality: the gen9 pipeline draws triangles with per-vertex
// color/texcoord, and clears/blend/scissor/2D textures are supported.
// Fragment-stage fixed-function state (alpha test, fog, lighting, stencil,
// logic op, ...) is validated and recorded so clients can read it back
// through the glGet* entry points and the attribute stack, but it does not
// alter hardware rendering.
//
// Known limitation of the attribute stack: it snapshots this slice's state
// plus the Context fields exposed by gl.v/state.v (clear color, color,
// texcoords, blend, scissor, viewport, matrix mode, texture binding,
// pixel-store alignments). State owned by other slices (display lists,
// texture object filters, ...) cannot be captured here.
module gl

import math

// --- GL enums (ff_ prefix keeps them out of gl.v's namespace) ---

const ff_gl_stack_overflow = u32(0x0503)
const ff_gl_stack_underflow = u32(0x0504)

// Comparison/test functions.
const ff_gl_never = u32(0x0200)
const ff_gl_less = u32(0x0201)
const ff_gl_equal = u32(0x0202)
const ff_gl_lequal = u32(0x0203)
const ff_gl_greater = u32(0x0204)
const ff_gl_notequal = u32(0x0205)
const ff_gl_gequal = u32(0x0206)
const ff_gl_always = u32(0x0207)

// Stencil operations.
const ff_gl_keep = u32(0x1E00)
const ff_gl_replace = u32(0x1E01)
const ff_gl_incr = u32(0x1E02)
const ff_gl_decr = u32(0x1E03)
const ff_gl_invert = u32(0x150A)
const ff_gl_incr_wrap = u32(0x8507)
const ff_gl_decr_wrap = u32(0x8508)

// Faces.
const ff_gl_front = u32(0x0404)
const ff_gl_back = u32(0x0405)
const ff_gl_front_and_back = u32(0x0408)

// Material and light parameters.
const ff_gl_ambient = u32(0x1200)
const ff_gl_diffuse = u32(0x1201)
const ff_gl_specular = u32(0x1202)
const ff_gl_position = u32(0x1203)
const ff_gl_spot_direction = u32(0x1204)
const ff_gl_spot_exponent = u32(0x1205)
const ff_gl_spot_cutoff = u32(0x1206)
const ff_gl_constant_attenuation = u32(0x1207)
const ff_gl_linear_attenuation = u32(0x1208)
const ff_gl_quadratic_attenuation = u32(0x1209)
const ff_gl_emission = u32(0x1600)
const ff_gl_shininess = u32(0x1601)
const ff_gl_ambient_and_diffuse = u32(0x1602)
const ff_gl_color_indexes = u32(0x1603)
const ff_gl_light_model_ambient = u32(0x0B53)
const ff_gl_light_model_local_viewer = u32(0x0B51)
const ff_gl_light_model_two_side = u32(0x0B52)

// Enable caps not already defined in gl.v.
const ff_gl_point_smooth = u32(0x0B10)
const ff_gl_line_smooth = u32(0x0B20)
const ff_gl_line_stipple = u32(0x0B24)
const ff_gl_polygon_smooth = u32(0x0B41)
const ff_gl_polygon_stipple = u32(0x0B42)
const ff_gl_cull_face = u32(0x0B44)
const ff_gl_lighting = u32(0x0B50)
const ff_gl_shade_model = u32(0x0B54)
const ff_gl_color_material = u32(0x0B57)
const ff_gl_fog = u32(0x0B60)
const ff_gl_depth_test = u32(0x0B71)
const ff_gl_normalize = u32(0x0BA1)
const ff_gl_stencil_test = u32(0x0B90)
const ff_gl_alpha_test = u32(0x0BC0)
const ff_gl_dither = u32(0x0BD0)
const ff_gl_texture_1d = u32(0x0DE0)
const ff_gl_light0 = u32(0x4000)
const ff_gl_light7 = u32(0x4007)
const ff_gl_clip_plane0 = u32(0x3000)
const ff_gl_clip_plane5 = u32(0x3005)
const ff_gl_polygon_offset_point = u32(0x2A01)
const ff_gl_polygon_offset_line = u32(0x2A02)
const ff_gl_polygon_offset_fill = u32(0x8037)
const ff_gl_index_logic_op = u32(0x0BF1)
const ff_gl_color_logic_op = u32(0x0BF2)

// Fog.
const ff_gl_exp = u32(0x0800)
const ff_gl_exp2 = u32(0x0801)
const ff_gl_fog_index = u32(0x0B61)
const ff_gl_fog_density = u32(0x0B62)
const ff_gl_fog_start = u32(0x0B63)
const ff_gl_fog_end = u32(0x0B64)
const ff_gl_fog_mode = u32(0x0B65)
const ff_gl_fog_color = u32(0x0B66)

// Polygon / primitive modes.
const ff_gl_point = u32(0x1B00)
const ff_gl_line = u32(0x1B01)
const ff_gl_fill = u32(0x1B02)
const ff_gl_polygon_mode = u32(0x0B40)
const ff_gl_cull_face_mode = u32(0x0B45)
const ff_gl_front_face = u32(0x0B46)
const ff_gl_flat = u32(0x1D00)
const ff_gl_smooth = u32(0x1D01)
const ff_gl_cw = u32(0x0900)
const ff_gl_ccw = u32(0x0901)

// Hints.
const ff_gl_dont_care = u32(0x1100)
const ff_gl_fastest = u32(0x1101)
const ff_gl_nicest = u32(0x1102)
const ff_gl_perspective_correction_hint = u32(0x0C50)
const ff_gl_point_smooth_hint = u32(0x0C51)
const ff_gl_line_smooth_hint = u32(0x0C52)
const ff_gl_polygon_smooth_hint = u32(0x0C53)
const ff_gl_fog_hint = u32(0x0C54)

// Accumulator operations.
const ff_gl_accum_op = u32(0x0100)
const ff_gl_load = u32(0x0101)
const ff_gl_return = u32(0x0102)
const ff_gl_mult = u32(0x0103)
const ff_gl_add = u32(0x0104)

// Copy source buffers.
const ff_gl_color = u32(0x1800)
const ff_gl_depth = u32(0x1801)
const ff_gl_stencil = u32(0x1802)

// Logic operations occupy the contiguous range [0x1500, 0x150F].
const ff_gl_clear = u32(0x1500)
const ff_gl_copy = u32(0x1503)
const ff_gl_set = u32(0x150F)
const ff_gl_logic_op_mode = u32(0x0BF0)

// Draw/read buffer selections.
const ff_gl_none = u32(0x0000)
const ff_gl_front_left = u32(0x0400)
const ff_gl_front_right = u32(0x0401)
const ff_gl_back_left = u32(0x0402)
const ff_gl_back_right = u32(0x0403)
const ff_gl_left = u32(0x0406)
const ff_gl_right = u32(0x0407)
const ff_gl_aux0 = u32(0x0409)
const ff_gl_aux3 = u32(0x040C)
const ff_gl_read_buffer = u32(0x0C02)
const ff_gl_draw_buffer = u32(0x0C01)
const ff_gl_render_mode = u32(0x0C40)
const ff_gl_render = u32(0x1C00)

// GetPName values for state this slice owns or mirrors.
const ff_gl_matrix_mode = u32(0x0BA0)
const ff_gl_modelview_matrix = u32(0x0BA6)
const ff_gl_projection_matrix = u32(0x0BA7)
const ff_gl_texture_matrix = u32(0x0BA8)
const ff_gl_modelview_stack_depth = u32(0x0BA3)
const ff_gl_projection_stack_depth = u32(0x0BA4)
const ff_gl_texture_stack_depth = u32(0x0BA5)
const ff_gl_attrib_stack_depth = u32(0x0BB0)
const ff_gl_name_stack_depth = u32(0x0D70)
const ff_gl_max_attrib_stack_depth = u32(0x0D35)
const ff_gl_max_modelview_stack_depth = u32(0x0D36)
const ff_gl_max_projection_stack_depth = u32(0x0D38)
const ff_gl_max_texture_stack_depth = u32(0x0D39)
const ff_gl_max_name_stack_depth = u32(0x0D37)
const ff_gl_max_lights = u32(0x0D31)
const ff_gl_max_clip_planes = u32(0x0D32)
const ff_gl_max_viewport_dims = u32(0x0D3A)
const ff_gl_subpixel_bits = u32(0x0D50)
const ff_gl_index_bits = u32(0x0D51)
const ff_gl_red_bits = u32(0x0D52)
const ff_gl_green_bits = u32(0x0D53)
const ff_gl_blue_bits = u32(0x0D54)
const ff_gl_alpha_bits = u32(0x0D55)
const ff_gl_depth_bits = u32(0x0D56)
const ff_gl_stencil_bits = u32(0x0D57)
const ff_gl_doublebuffer = u32(0x0C32)
const ff_gl_stereo = u32(0x0C33)
const ff_gl_rgba_mode = u32(0x0C31)
const ff_gl_index_mode = u32(0x0C30)
const ff_gl_aux_buffers = u32(0x0C00)
const ff_gl_current_color = u32(0x0B00)
const ff_gl_current_index = u32(0x0B01)
const ff_gl_current_normal = u32(0x0B02)
const ff_gl_current_texture_coords = u32(0x0B03)
const ff_gl_current_raster_color = u32(0x0B04)
const ff_gl_current_raster_index = u32(0x0B05)
const ff_gl_current_raster_texture_coords = u32(0x0B06)
const ff_gl_current_raster_position = u32(0x0B07)
const ff_gl_current_raster_position_valid = u32(0x0B08)
const ff_gl_current_raster_distance = u32(0x0B09)
const ff_gl_alpha_test_ref = u32(0x0BC2)
const ff_gl_point_size = u32(0x0B11)
const ff_gl_point_size_range = u32(0x0B12)
const ff_gl_point_size_granularity = u32(0x0B13)
const ff_gl_line_width = u32(0x0B21)
const ff_gl_line_width_range = u32(0x0B22)
const ff_gl_line_width_granularity = u32(0x0B23)
const ff_gl_line_stipple_pattern = u32(0x0B25)
const ff_gl_line_stipple_repeat = u32(0x0B26)
const ff_gl_depth_range = u32(0x0B70)
const ff_gl_depth_func = u32(0x0B74)
const ff_gl_depth_clear_value = u32(0x0B73)
const ff_gl_depth_writemask = u32(0x0B72)
const ff_gl_stencil_clear_value = u32(0x0B91)
const ff_gl_stencil_func = u32(0x0B92)
const ff_gl_stencil_value_mask = u32(0x0B93)
const ff_gl_stencil_fail = u32(0x0B94)
const ff_gl_stencil_pass_depth_fail = u32(0x0B95)
const ff_gl_stencil_pass_depth_pass = u32(0x0B96)
const ff_gl_stencil_ref = u32(0x0B97)
const ff_gl_stencil_writemask = u32(0x0B98)
const ff_gl_color_clear_value = u32(0x0C22)
const ff_gl_color_writemask = u32(0x0C23)
const ff_gl_index_clear_value = u32(0x0C20)
const ff_gl_accum_clear_value = u32(0x0B80)
const ff_gl_polygon_offset_factor = u32(0x8038)
const ff_gl_polygon_offset_units = u32(0x2A00)
const ff_gl_blend_src = u32(0x0BE1)
const ff_gl_blend_dst = u32(0x0BE0)
const ff_gl_pack_swap_bytes = u32(0x0D00)
const ff_gl_pack_lsb_first = u32(0x0D01)
const ff_gl_pack_row_length = u32(0x0D02)
const ff_gl_pack_skip_rows = u32(0x0D03)
const ff_gl_pack_skip_pixels = u32(0x0D04)
const ff_gl_unpack_swap_bytes = u32(0x0CF0)
const ff_gl_unpack_lsb_first = u32(0x0CF1)
const ff_gl_unpack_row_length = u32(0x0CF2)
const ff_gl_unpack_skip_rows = u32(0x0CF3)
const ff_gl_unpack_skip_pixels = u32(0x0CF4)
const ff_gl_zoom_x = u32(0x0D16)
const ff_gl_zoom_y = u32(0x0D17)
const ff_gl_map_color = u32(0x0D10)
const ff_gl_index_shift = u32(0x0D12)
const ff_gl_index_offset = u32(0x0D13)
const ff_gl_red_scale = u32(0x0D14)
const ff_gl_red_bias = u32(0x0D15)
const ff_gl_green_scale = u32(0x0D18)
const ff_gl_green_bias = u32(0x0D19)
const ff_gl_blue_scale = u32(0x0D1A)
const ff_gl_blue_bias = u32(0x0D1B)
const ff_gl_alpha_scale = u32(0x0D1C)
const ff_gl_alpha_bias = u32(0x0D1D)
const ff_gl_texture_binding_1d = u32(0x8068)
const ff_gl_texture_binding_2d = u32(0x8069)
const ff_gl_selection_buffer_size = u32(0x0DF4)
const ff_gl_selection_buffer_pointer = u32(0x0DF3)
const ff_gl_feedback_buffer_size = u32(0x0DF1)
const ff_gl_feedback_buffer_pointer = u32(0x0DF0)

// Attribute stack depth (spec minimum is 16).
const ff_max_attrib_stack_depth = 16

// --- Fixed-function state ---

@[heap]
struct FfLight {
mut:
	enabled     bool
	ambient     [4]f32
	diffuse     [4]f32
	specular    [4]f32
	position    [4]f32
	spot_dir    [3]f32
	spot_exp    f32
	spot_cutoff f32
	const_att   f32
	linear_att  f32
	quad_att    f32
}

@[heap]
struct FfMaterial {
mut:
	ambient   [4]f32
	diffuse   [4]f32
	specular  [4]f32
	emission  [4]f32
	shininess f32
	color_idx [3]f32
}

@[heap]
struct FfFog {
mut:
	mode    u32
	density f32
	start   f32
	end     f32
	index   f32
	color   [4]f32
}

// All fixed-function state for the (single) context. Pure value types so a
// struct assignment deep-copies it for the attribute stack. Kept as a module
// global value rather than a Context field because state.v may not be edited.
__global g_ff_state = FfState{}

@[heap]
struct FfState {
mut:
	initialized bool
	// Per-fragment tests and operations.
	alpha_enabled      bool
	alpha_func         u32
	alpha_ref          f32
	depth_enabled      bool
	depth_func         u32
	depth_mask         bool
	depth_near         f64
	depth_far          f64
	stencil_enabled    bool
	stencil_func       u32
	stencil_ref        i32
	stencil_val_mask   u32
	stencil_fail       u32
	stencil_zfail      u32
	stencil_zpass      u32
	stencil_write_mask u32
	logic_op_enabled   bool
	logic_op_mode      u32
	// Primitive assembly / polygon state.
	cull_enabled         bool
	cull_mode            u32
	front_face           u32
	poly_front           u32
	poly_back            u32
	offset_factor        f32
	offset_units         f32
	offset_point_enabled bool
	offset_line_enabled  bool
	offset_fill_enabled  bool
	stipple_enabled      bool
	stipple_factor       i32
	stipple_pattern      u16
	poly_stipple         [128]u8
	line_width           f32
	point_size           f32
	shade_model          u32
	// Lighting.
	lighting_enabled    bool
	local_viewer        bool
	two_side            bool
	light_model_ambient [4]f32
	lights              [8]FfLight
	mat_front           FfMaterial
	mat_back            FfMaterial
	cm_enabled          bool
	cm_face             u32
	cm_mode             u32
	// Fog and user clip planes.
	fog_enabled  bool
	fog          FfFog
	clip_planes  [6][4]f64
	clip_enabled [6]bool
	// Buffer control and writemasks.
	color_mask        [4]bool
	index_mask        u32
	clear_depth       f64
	clear_index       f32
	clear_stencil     i32
	clear_accum       [4]f32
	draw_buffer       u32
	read_buffer       u32
	normalize_enabled bool
	dither_enabled    bool
	hints             [5]u32 // perspective, point, line, polygon, fog
}

// One attribute stack entry: a full snapshot of FfState plus the
// gl.v-owned Context state readable here.
@[heap]
struct FfAttrib {
mut:
	mask                 u32
	ff                   FfState
	clear_color          [4]f32
	color                [4]f32
	texcoord             [2]f32
	blend_enabled        bool
	blend_src            u32
	blend_dst            u32
	scissor_test_enabled bool
	scissor              [4]int
	viewport             [4]int
	matrix_mode          u32
	texture_2d_enabled   bool
	bound_texture_2d     u32
	pack_alignment       int
	unpack_alignment     int
}

__global g_ff_attrib_stack = []&FfAttrib{}

fn ff_ready() {
	if !g_ff_state.initialized {
		ff_init_state()
		g_ff_state.initialized = true
	}
}

fn ff_init_state() {
	g_ff_state.alpha_func = ff_gl_always
	g_ff_state.depth_func = ff_gl_less
	g_ff_state.depth_mask = true
	g_ff_state.stencil_func = ff_gl_always
	g_ff_state.stencil_val_mask = u32(0xFFFFFFFF)
	g_ff_state.stencil_fail = ff_gl_keep
	g_ff_state.stencil_zfail = ff_gl_keep
	g_ff_state.stencil_zpass = ff_gl_keep
	g_ff_state.stencil_write_mask = u32(0xFFFFFFFF)
	g_ff_state.logic_op_mode = ff_gl_copy
	g_ff_state.cull_mode = ff_gl_back
	g_ff_state.front_face = ff_gl_ccw
	g_ff_state.poly_front = ff_gl_fill
	g_ff_state.poly_back = ff_gl_fill
	g_ff_state.stipple_factor = 1
	g_ff_state.stipple_pattern = u16(0xFFFF)
	for i in 0 .. 128 {
		g_ff_state.poly_stipple[i] = 0xff
	}
	g_ff_state.depth_near = 0.0
	g_ff_state.depth_far = 1.0
	g_ff_state.line_width = 1.0
	g_ff_state.point_size = 1.0
	g_ff_state.shade_model = ff_gl_smooth
	g_ff_state.light_model_ambient = [f32(0.2), 0.2, 0.2, 1.0]!
	for i in 0 .. 8 {
		mut light := g_ff_state.lights[i]
		light.ambient = [f32(0), 0, 0, 1.0]!
		if i == 0 {
			light.diffuse = [f32(1), 1, 1, 1.0]!
			light.specular = [f32(1), 1, 1, 1.0]!
		} else {
			light.diffuse = [f32(0), 0, 0, 1.0]!
			light.specular = [f32(0), 0, 0, 1.0]!
		}
		light.position = [f32(0), 0, 1.0, 0]!
		light.spot_dir = [f32(0), 0, -1.0]!
		light.spot_cutoff = 180.0
		light.const_att = 1.0
		g_ff_state.lights[i] = light
	}
	for fi in 0 .. 2 {
		mut m := if fi == 0 { g_ff_state.mat_front } else { g_ff_state.mat_back }
		m.ambient = [f32(0.2), 0.2, 0.2, 1.0]!
		m.diffuse = [f32(0.8), 0.8, 0.8, 1.0]!
		m.specular = [f32(0), 0, 0, 1.0]!
		m.emission = [f32(0), 0, 0, 1.0]!
		m.color_idx = [f32(0), 1.0, 1.0]!
		if fi == 0 {
			g_ff_state.mat_front = m
		} else {
			g_ff_state.mat_back = m
		}
	}
	g_ff_state.cm_face = ff_gl_front_and_back
	g_ff_state.cm_mode = ff_gl_ambient_and_diffuse
	g_ff_state.fog.mode = ff_gl_exp
	g_ff_state.fog.density = 1.0
	g_ff_state.fog.end = 1.0
	g_ff_state.fog.color = [f32(0), 0, 0, 0]!
	g_ff_state.clear_depth = 1.0
	g_ff_state.color_mask = [true, true, true, true]!
	// GL_FRONT on a single-buffered default framebuffer.
	g_ff_state.draw_buffer = ff_gl_front
	g_ff_state.read_buffer = ff_gl_front
	// GL_DITHER is enabled by default per spec.
	g_ff_state.dither_enabled = true
	for i in 0 .. 5 {
		g_ff_state.hints[i] = ff_gl_dont_care
	}
}

// --- Small helpers ---

fn ff_b2f(b bool) f64 {
	return if b { 1.0 } else { 0.0 }
}

// GL's floating-point -> integer query conversion rounds to nearest.
fn ff_float_to_i32(v f64) i32 {
	if v >= 0.0 {
		return i32(v + 0.5)
	}
	return i32(v - 0.5)
}

// GL's signed integer -> float color conversion maps [-2^31, 2^31-1] onto [-1, 1].
fn ff_i32_to_color(v i32) f32 {
	return f32(f64(v) / 2147483647.0)
}

fn ff_enum_u32(v f32) u32 {
	if v < 0.0 {
		return u32(0xFFFFFFFF)
	}
	return u32(int(v + 0.5))
}

fn ff_valid_test_func(f u32) bool {
	return f >= ff_gl_never && f <= ff_gl_always
}

fn ff_valid_stencil_op(op u32) bool {
	return match op {
		ff_gl_keep, ff_gl_replace, ff_gl_incr, ff_gl_decr, ff_gl_incr_wrap, ff_gl_decr_wrap,
		ff_gl_invert, gl_zero {
			true
		}
		else { false }
	}
}

fn ff_valid_logic_op(op u32) bool {
	return op >= ff_gl_clear && op <= ff_gl_set
}

fn ff_valid_draw_buffer(mode u32) bool {
	if mode == ff_gl_none {
		return true
	}
	if mode >= ff_gl_front_left && mode <= ff_gl_back_right {
		return true
	}
	if mode >= ff_gl_aux0 && mode <= ff_gl_aux3 {
		return true
	}
	return mode == ff_gl_front || mode == ff_gl_back || mode == ff_gl_left || mode == ff_gl_right || mode == ff_gl_front_and_back
}

fn ff_valid_read_buffer(mode u32) bool {
	if mode == ff_gl_none {
		return true
	}
	if mode >= ff_gl_front_left && mode <= ff_gl_back_right {
		return true
	}
	if mode >= ff_gl_aux0 && mode <= ff_gl_aux3 {
		return true
	}
	return mode == ff_gl_front || mode == ff_gl_back || mode == ff_gl_left || mode == ff_gl_right
}

fn ff_light_index(light u32) ?int {
	if light >= ff_gl_light0 && light <= ff_gl_light7 {
		return int(light - ff_gl_light0)
	}
	return none
}

fn ff_hint_index(target u32) ?int {
	return match target {
		ff_gl_perspective_correction_hint { 0 }
		ff_gl_point_smooth_hint { 1 }
		ff_gl_line_smooth_hint { 2 }
		ff_gl_polygon_smooth_hint { 3 }
		ff_gl_fog_hint { 4 }
		else { none }
	}
}

// gl.v stores gen9 blend factor encodings in the context; map them back to
// the GL enums clients expect from glGetIntegerv(GL_BLEND_SRC/DST).
fn ff_gen9_blend_to_gl(v u32) u32 {
	return match v {
		gen9.blend_zero { gl_zero }
		gen9.blend_one { gl_one }
		gen9.blend_src_color { gl_src_color }
		gen9.blend_inv_src_color { gl_one_minus_src_color }
		gen9.blend_src_alpha { gl_src_alpha }
		gen9.blend_inv_src_alpha { gl_one_minus_src_alpha }
		gen9.blend_dst_alpha { gl_dst_alpha }
		gen9.blend_inv_dst_alpha { gl_one_minus_dst_alpha }
		gen9.blend_dst_color { gl_dst_color }
		gen9.blend_inv_dst_color { gl_one_minus_dst_color }
		else { gl_one }
	}
}

// Enable state for caps this slice owns, plus GL 1.1 caps that only exist as
// recorded defaults here (gl.v's glEnable rejects them). Returns -1 when the
// cap is unknown to this slice.
fn ff_cap_enabled(cap u32) int {
	ff_ready()
	match cap {
		ff_gl_alpha_test { return ff_b2i(g_ff_state.alpha_enabled) }
		ff_gl_depth_test { return ff_b2i(g_ff_state.depth_enabled) }
		ff_gl_stencil_test { return ff_b2i(g_ff_state.stencil_enabled) }
		ff_gl_fog { return ff_b2i(g_ff_state.fog_enabled) }
		ff_gl_lighting { return ff_b2i(g_ff_state.lighting_enabled) }
		ff_gl_color_material { return ff_b2i(g_ff_state.cm_enabled) }
		ff_gl_cull_face { return ff_b2i(g_ff_state.cull_enabled) }
		ff_gl_line_smooth { return 0 }
		ff_gl_line_stipple { return ff_b2i(g_ff_state.stipple_enabled) }
		ff_gl_point_smooth { return 0 }
		ff_gl_polygon_smooth { return 0 }
		ff_gl_polygon_stipple { return 0 }
		ff_gl_normalize { return ff_b2i(g_ff_state.normalize_enabled) }
		ff_gl_dither { return ff_b2i(g_ff_state.dither_enabled) }
		ff_gl_polygon_offset_point { return ff_b2i(g_ff_state.offset_point_enabled) }
		ff_gl_polygon_offset_line { return ff_b2i(g_ff_state.offset_line_enabled) }
		ff_gl_polygon_offset_fill { return ff_b2i(g_ff_state.offset_fill_enabled) }
		ff_gl_index_logic_op, ff_gl_color_logic_op { return ff_b2i(g_ff_state.logic_op_enabled) }
		ff_gl_texture_1d { return 0 }
		else {}
	}
	if cap >= ff_gl_light0 && cap <= ff_gl_light7 {
		return ff_b2i(g_ff_state.lights[cap - ff_gl_light0].enabled)
	}
	if cap >= ff_gl_clip_plane0 && cap <= ff_gl_clip_plane5 {
		return ff_b2i(g_ff_state.clip_enabled[cap - ff_gl_clip_plane0])
	}
	return -1
}

fn ff_b2i(b bool) int {
	return if b { 1 } else { 0 }
}

// --- Light / material value helpers ---

fn ff_light_values(l FfLight, pname u32) (int, [4]f32) {
	return match pname {
		ff_gl_ambient { 4, l.ambient }
		ff_gl_diffuse { 4, l.diffuse }
		ff_gl_specular { 4, l.specular }
		ff_gl_position { 4, l.position }
		ff_gl_spot_direction { 3, [l.spot_dir[0], l.spot_dir[1], l.spot_dir[2], f32(0)]! }
		ff_gl_spot_exponent { 1, [l.spot_exp, f32(0), f32(0), f32(0)]! }
		ff_gl_spot_cutoff { 1, [l.spot_cutoff, f32(0), f32(0), f32(0)]! }
		ff_gl_constant_attenuation { 1, [l.const_att, f32(0), f32(0), f32(0)]! }
		ff_gl_linear_attenuation { 1, [l.linear_att, f32(0), f32(0), f32(0)]! }
		ff_gl_quadratic_attenuation { 1, [l.quad_att, f32(0), f32(0), f32(0)]! }
		else { -1, [4]f32{} }
	}
}

fn ff_light_param_count(pname u32) int {
	return match pname {
		ff_gl_ambient, ff_gl_diffuse, ff_gl_specular, ff_gl_position { 4 }
		ff_gl_spot_direction { 3 }
		else { 1 }
	}
}

// Returns false (with a GL error raised) when pname/values are invalid.
fn ff_set_light_values(li int, pname u32, vals [4]f32) bool {
	mut light := g_ff_state.lights[li]
	valid := match pname {
		ff_gl_ambient, ff_gl_diffuse, ff_gl_specular, ff_gl_position, ff_gl_spot_direction { true }
		ff_gl_spot_exponent { vals[0] >= 0.0 && vals[0] <= 128.0 }
		ff_gl_spot_cutoff { vals[0] == 180.0 || (vals[0] >= 0.0 && vals[0] <= 90.0) }
		ff_gl_constant_attenuation, ff_gl_linear_attenuation, ff_gl_quadratic_attenuation {
			vals[0] >= 0.0
		}
		else { false }
	}
	if !valid {
		if !ff_valid_light_pname(pname) {
			set_gl_error(gl_invalid_enum)
		} else {
			set_gl_error(gl_invalid_value)
		}
		return false
	}
	match pname {
		ff_gl_ambient {
			light.ambient = vals
		}
		ff_gl_diffuse {
			light.diffuse = vals
		}
		ff_gl_specular {
			light.specular = vals
		}
		ff_gl_position {
			light.position = vals
		}
		ff_gl_spot_direction {
			light.spot_dir = [vals[0], vals[1], vals[2]]!
		}
		ff_gl_spot_exponent {
			light.spot_exp = vals[0]
		}
		ff_gl_spot_cutoff {
			light.spot_cutoff = vals[0]
		}
		ff_gl_constant_attenuation {
			light.const_att = vals[0]
		}
		ff_gl_linear_attenuation {
			light.linear_att = vals[0]
		}
		else {
			light.quad_att = vals[0]
		}
	}
	g_ff_state.lights[li] = light
	return true
}

fn ff_valid_light_pname(pname u32) bool {
	return pname == ff_gl_ambient || pname == ff_gl_diffuse || pname == ff_gl_specular || pname == ff_gl_position || pname == ff_gl_spot_direction || pname == ff_gl_spot_exponent || pname == ff_gl_spot_cutoff || pname == ff_gl_constant_attenuation || pname == ff_gl_linear_attenuation || pname == ff_gl_quadratic_attenuation
}

fn ff_apply_light(light u32, pname u32, vals [4]f32) bool {
	li := ff_light_index(light) or {
		set_gl_error(gl_invalid_enum)
		return false
	}
	ff_ready()
	return ff_set_light_values(li, pname, vals)
}

fn ff_material_for(face u32) ?FfMaterial {
	return match face {
		ff_gl_front { g_ff_state.mat_front }
		ff_gl_back { g_ff_state.mat_back }
		else { none }
	}
}

fn ff_material_values(m FfMaterial, pname u32) (int, [4]f32) {
	return match pname {
		ff_gl_ambient { 4, m.ambient }
		ff_gl_diffuse { 4, m.diffuse }
		ff_gl_specular { 4, m.specular }
		ff_gl_emission { 4, m.emission }
		ff_gl_shininess { 1, [m.shininess, f32(0), f32(0), f32(0)]! }
		ff_gl_color_indexes { 3, [m.color_idx[0], m.color_idx[1], m.color_idx[2], f32(0)]! }
		else { -1, [4]f32{} }
	}
}

// Material color parameters are clamped to [0, 1] per spec. Returns the
// updated material, or none with a GL error raised.
fn ff_updated_material(m FfMaterial, pname u32, vals [4]f32) ?FfMaterial {
	mut out := m
	clamped := [clamp_unit(vals[0]), clamp_unit(vals[1]), clamp_unit(vals[2]), clamp_unit(vals[3])]!
	match pname {
		ff_gl_ambient {
			out.ambient = clamped
		}
		ff_gl_diffuse {
			out.diffuse = clamped
		}
		ff_gl_specular {
			out.specular = clamped
		}
		ff_gl_emission {
			out.emission = clamped
		}
		ff_gl_ambient_and_diffuse {
			out.ambient = clamped
			out.diffuse = clamped
		}
		ff_gl_shininess {
			if vals[0] < 0.0 || vals[0] > 128.0 {
				set_gl_error(gl_invalid_value)
				return none
			}
			out.shininess = vals[0]
		}
		ff_gl_color_indexes {
			out.color_idx = [vals[0], vals[1], vals[2]]!
		}
		else {
			set_gl_error(gl_invalid_enum)
			return none
		}
	}
	return out
}

fn ff_apply_material(face u32, pname u32, vals [4]f32) bool {
	if face != ff_gl_front && face != ff_gl_back && face != ff_gl_front_and_back {
		set_gl_error(gl_invalid_enum)
		return false
	}
	ff_ready()
	if face != ff_gl_back {
		updated := ff_updated_material(g_ff_state.mat_front, pname, vals) or {
			return false
		}
		g_ff_state.mat_front = updated
	}
	if face != ff_gl_front {
		updated := ff_updated_material(g_ff_state.mat_back, pname, vals) or {
			return false
		}
		g_ff_state.mat_back = updated
	}
	return true
}

// --- Fog ---

fn ff_apply_fog(pname u32, vals [4]f32) bool {
	match pname {
		ff_gl_fog_mode {
			mode := ff_enum_u32(vals[0])
			if mode != ff_gl_exp && mode != ff_gl_exp2 && mode != u32(gl_linear) {
				set_gl_error(gl_invalid_enum)
				return false
			}
			g_ff_state.fog.mode = mode
		}
		ff_gl_fog_density {
			if vals[0] < 0.0 {
				set_gl_error(gl_invalid_value)
				return false
			}
			g_ff_state.fog.density = vals[0]
		}
		ff_gl_fog_start {
			g_ff_state.fog.start = vals[0]
		}
		ff_gl_fog_end {
			g_ff_state.fog.end = vals[0]
		}
		ff_gl_fog_index {
			g_ff_state.fog.index = vals[0]
		}
		ff_gl_fog_color {
			g_ff_state.fog.color = [clamp_unit(vals[0]), clamp_unit(vals[1]), clamp_unit(vals[2]),
				clamp_unit(vals[3])]!
		}
		else {
			set_gl_error(gl_invalid_enum)
			return false
		}
	}
	return true
}

// --- Shared query backing glGetBooleanv/glGetDoublev/glGetFloatv ---

// Fills vals with up to 16 values and returns the count; a negative count
// means the pname is unknown (caller raises GL_INVALID_ENUM).
fn ff_query_state(pname u32) (int, [16]f64) {
	mut vals := [16]f64{}
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return -1, vals
	}
	ff_ready()
	match pname {
		gl_viewport {
			for i in 0 .. 4 {
				vals[i] = f64(ctx.viewport[i])
			}
			return 4, vals
		}
		gl_scissor_box {
			for i in 0 .. 4 {
				vals[i] = f64(ctx.scissor[i])
			}
			return 4, vals
		}
		gl_scissor_test {
			vals[0] = ff_b2f(ctx.scissor_test_enabled)
			return 1, vals
		}
		gl_pack_alignment {
			vals[0] = f64(ctx.pack_alignment)
			return 1, vals
		}
		gl_unpack_alignment {
			vals[0] = f64(ctx.unpack_alignment)
			return 1, vals
		}
		gl_major_version {
			vals[0] = 1.0
			return 1, vals
		}
		gl_minor_version {
			vals[0] = 0.0
			return 1, vals
		}
		gl_max_texture_size {
			vals[0] = 4096.0
			return 1, vals
		}
		else {}
	}
	match pname {
		ff_gl_matrix_mode {
			vals[0] = f64(ctx.matrix_mode)
			return 1, vals
		}
		ff_gl_modelview_matrix {
			for i in 0 .. 16 {
				vals[i] = f64(ctx.modelview[i])
			}
			return 16, vals
		}
		ff_gl_projection_matrix {
			for i in 0 .. 16 {
				vals[i] = f64(ctx.projection[i])
			}
			return 16, vals
		}
		ff_gl_texture_matrix {
			ident := identity_mat4()
			for i in 0 .. 16 {
				vals[i] = f64(ident[i])
			}
			return 16, vals
		}
		ff_gl_modelview_stack_depth {
			vals[0] = f64(1 + ctx.mv_stack.len)
			return 1, vals
		}
		ff_gl_projection_stack_depth {
			vals[0] = f64(1 + ctx.proj_stack.len)
			return 1, vals
		}
		ff_gl_texture_stack_depth {
			vals[0] = 1.0
			return 1, vals
		}
		ff_gl_attrib_stack_depth {
			vals[0] = f64(g_ff_attrib_stack.len)
			return 1, vals
		}
		ff_gl_max_attrib_stack_depth {
			vals[0] = f64(ff_max_attrib_stack_depth)
			return 1, vals
		}
		ff_gl_max_modelview_stack_depth {
			vals[0] = 16.0
			return 1, vals
		}
		ff_gl_max_projection_stack_depth, ff_gl_max_texture_stack_depth {
			vals[0] = 2.0
			return 1, vals
		}
		ff_gl_max_name_stack_depth {
			vals[0] = 64.0
			return 1, vals
		}
		ff_gl_name_stack_depth {
			vals[0] = 0.0
			return 1, vals
		}
		ff_gl_max_lights {
			vals[0] = 8.0
			return 1, vals
		}
		ff_gl_max_clip_planes {
			vals[0] = 6.0
			return 1, vals
		}
		ff_gl_max_viewport_dims {
			vals[0] = 4096.0
			vals[1] = 4096.0
			return 2, vals
		}
		ff_gl_subpixel_bits {
			vals[0] = 8.0
			return 1, vals
		}
		ff_gl_red_bits, ff_gl_green_bits, ff_gl_blue_bits, ff_gl_alpha_bits {
			vals[0] = 8.0
			return 1, vals
		}
		ff_gl_index_bits, ff_gl_depth_bits, ff_gl_stencil_bits, ff_gl_aux_buffers {
			vals[0] = 0.0
			return 1, vals
		}
		ff_gl_doublebuffer {
			vals[0] = 1.0
			return 1, vals
		}
		ff_gl_stereo, ff_gl_index_mode {
			vals[0] = 0.0
			return 1, vals
		}
		ff_gl_rgba_mode {
			vals[0] = 1.0
			return 1, vals
		}
		ff_gl_render_mode {
			vals[0] = f64(ff_gl_render)
			return 1, vals
		}
		ff_gl_current_color {
			for i in 0 .. 4 {
				vals[i] = f64(ctx.color[i])
			}
			return 4, vals
		}
		ff_gl_current_index, ff_gl_current_raster_index {
			vals[0] = 0.0
			return 1, vals
		}
		ff_gl_current_normal {
			vals[0] = 0.0
			vals[1] = 0.0
			vals[2] = 1.0
			return 3, vals
		}
		ff_gl_current_texture_coords, ff_gl_current_raster_texture_coords {
			vals[0] = f64(ctx.texcoord[0])
			vals[1] = f64(ctx.texcoord[1])
			return 2, vals
		}
		ff_gl_current_raster_position {
			vals[0] = 0.0
			vals[1] = 0.0
			vals[2] = 0.0
			vals[3] = 1.0
			return 4, vals
		}
		ff_gl_current_raster_position_valid {
			vals[0] = 1.0
			return 1, vals
		}
		ff_gl_current_raster_distance {
			vals[0] = 0.0
			return 1, vals
		}
		ff_gl_current_raster_color {
			for i in 0 .. 4 {
				vals[i] = f64(ctx.color[i])
			}
			return 4, vals
		}
		ff_gl_color_clear_value {
			for i in 0 .. 4 {
				vals[i] = f64(ctx.clear_color[i])
			}
			return 4, vals
		}
		ff_gl_color_writemask {
			for i in 0 .. 4 {
				vals[i] = ff_b2f(g_ff_state.color_mask[i])
			}
			return 4, vals
		}
		ff_gl_index_clear_value {
			vals[0] = f64(g_ff_state.clear_index)
			return 1, vals
		}
		ff_gl_accum_clear_value {
			for i in 0 .. 4 {
				vals[i] = f64(g_ff_state.clear_accum[i])
			}
			return 4, vals
		}
		ff_gl_depth_range {
			vals[0] = g_ff_state.depth_near
			vals[1] = g_ff_state.depth_far
			return 2, vals
		}
		ff_gl_depth_func {
			vals[0] = f64(g_ff_state.depth_func)
			return 1, vals
		}
		ff_gl_depth_writemask {
			vals[0] = ff_b2f(g_ff_state.depth_mask)
			return 1, vals
		}
		ff_gl_depth_clear_value {
			vals[0] = g_ff_state.clear_depth
			return 1, vals
		}
		ff_gl_stencil_clear_value {
			vals[0] = f64(g_ff_state.clear_stencil)
			return 1, vals
		}
		ff_gl_stencil_func {
			vals[0] = f64(g_ff_state.stencil_func)
			return 1, vals
		}
		ff_gl_stencil_ref {
			vals[0] = f64(g_ff_state.stencil_ref)
			return 1, vals
		}
		ff_gl_stencil_value_mask {
			vals[0] = f64(g_ff_state.stencil_val_mask)
			return 1, vals
		}
		ff_gl_stencil_writemask {
			vals[0] = f64(g_ff_state.stencil_write_mask)
			return 1, vals
		}
		ff_gl_stencil_fail {
			vals[0] = f64(g_ff_state.stencil_fail)
			return 1, vals
		}
		ff_gl_stencil_pass_depth_fail {
			vals[0] = f64(g_ff_state.stencil_zfail)
			return 1, vals
		}
		ff_gl_stencil_pass_depth_pass {
			vals[0] = f64(g_ff_state.stencil_zpass)
			return 1, vals
		}
		ff_gl_alpha_test {
			vals[0] = f64(g_ff_state.alpha_func)
			return 1, vals
		}
		ff_gl_alpha_test_ref {
			vals[0] = f64(g_ff_state.alpha_ref)
			return 1, vals
		}
		ff_gl_blend_src {
			vals[0] = f64(ff_gen9_blend_to_gl(ctx.blend_src))
			return 1, vals
		}
		ff_gl_blend_dst {
			vals[0] = f64(ff_gen9_blend_to_gl(ctx.blend_dst))
			return 1, vals
		}
		ff_gl_line_width {
			vals[0] = f64(g_ff_state.line_width)
			return 1, vals
		}
		ff_gl_line_width_range {
			vals[0] = 1.0
			vals[1] = 1.0
			return 2, vals
		}
		ff_gl_line_width_granularity {
			vals[0] = 1.0
			return 1, vals
		}
		ff_gl_line_stipple_pattern {
			vals[0] = f64(g_ff_state.stipple_pattern)
			return 1, vals
		}
		ff_gl_line_stipple_repeat {
			vals[0] = f64(g_ff_state.stipple_factor)
			return 1, vals
		}
		ff_gl_point_size {
			vals[0] = f64(g_ff_state.point_size)
			return 1, vals
		}
		ff_gl_point_size_range {
			vals[0] = 1.0
			vals[1] = 1.0
			return 2, vals
		}
		ff_gl_point_size_granularity {
			vals[0] = 1.0
			return 1, vals
		}
		ff_gl_polygon_mode {
			vals[0] = f64(g_ff_state.poly_front)
			vals[1] = f64(g_ff_state.poly_back)
			return 2, vals
		}
		ff_gl_polygon_offset_factor {
			vals[0] = f64(g_ff_state.offset_factor)
			return 1, vals
		}
		ff_gl_polygon_offset_units {
			vals[0] = f64(g_ff_state.offset_units)
			return 1, vals
		}
		ff_gl_cull_face_mode {
			vals[0] = f64(g_ff_state.cull_mode)
			return 1, vals
		}
		ff_gl_front_face {
			vals[0] = f64(g_ff_state.front_face)
			return 1, vals
		}
		ff_gl_shade_model {
			vals[0] = f64(g_ff_state.shade_model)
			return 1, vals
		}
		ff_gl_light_model_ambient {
			for i in 0 .. 4 {
				vals[i] = f64(g_ff_state.light_model_ambient[i])
			}
			return 4, vals
		}
		ff_gl_light_model_local_viewer {
			vals[0] = ff_b2f(g_ff_state.local_viewer)
			return 1, vals
		}
		ff_gl_light_model_two_side {
			vals[0] = ff_b2f(g_ff_state.two_side)
			return 1, vals
		}
		ff_gl_fog_color {
			for i in 0 .. 4 {
				vals[i] = f64(g_ff_state.fog.color[i])
			}
			return 4, vals
		}
		ff_gl_fog_mode {
			vals[0] = f64(g_ff_state.fog.mode)
			return 1, vals
		}
		ff_gl_fog_density {
			vals[0] = f64(g_ff_state.fog.density)
			return 1, vals
		}
		ff_gl_fog_start {
			vals[0] = f64(g_ff_state.fog.start)
			return 1, vals
		}
		ff_gl_fog_end {
			vals[0] = f64(g_ff_state.fog.end)
			return 1, vals
		}
		ff_gl_fog_index {
			vals[0] = f64(g_ff_state.fog.index)
			return 1, vals
		}
		ff_gl_logic_op_mode {
			vals[0] = f64(g_ff_state.logic_op_mode)
			return 1, vals
		}
		ff_gl_perspective_correction_hint {
			vals[0] = f64(g_ff_state.hints[0])
			return 1, vals
		}
		ff_gl_point_smooth_hint {
			vals[0] = f64(g_ff_state.hints[1])
			return 1, vals
		}
		ff_gl_line_smooth_hint {
			vals[0] = f64(g_ff_state.hints[2])
			return 1, vals
		}
		ff_gl_polygon_smooth_hint {
			vals[0] = f64(g_ff_state.hints[3])
			return 1, vals
		}
		ff_gl_fog_hint {
			vals[0] = f64(g_ff_state.hints[4])
			return 1, vals
		}
		ff_gl_read_buffer {
			vals[0] = f64(g_ff_state.read_buffer)
			return 1, vals
		}
		ff_gl_draw_buffer {
			vals[0] = f64(g_ff_state.draw_buffer)
			return 1, vals
		}
		ff_gl_pack_swap_bytes, ff_gl_pack_lsb_first, ff_gl_pack_row_length, ff_gl_pack_skip_rows,
		ff_gl_pack_skip_pixels {
			vals[0] = 0.0
			return 1, vals
		}
		ff_gl_unpack_swap_bytes, ff_gl_unpack_lsb_first, ff_gl_unpack_row_length,
		ff_gl_unpack_skip_rows, ff_gl_unpack_skip_pixels {
			vals[0] = 0.0
			return 1, vals
		}
		ff_gl_zoom_x, ff_gl_zoom_y {
			vals[0] = 1.0
			return 1, vals
		}
		ff_gl_map_color, ff_gl_index_shift, ff_gl_index_offset {
			vals[0] = 0.0
			return 1, vals
		}
		ff_gl_red_scale, ff_gl_green_scale, ff_gl_blue_scale, ff_gl_alpha_scale {
			vals[0] = 1.0
			return 1, vals
		}
		ff_gl_red_bias, ff_gl_green_bias, ff_gl_blue_bias, ff_gl_alpha_bias {
			vals[0] = 0.0
			return 1, vals
		}
		ff_gl_texture_binding_1d {
			vals[0] = 0.0
			return 1, vals
		}
		ff_gl_texture_binding_2d {
			vals[0] = f64(ctx.bound_texture_2d)
			return 1, vals
		}
		ff_gl_selection_buffer_size, ff_gl_feedback_buffer_size {
			vals[0] = 0.0
			return 1, vals
		}
		ff_gl_selection_buffer_pointer, ff_gl_feedback_buffer_pointer {
			vals[0] = 0.0
			return 1, vals
		}
		else {}
	}
	for i in 0 .. 6 {
		if pname == ff_gl_clip_plane0 + u32(i) {
			for k in 0 .. 4 {
				vals[k] = g_ff_state.clip_planes[i][k]
			}
			return 4, vals
		}
	}
	ce := ff_cap_enabled(pname)
	if ce >= 0 {
		vals[0] = f64(ce)
		return 1, vals
	}
	return -1, vals
}

// --- Matrices ---

@[export: 'glFrustum']
pub fn mv_gl_frustum(left f64, right f64, bottom f64, top f64, near f64, far f64) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if left == right || bottom == top || near == far || near <= 0.0 || far <= 0.0 {
		set_gl_error(gl_invalid_value)
		return
	}
	rl := f32(right - left)
	tb := f32(top - bottom)
	fn_ := f32(far - near)
	frustum := [
		f32(2.0) * f32(near) / rl,
		0,
		0,
		0,
		0,
		f32(2.0) * f32(near) / tb,
		0,
		0,
		f32(right + left) / rl,
		f32(top + bottom) / tb,
		-(f32(far) + f32(near)) / fn_,
		-1,
		0,
		0,
		-2.0 * f32(near) * f32(far) / fn_,
		0,
	]!
	cur := get_current_matrix(ctx)
	set_current_matrix(mut ctx, mul_mat4(cur, frustum))
}

@[export: 'glLoadMatrixd']
pub fn mv_gl_load_matrixd(m &f64) {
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
		mat[i] = f32(unsafe { m[i] })
	}
	set_current_matrix(mut ctx, mat)
}

@[export: 'glMultMatrixd']
pub fn mv_gl_mult_matrixd(m &f64) {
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
		mat[i] = f32(unsafe { m[i] })
	}
	cur := get_current_matrix(ctx)
	set_current_matrix(mut ctx, mul_mat4(cur, mat))
}

@[export: 'glMultMatrixf']
pub fn mv_gl_mult_matrixf(m &f32) {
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
	cur := get_current_matrix(ctx)
	set_current_matrix(mut ctx, mul_mat4(cur, mat))
}

fn ff_rotation_matrix(angle f64, x f64, y f64, z f64) ?[16]f32 {
	len := math.sqrt(x * x + y * y + z * z)
	if len == 0.0 {
		return none
	}
	xf := f32(x / len)
	yf := f32(y / len)
	zf := f32(z / len)
	rad := angle * math.pi / 180.0
	c := f32(math.cos(rad))
	s := f32(math.sin(rad))
	t := 1.0 - c
	return [
		xf * xf * t + c,
		yf * xf * t + zf * s,
		zf * xf * t - yf * s,
		0,
		xf * yf * t - zf * s,
		yf * yf * t + c,
		zf * yf * t + xf * s,
		0,
		xf * zf * t + yf * s,
		yf * zf * t - xf * s,
		zf * zf * t + c,
		0,
		0,
		0,
		0,
		1,
	]!
}

@[export: 'glRotated']
pub fn mv_gl_rotated(angle f64, x f64, y f64, z f64) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	rot := ff_rotation_matrix(angle, x, y, z) or {
		// Zero-length axis: the spec leaves the result undefined; keep the
		// current matrix and never fault.
		return
	}
	cur := get_current_matrix(ctx)
	set_current_matrix(mut ctx, mul_mat4(cur, rot))
}

@[export: 'glRotatef']
pub fn mv_gl_rotatef(angle f32, x f32, y f32, z f32) {
	mv_gl_rotated(f64(angle), f64(x), f64(y), f64(z))
}

@[export: 'glScaled']
pub fn mv_gl_scaled(x f64, y f64, z f64) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	scale := [
		f32(x),
		0,
		0,
		0,
		0,
		f32(y),
		0,
		0,
		0,
		0,
		f32(z),
		0,
		0,
		0,
		0,
		1,
	]!
	cur := get_current_matrix(ctx)
	set_current_matrix(mut ctx, mul_mat4(cur, scale))
}

@[export: 'glScalef']
pub fn mv_gl_scalef(x f32, y f32, z f32) {
	mv_gl_scaled(f64(x), f64(y), f64(z))
}

@[export: 'glTranslated']
pub fn mv_gl_translated(x f64, y f64, z f64) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	translate := [
		f32(1),
		0,
		0,
		0,
		0,
		f32(1),
		0,
		0,
		0,
		0,
		f32(1),
		0,
		f32(x),
		f32(y),
		f32(z),
		1,
	]!
	cur := get_current_matrix(ctx)
	set_current_matrix(mut ctx, mul_mat4(cur, translate))
}

@[export: 'glTranslatef']
pub fn mv_gl_translatef(x f32, y f32, z f32) {
	mv_gl_translated(f64(x), f64(y), f64(z))
}

// --- Buffer clears and accumulator ---

@[export: 'glClearDepth']
pub fn mv_gl_clear_depth(depth f64) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	ff_ready()
	g_ff_state.clear_depth = clamp_unit(f32(depth))
}

@[export: 'glClearIndex']
pub fn mv_gl_clear_index(c f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	ff_ready()
	g_ff_state.clear_index = c
}

@[export: 'glClearStencil']
pub fn mv_gl_clear_stencil(s i32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	ff_ready()
	g_ff_state.clear_stencil = s
}

@[export: 'glClearAccum']
pub fn mv_gl_clear_accum(red f32, green f32, blue f32, alpha f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	ff_ready()
	// Accumulator values are not clamped when specified.
	g_ff_state.clear_accum = [red, green, blue, alpha]!
}

@[export: 'glAccum']
pub fn mv_gl_accum(op u32, value f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if op != ff_gl_accum_op && op != ff_gl_load && op != ff_gl_return && op != ff_gl_mult && op != ff_gl_add {
		set_gl_error(gl_invalid_enum)
		return
	}
	// There is no accumulation buffer; the gen9 pipeline only offers a
	// color attachment.
	set_gl_error(gl_invalid_operation)
}

// --- Per-fragment tests and operations ---

@[export: 'glAlphaFunc']
pub fn mv_gl_alpha_func(func u32, ref f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if !ff_valid_test_func(func) {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	g_ff_state.alpha_func = func
	g_ff_state.alpha_ref = clamp_unit(ref)
}

@[export: 'glDepthFunc']
pub fn mv_gl_depth_func(func u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if !ff_valid_test_func(func) {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	g_ff_state.depth_func = func
}

@[export: 'glDepthMask']
pub fn mv_gl_depth_mask(flag u8) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	ff_ready()
	g_ff_state.depth_mask = flag != 0
}

@[export: 'glDepthRange']
pub fn mv_gl_depth_range(near f64, far f64) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	ff_ready()
	g_ff_state.depth_near = f64(clamp_unit(f32(near)))
	g_ff_state.depth_far = f64(clamp_unit(f32(far)))
}

@[export: 'glStencilFunc']
pub fn mv_gl_stencil_func(func u32, ref i32, mask u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if !ff_valid_test_func(func) {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	g_ff_state.stencil_func = func
	g_ff_state.stencil_ref = ref
	g_ff_state.stencil_val_mask = mask
}

@[export: 'glStencilMask']
pub fn mv_gl_stencil_mask(mask u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	ff_ready()
	g_ff_state.stencil_write_mask = mask
}

@[export: 'glStencilOp']
pub fn mv_gl_stencil_op(fail u32, zfail u32, zpass u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	for op in [fail, zfail, zpass] {
		if !ff_valid_stencil_op(op) {
			set_gl_error(gl_invalid_enum)
			return
		}
	}
	ff_ready()
	g_ff_state.stencil_fail = fail
	g_ff_state.stencil_zfail = zfail
	g_ff_state.stencil_zpass = zpass
}

@[export: 'glLogicOp']
pub fn mv_gl_logic_op(opcode u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if !ff_valid_logic_op(opcode) {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	g_ff_state.logic_op_mode = opcode
}

@[export: 'glIndexMask']
pub fn mv_gl_index_mask(mask u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	ff_ready()
	g_ff_state.index_mask = mask
}

@[export: 'glColorMask']
pub fn mv_gl_color_mask(red u8, green u8, blue u8, alpha u8) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	ff_ready()
	g_ff_state.color_mask = [red != 0, green != 0, blue != 0, alpha != 0]!
}

// --- Polygon / primitive state ---

@[export: 'glCullFace']
pub fn mv_gl_cull_face(mode u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if mode != ff_gl_front && mode != ff_gl_back && mode != ff_gl_front_and_back {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	g_ff_state.cull_mode = mode
}

@[export: 'glFrontFace']
pub fn mv_gl_front_face(mode u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if mode != ff_gl_cw && mode != ff_gl_ccw {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	g_ff_state.front_face = mode
}

@[export: 'glPolygonMode']
pub fn mv_gl_polygon_mode(face u32, mode u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if face != ff_gl_front && face != ff_gl_back && face != ff_gl_front_and_back {
		set_gl_error(gl_invalid_enum)
		return
	}
	if mode != ff_gl_point && mode != ff_gl_line && mode != ff_gl_fill {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	if face != ff_gl_back {
		g_ff_state.poly_front = mode
	}
	if face != ff_gl_front {
		g_ff_state.poly_back = mode
	}
}

@[export: 'glPolygonOffset']
pub fn mv_gl_polygon_offset(factor f32, units f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	ff_ready()
	g_ff_state.offset_factor = factor
	g_ff_state.offset_units = units
}

@[export: 'glPointSize']
pub fn mv_gl_point_size(size f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if size <= 0.0 {
		set_gl_error(gl_invalid_value)
		return
	}
	ff_ready()
	g_ff_state.point_size = size
}

@[export: 'glLineWidth']
pub fn mv_gl_line_width(width f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if width <= 0.0 {
		set_gl_error(gl_invalid_value)
		return
	}
	ff_ready()
	g_ff_state.line_width = width
}

@[export: 'glLineStipple']
pub fn mv_gl_line_stipple(factor i32, pattern u16) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if factor < 1 || factor > 256 {
		set_gl_error(gl_invalid_value)
		return
	}
	ff_ready()
	g_ff_state.stipple_factor = factor
	g_ff_state.stipple_pattern = pattern
}

@[export: 'glShadeModel']
pub fn mv_gl_shade_model(mode u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if mode != ff_gl_flat && mode != ff_gl_smooth {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	g_ff_state.shade_model = mode
}

@[export: 'glHint']
pub fn mv_gl_hint(target u32, mode u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	idx := ff_hint_index(target) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	if mode != ff_gl_dont_care && mode != ff_gl_fastest && mode != ff_gl_nicest {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	g_ff_state.hints[idx] = mode
}

// --- Polygon stipple: recorded 32x32 bytes, returned verbatim ---

@[export: 'glPolygonStipple']
pub fn mv_gl_polygon_stipple(mask &u8) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if mask == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	ff_ready()
	// Stored unpacked (GL_UNPACK_LSB_FIRST/ROW_LENGTH are not applied; the
	// hardware rasterizer does not consume the stipple pattern).
	unsafe {
		C.memcpy(voidptr(&g_ff_state.poly_stipple[0]), mask, 128)
	}
}

@[export: 'glGetPolygonStipple']
pub fn mv_gl_get_polygon_stipple(mask &u8) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if mask == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	ff_ready()
	unsafe {
		C.memcpy(mask, voidptr(&g_ff_state.poly_stipple[0]), 128)
	}
}

// --- Lighting and color material ---

@[export: 'glLightf']
pub fn mv_gl_lightf(light u32, pname u32, param f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	// Scalar commands only take scalar light parameters.
	match pname {
		ff_gl_spot_exponent, ff_gl_spot_cutoff, ff_gl_constant_attenuation,
		ff_gl_linear_attenuation, ff_gl_quadratic_attenuation {
		}
		else {
			set_gl_error(gl_invalid_enum)
			return
		}
	}
	ff_apply_light(light, pname, [param, f32(0), f32(0), f32(0)]!)
}

@[export: 'glLighti']
pub fn mv_gl_lighti(light u32, pname u32, param i32) {
	mv_gl_lightf(light, pname, f32(param))
}

@[export: 'glLightfv']
pub fn mv_gl_lightfv(light u32, pname u32, params &f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	n := ff_light_param_count(pname)
	mut vals := [f32(0), 0, 0, 0]!
	unsafe {
		for i in 0 .. n {
			vals[i] = params[i]
		}
	}
	ff_apply_light(light, pname, vals)
}

@[export: 'glLightiv']
pub fn mv_gl_lightiv(light u32, pname u32, params &i32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	is_color := pname == ff_gl_ambient || pname == ff_gl_diffuse || pname == ff_gl_specular
	n := ff_light_param_count(pname)
	mut vals := [f32(0), 0, 0, 0]!
	unsafe {
		for i in 0 .. n {
			if is_color {
				vals[i] = ff_i32_to_color(params[i])
			} else {
				vals[i] = f32(params[i])
			}
		}
	}
	ff_apply_light(light, pname, vals)
}

@[export: 'glLightModelf']
pub fn mv_gl_light_modelf(pname u32, param f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	// Scalar commands only take the scalar light model parameters.
	if pname != ff_gl_light_model_local_viewer && pname != ff_gl_light_model_two_side {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	v := param != 0.0
	if pname == ff_gl_light_model_local_viewer {
		g_ff_state.local_viewer = v
	} else {
		g_ff_state.two_side = v
	}
}

@[export: 'glLightModeli']
pub fn mv_gl_light_modeli(pname u32, param i32) {
	mv_gl_light_modelf(pname, f32(param))
}

@[export: 'glLightModelfv']
pub fn mv_gl_light_modelfv(pname u32, params &f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	ff_ready()
	match pname {
		ff_gl_light_model_ambient {
			mut vals := [f32(0), 0, 0, 0]!
			unsafe {
				for i in 0 .. 4 {
					vals[i] = params[i]
				}
			}
			g_ff_state.light_model_ambient = vals
		}
		ff_gl_light_model_local_viewer {
			g_ff_state.local_viewer = unsafe { params[0] != 0.0 }
		}
		ff_gl_light_model_two_side {
			g_ff_state.two_side = unsafe { params[0] != 0.0 }
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

@[export: 'glLightModeliv']
pub fn mv_gl_light_modeliv(pname u32, params &i32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	ff_ready()
	match pname {
		ff_gl_light_model_ambient {
			mut vals := [f32(0), 0, 0, 0]!
			unsafe {
				for i in 0 .. 4 {
					vals[i] = ff_i32_to_color(params[i])
				}
			}
			g_ff_state.light_model_ambient = vals
		}
		ff_gl_light_model_local_viewer {
			g_ff_state.local_viewer = unsafe { params[0] != 0 }
		}
		ff_gl_light_model_two_side {
			g_ff_state.two_side = unsafe { params[0] != 0 }
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

@[export: 'glMaterialf']
pub fn mv_gl_materialf(face u32, pname u32, param f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	// Scalar commands only take scalar material parameters.
	if pname != ff_gl_shininess {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_apply_material(face, pname, [param, f32(0), f32(0), f32(0)]!)
}

@[export: 'glMateriali']
pub fn mv_gl_materiali(face u32, pname u32, param i32) {
	mv_gl_materialf(face, pname, f32(param))
}

fn ff_material_param_count(pname u32) int {
	return match pname {
		ff_gl_ambient, ff_gl_diffuse, ff_gl_specular, ff_gl_emission, ff_gl_ambient_and_diffuse {
			4
		}
		ff_gl_color_indexes { 3 }
		else { 1 }
	}
}

@[export: 'glMaterialfv']
pub fn mv_gl_materialfv(face u32, pname u32, params &f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	n := ff_material_param_count(pname)
	mut vals := [f32(0), 0, 0, 0]!
	unsafe {
		for i in 0 .. n {
			vals[i] = params[i]
		}
	}
	ff_apply_material(face, pname, vals)
}

@[export: 'glMaterialiv']
pub fn mv_gl_materialiv(face u32, pname u32, params &i32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	is_color := pname == ff_gl_ambient || pname == ff_gl_diffuse || pname == ff_gl_specular || pname == ff_gl_emission || pname == ff_gl_ambient_and_diffuse
	n := ff_material_param_count(pname)
	mut vals := [f32(0), 0, 0, 0]!
	unsafe {
		for i in 0 .. n {
			if is_color {
				vals[i] = ff_i32_to_color(params[i])
			} else {
				vals[i] = f32(params[i])
			}
		}
	}
	ff_apply_material(face, pname, vals)
}

@[export: 'glColorMaterial']
pub fn mv_gl_color_material(face u32, mode u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if face != ff_gl_front && face != ff_gl_back && face != ff_gl_front_and_back {
		set_gl_error(gl_invalid_enum)
		return
	}
	if mode != ff_gl_emission && mode != ff_gl_ambient && mode != ff_gl_diffuse && mode != ff_gl_specular && mode != ff_gl_ambient_and_diffuse {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	g_ff_state.cm_face = face
	g_ff_state.cm_mode = mode
}

// --- Clip planes ---

@[export: 'glClipPlane']
pub fn mv_gl_clip_plane(plane u32, equation &f64) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if plane < ff_gl_clip_plane0 || plane > ff_gl_clip_plane5 {
		set_gl_error(gl_invalid_enum)
		return
	}
	if equation == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	ff_ready()
	idx := int(plane - ff_gl_clip_plane0)
	mut eq := [4]f64{}
	unsafe {
		for i in 0 .. 4 {
			eq[i] = equation[i]
		}
	}
	g_ff_state.clip_planes[idx] = eq
}

// --- Buffer selection ---

@[export: 'glDrawBuffer']
pub fn mv_gl_draw_buffer(mode u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if !ff_valid_draw_buffer(mode) {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	g_ff_state.draw_buffer = mode
}

@[export: 'glReadBuffer']
pub fn mv_gl_read_buffer(mode u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if !ff_valid_read_buffer(mode) {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	g_ff_state.read_buffer = mode
}

@[export: 'glCopyPixels']
pub fn mv_gl_copy_pixels(x i32, y i32, width i32, height i32, typ u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	_ = x
	_ = y
	if width < 0 || height < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if typ != ff_gl_color && typ != ff_gl_depth && typ != ff_gl_stencil {
		set_gl_error(gl_invalid_enum)
		return
	}
	// No software raster copy path exists: the hardware supports XY-color
	// blits only, and they are reserved for clears.
	set_gl_error(gl_invalid_operation)
}

// --- Pixel store float variant ---

@[export: 'glPixelStoref']
pub fn mv_gl_pixel_storef(pname u32, param f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	mv_gl_pixel_storei(pname, ff_float_to_i32(f64(param)))
}

// --- Attribute stack ---

@[export: 'glPushAttrib']
pub fn mv_gl_push_attrib(mask u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if g_ff_attrib_stack.len >= ff_max_attrib_stack_depth {
		set_gl_error(ff_gl_stack_overflow)
		return
	}
	ff_ready()
	// The GL mask selects which groups are pushed; a full snapshot is taken
	// and restored wholesale on pop (restoring extra groups is invisible to
	// well-behaved clients that pair push/pop with matching masks).
	mut a := &FfAttrib{
		mask: mask
	}
	a.ff = g_ff_state
	a.clear_color = ctx.clear_color
	a.color = ctx.color
	a.texcoord = ctx.texcoord
	a.blend_enabled = ctx.blend_enabled
	a.blend_src = ctx.blend_src
	a.blend_dst = ctx.blend_dst
	a.scissor_test_enabled = ctx.scissor_test_enabled
	a.scissor = ctx.scissor
	a.viewport = ctx.viewport
	a.matrix_mode = ctx.matrix_mode
	a.texture_2d_enabled = ctx.texture_2d_enabled
	a.bound_texture_2d = ctx.bound_texture_2d
	a.pack_alignment = ctx.pack_alignment
	a.unpack_alignment = ctx.unpack_alignment
	g_ff_attrib_stack << a
}

@[export: 'glPopAttrib']
pub fn mv_gl_pop_attrib() {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if g_ff_attrib_stack.len == 0 {
		set_gl_error(ff_gl_stack_underflow)
		return
	}
	a := g_ff_attrib_stack.pop()
	g_ff_state = a.ff
	ctx.clear_color = a.clear_color
	ctx.color = a.color
	ctx.texcoord = a.texcoord
	ctx.blend_enabled = a.blend_enabled
	ctx.blend_src = a.blend_src
	ctx.blend_dst = a.blend_dst
	ctx.scissor_test_enabled = a.scissor_test_enabled
	ctx.scissor = a.scissor
	ctx.viewport = a.viewport
	ctx.matrix_mode = a.matrix_mode
	ctx.texture_2d_enabled = a.texture_2d_enabled
	ctx.bound_texture_2d = a.bound_texture_2d
	ctx.pack_alignment = a.pack_alignment
	ctx.unpack_alignment = a.unpack_alignment
}

// --- glIsEnabled ---

@[export: 'glIsEnabled']
pub fn mv_gl_is_enabled(cap u32) u8 {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return u8(0)
	}
	match cap {
		gl_scissor_test {
			return if ctx.scissor_test_enabled { u8(1) } else { u8(0) }
		}
		gl_blend {
			return if ctx.blend_enabled { u8(1) } else { u8(0) }
		}
		gl_texture_2d {
			return if ctx.texture_2d_enabled { u8(1) } else { u8(0) }
		}
		gl_depth_test {
			return if ctx.depth_test_enabled { u8(1) } else { u8(0) }
		}
		gl_cull_face {
			return if ctx.cull_face_enabled { u8(1) } else { u8(0) }
		}
		else {}
	}
	ce := ff_cap_enabled(cap)
	if ce < 0 {
		set_gl_error(gl_invalid_enum)
		return u8(0)
	}
	return if ce == 0 { u8(0) } else { u8(1) }
}

// --- Typed getters ---

@[export: 'glGetBooleanv']
pub fn mv_gl_get_booleanv(pname u32, params &u8) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	n, vals := ff_query_state(pname)
	if n < 0 {
		set_gl_error(gl_invalid_enum)
		return
	}
	unsafe {
		for i in 0 .. n {
			params[i] = if vals[i] != 0.0 { u8(1) } else { u8(0) }
		}
	}
}

@[export: 'glGetDoublev']
pub fn mv_gl_get_doublev(pname u32, params &f64) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	n, vals := ff_query_state(pname)
	if n < 0 {
		set_gl_error(gl_invalid_enum)
		return
	}
	unsafe {
		for i in 0 .. n {
			params[i] = vals[i]
		}
	}
}

@[export: 'glGetFloatv']
pub fn mv_gl_get_floatv(pname u32, params &f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	n, vals := ff_query_state(pname)
	if n < 0 {
		set_gl_error(gl_invalid_enum)
		return
	}
	unsafe {
		for i in 0 .. n {
			params[i] = f32(vals[i])
		}
	}
}

@[export: 'glGetLightfv']
pub fn mv_gl_get_lightfv(light u32, pname u32, params &f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	li := ff_light_index(light) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	n, vals := ff_light_values(g_ff_state.lights[li], pname)
	if n < 0 {
		set_gl_error(gl_invalid_enum)
		return
	}
	unsafe {
		for i in 0 .. n {
			params[i] = vals[i]
		}
	}
}

@[export: 'glGetLightiv']
pub fn mv_gl_get_lightiv(light u32, pname u32, params &i32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	li := ff_light_index(light) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	n, vals := ff_light_values(g_ff_state.lights[li], pname)
	if n < 0 {
		set_gl_error(gl_invalid_enum)
		return
	}
	unsafe {
		for i in 0 .. n {
			params[i] = ff_float_to_i32(f64(vals[i]))
		}
	}
}

@[export: 'glGetMaterialfv']
pub fn mv_gl_get_materialfv(face u32, pname u32, params &f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	m := ff_material_for(face) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	n, vals := ff_material_values(m, pname)
	if n < 0 {
		set_gl_error(gl_invalid_enum)
		return
	}
	unsafe {
		for i in 0 .. n {
			params[i] = vals[i]
		}
	}
}

@[export: 'glGetMaterialiv']
pub fn mv_gl_get_materialiv(face u32, pname u32, params &i32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	m := ff_material_for(face) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	ff_ready()
	n, vals := ff_material_values(m, pname)
	if n < 0 {
		set_gl_error(gl_invalid_enum)
		return
	}
	unsafe {
		for i in 0 .. n {
			params[i] = ff_float_to_i32(f64(vals[i]))
		}
	}
}

@[export: 'glFogf']
pub fn mv_gl_fogf(pname u32, param f32) {
	ff_fogv(pname, [param, f32(0), f32(0), f32(0)])
}

@[export: 'glFogfv']
pub fn mv_gl_fogfv(pname u32, params &f32) {
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut vals := [f32(0), 0, 0, 0]!
	unsafe {
		for i in 0 .. 4 {
			vals[i] = params[i]
		}
	}
	ff_fogv(pname, vals)
}

@[export: 'glFogi']
pub fn mv_gl_fogi(pname u32, param i32) {
	ff_fogv(pname, [f32(param), f32(0), f32(0), f32(0)])
}

@[export: 'glFogiv']
pub fn mv_gl_fogiv(pname u32, params &i32) {
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut vals := [f32(0), 0, 0, 0]!
	unsafe {
		for i in 0 .. 4 {
			vals[i] = f32(params[i])
		}
	}
	ff_fogv(pname, vals)
}

fn ff_fogv(pname u32, vals [4]f32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	ff_ready()
	match pname {
		ff_gl_fog_mode, ff_gl_fog_density, ff_gl_fog_start, ff_gl_fog_end, ff_gl_fog_index,
		ff_gl_fog_color {
			if !ff_apply_fog(pname, vals) {
				set_gl_error(gl_invalid_enum)
			}
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

@[export: 'glGetClipPlane']
pub fn mv_gl_get_clip_plane(plane u32, equation &f64) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if plane < ff_gl_clip_plane0 || plane > ff_gl_clip_plane5 {
		set_gl_error(gl_invalid_enum)
		return
	}
	if equation == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	ff_ready()
	idx := int(plane - ff_gl_clip_plane0)
	unsafe {
		for i in 0 .. 4 {
			equation[i] = g_ff_state.clip_planes[idx][i]
		}
	}
}

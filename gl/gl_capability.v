module gl

// GL capability layer: evaluators (GL 1.x maps/grids), ARB_multitexture,
// blend color/equation, the imaging subset (color tables, convolution,
// histogram, minmax, separable filters) and indexed-color current state.
//
// Hardware notes:
//   - The gen9 fixed-function pipeline draws triangles and quads with
//     per-vertex color and a single 2D texture layer; there is no point or
//     line rasterization, no lighting and no image-filtering hardware.
//   - Evaluators are implemented as real polynomial evaluation that feeds
//     the ordinary vertex stream (ctx.vertices / submit_primitives).
//   - Imaging definitions (tables, filters, histogram/minmax) are stored and
//     served back through the glGet* queries, but they are never applied to
//     pixel transfers: TexImage uploads (gl.v), DrawPixels or CopyPixels do
//     not run through any color table, convolution or histogram here.
//   - NOTE on evaluator enables: the GL_MAP1_*/GL_MAP2_* enable bits live in
//     CapState (map1_en/map2_en). glEnable()/glDisable() in gl.v currently
//     reject unknown caps with GL_INVALID_ENUM, so applications cannot turn
//     a map on yet; once those functions learn the evaluator caps they
//     should call cap_set_map1_enabled()/cap_set_map2_enabled() below.

const cap_max_eval_order = 8
const cap_max_table_size = 4096
const cap_max_filter_size = 256

const cap_gl_point = u32(0x1b00)
const cap_gl_line = u32(0x1b01)
const cap_gl_fill = u32(0x1b02)

const cap_gl_map1_color_4 = u32(0x0d90)
const cap_gl_map1_index = u32(0x0d91)
const cap_gl_map1_normal = u32(0x0d92)
const cap_gl_map1_texture_coord_1 = u32(0x0d93)
const cap_gl_map1_texture_coord_2 = u32(0x0d94)
const cap_gl_map1_texture_coord_3 = u32(0x0d95)
const cap_gl_map1_texture_coord_4 = u32(0x0d96)
const cap_gl_map1_vertex_3 = u32(0x0d97)
const cap_gl_map1_vertex_4 = u32(0x0d98)

const cap_gl_map2_color_4 = u32(0x0db0)
const cap_gl_map2_index = u32(0x0db1)
const cap_gl_map2_normal = u32(0x0db2)
const cap_gl_map2_texture_coord_1 = u32(0x0db3)
const cap_gl_map2_texture_coord_2 = u32(0x0db4)
const cap_gl_map2_texture_coord_3 = u32(0x0db5)
const cap_gl_map2_texture_coord_4 = u32(0x0db6)
const cap_gl_map2_vertex_3 = u32(0x0db7)
const cap_gl_map2_vertex_4 = u32(0x0db8)

const cap_gl_coeff = u32(0x0a00)
const cap_gl_order = u32(0x0a01)
const cap_gl_domain = u32(0x0a02)

const cap_gl_texture0 = u32(0x84c0)
const cap_gl_texture1 = u32(0x84c1)
const cap_gl_texture2 = u32(0x84c2)
const cap_gl_texture3 = u32(0x84c3)
const cap_gl_texture4 = u32(0x84c4)
const cap_gl_texture5 = u32(0x84c5)
const cap_gl_texture6 = u32(0x84c6)
const cap_gl_texture7 = u32(0x84c7)

const cap_gl_func_add = u32(0x8006)
const cap_gl_min = u32(0x8007)
const cap_gl_max = u32(0x8008)
const cap_gl_func_subtract = u32(0x800a)
const cap_gl_func_reverse_subtract = u32(0x800b)

const cap_gl_color_table = u32(0x80d0)
const cap_gl_post_convolution_color_table = u32(0x80d1)
const cap_gl_post_color_matrix_color_table = u32(0x80d2)
const cap_gl_proxy_color_table = u32(0x80d3)
const cap_gl_proxy_post_convolution_color_table = u32(0x80d4)
const cap_gl_proxy_post_color_matrix_color_table = u32(0x80d5)
const cap_gl_color_table_scale = u32(0x80d6)
const cap_gl_color_table_bias = u32(0x80d7)
const cap_gl_color_table_format = u32(0x80d8)
const cap_gl_color_table_width = u32(0x80d9)
const cap_gl_color_table_red_size = u32(0x80da)
const cap_gl_color_table_green_size = u32(0x80db)
const cap_gl_color_table_blue_size = u32(0x80dc)
const cap_gl_color_table_alpha_size = u32(0x80dd)
const cap_gl_color_table_luminance_size = u32(0x80de)
const cap_gl_color_table_intensity_size = u32(0x80df)

const cap_gl_convolution_1d = u32(0x8010)
const cap_gl_convolution_2d = u32(0x8011)
const cap_gl_separable_2d = u32(0x8012)
const cap_gl_convolution_border_mode = u32(0x8013)
const cap_gl_convolution_filter_scale = u32(0x8014)
const cap_gl_convolution_filter_bias = u32(0x8015)
const cap_gl_reduce = u32(0x8016)
const cap_gl_convolution_width = u32(0x8018)
const cap_gl_convolution_height = u32(0x8019)
const cap_gl_constant_border = u32(0x8151)
const cap_gl_replicate_border = u32(0x8153)

const cap_gl_histogram = u32(0x8024)
const cap_gl_proxy_histogram = u32(0x8025)
const cap_gl_histogram_width = u32(0x8026)
const cap_gl_histogram_format = u32(0x8027)
const cap_gl_histogram_red_size = u32(0x8028)
const cap_gl_histogram_green_size = u32(0x8029)
const cap_gl_histogram_blue_size = u32(0x802a)
const cap_gl_histogram_alpha_size = u32(0x802b)
const cap_gl_histogram_luminance_size = u32(0x802c)
const cap_gl_histogram_sink = u32(0x802d)

const cap_gl_minmax = u32(0x802e)
const cap_gl_minmax_format = u32(0x802f)
const cap_gl_minmax_sink = u32(0x8030)
const cap_gl_table_too_large = u32(0x8031)

const cap_gl_luminance_alpha = u32(0x190a)
const cap_gl_bgr = u32(0x80e0)
const cap_gl_bgra = u32(0x80e1)
const cap_gl_intensity = u32(0x8049)

struct CapMap {
mut:
	order  int
	vorder int
	is2d   bool
	u1     f64
	u2     f64
	v1     f64
	v2     f64
	dim    int
	coeffs []f64
}

struct CapColorTable {
mut:
	format u32
	width  int
	data   []f32
	scale  [4]f32
	bias   [4]f32
}

struct CapConvolution {
mut:
	width       int
	height      int
	row         []f32
	column      []f32
	data        []f32
	border_mode u32
	scale       [4]f32
	bias        [4]f32
}

struct CapHistogram {
mut:
	width  int
	format u32
	sink   bool
	counts []f32
}

struct CapMinmax {
mut:
	format u32
	sink   bool
	min_v  [4]f32
	max_v  [4]f32
}

struct CapState {
mut:
	current_unit    int
	unit_s          [8]f32
	unit_t          [8]f32
	current_index   f64
	blend_color     [4]f32
	blend_equation  u32
	grid1_n         int
	grid1_u1        f64
	grid1_u2        f64
	grid2_un        int
	grid2_u1        f64
	grid2_u2        f64
	grid2_vn        int
	grid2_v1        f64
	grid2_v2        f64
	map1            map[u32]&CapMap
	map2            map[u32]&CapMap
	map1_en         [9]bool
	map2_en         [9]bool
	color_tables    map[u32]&CapColorTable
	proxy_tables    map[u32]&CapColorTable
	convolutions    map[u32]&CapConvolution
	histogram       &CapHistogram
	proxy_histogram &CapHistogram
	minmax          &CapMinmax
}

__global g_cap_state = &CapState(unsafe { nil })

fn cap_state() &CapState {
	if g_cap_state == unsafe { nil } {
		g_cap_state = &CapState{
			current_unit:    0
			current_index:   1.0
			blend_equation:  cap_gl_func_add
			grid1_n:         1
			grid2_un:        1
			grid2_vn:        1
			map1:            map[u32]&CapMap{}
			map2:            map[u32]&CapMap{}
			color_tables:    map[u32]&CapColorTable{}
			proxy_tables:    map[u32]&CapColorTable{}
			convolutions:    map[u32]&CapConvolution{}
			histogram:       &CapHistogram{ format: gl_rgba }
			proxy_histogram: &CapHistogram{ format: gl_rgba }
			minmax:          &CapMinmax{ format: gl_rgba, min_v: [f32(1), 1, 1, 1]! }
		}
	}
	return g_cap_state
}

// Enable-bit plumbing for the evaluator caps. glEnable()/glDisable() in gl.v
// do not know GL_MAP1_*/GL_MAP2_* yet; once they do, they should route the
// caps here.
pub fn cap_set_map1_enabled(target u32, enabled bool) {
	slot := cap_map1_slot(target) or { return }
	mut st := cap_state()
	st.map1_en[slot] = enabled
}

pub fn cap_set_map2_enabled(target u32, enabled bool) {
	slot := cap_map2_slot(target) or { return }
	mut st := cap_state()
	st.map2_en[slot] = enabled
}

fn cap_map1_slot(target u32) ?int {
	return match target {
		cap_gl_map1_color_4 { 0 }
		cap_gl_map1_index { 1 }
		cap_gl_map1_normal { 2 }
		cap_gl_map1_texture_coord_1 { 3 }
		cap_gl_map1_texture_coord_2 { 4 }
		cap_gl_map1_texture_coord_3 { 5 }
		cap_gl_map1_texture_coord_4 { 6 }
		cap_gl_map1_vertex_3 { 7 }
		cap_gl_map1_vertex_4 { 8 }
		else { none }
	}
}

fn cap_map2_slot(target u32) ?int {
	return match target {
		cap_gl_map2_color_4 { 0 }
		cap_gl_map2_index { 1 }
		cap_gl_map2_normal { 2 }
		cap_gl_map2_texture_coord_1 { 3 }
		cap_gl_map2_texture_coord_2 { 4 }
		cap_gl_map2_texture_coord_3 { 5 }
		cap_gl_map2_texture_coord_4 { 6 }
		cap_gl_map2_vertex_3 { 7 }
		cap_gl_map2_vertex_4 { 8 }
		else { none }
	}
}

// Component count of an evaluator target; 0 for non-map enums.
fn cap_map_dim(target u32) int {
	return match target {
		cap_gl_map1_color_4, cap_gl_map2_color_4 { 4 }
		cap_gl_map1_index, cap_gl_map2_index { 1 }
		cap_gl_map1_normal, cap_gl_map2_normal { 3 }
		cap_gl_map1_texture_coord_1, cap_gl_map2_texture_coord_1 { 1 }
		cap_gl_map1_texture_coord_2, cap_gl_map2_texture_coord_2 { 2 }
		cap_gl_map1_texture_coord_3, cap_gl_map2_texture_coord_3 { 3 }
		cap_gl_map1_texture_coord_4, cap_gl_map2_texture_coord_4 { 4 }
		cap_gl_map1_vertex_3, cap_gl_map2_vertex_3 { 3 }
		cap_gl_map1_vertex_4, cap_gl_map2_vertex_4 { 4 }
		else { 0 }
	}
}

fn cap_map1_en(st &CapState, target u32) bool {
	slot := cap_map1_slot(target) or { return false }
	return st.map1_en[slot]
}

fn cap_map2_en(st &CapState, target u32) bool {
	slot := cap_map2_slot(target) or { return false }
	return st.map2_en[slot]
}

// The stored map for target, or the spec-initial state (order 1, zero
// coefficients, domain [0, 1]) for an enabled but never-defined map.
fn cap_map1(mut st CapState, target u32) &CapMap {
	if m := st.map1[target] {
		return m
	}
	dim := cap_map_dim(target)
	m := &CapMap{
		order:  1
		vorder: 1
		u1:     0.0
		u2:     1.0
		v1:     0.0
		v2:     1.0
		dim:    dim
		coeffs: []f64{len: dim}
	}
	st.map1[target] = m
	return m
}

fn cap_map2(mut st CapState, target u32) &CapMap {
	if m := st.map2[target] {
		return m
	}
	dim := cap_map_dim(target)
	m := &CapMap{
		order:  1
		vorder: 1
		is2d:   true
		u1:     0.0
		u2:     1.0
		v1:     0.0
		v2:     1.0
		dim:    dim
		coeffs: []f64{len: dim}
	}
	st.map2[target] = m
	return m
}

// de Casteljau reduction of order control points (dim components each) at
// parameter t in [0, 1]; returns the dim evaluated components.
fn cap_casteljau(coeffs []f64, order int, dim int, t f64) []f64 {
	mut pts := coeffs.clone()
	mut k := order
	for k > 1 {
		for i in 0 .. k - 1 {
			for j in 0 .. dim {
				b := i * dim
				pts[b + j] = pts[b + j] * (1.0 - t) + pts[(i + 1) * dim + j] * t
			}
		}
		k--
	}
	return pts[..dim]
}

fn cap_eval_target_1d(mut st CapState, target u32, u f64) []f64 {
	m := cap_map1(mut st, target)
	t := (u - m.u1) / (m.u2 - m.u1)
	return cap_casteljau(m.coeffs, m.order, m.dim, t)
}

fn cap_eval_target_2d(mut st CapState, target u32, u f64, v f64) []f64 {
	m := cap_map2(mut st, target)
	su := (u - m.u1) / (m.u2 - m.u1)
	sv := (v - m.v1) / (m.v2 - m.v1)
	// Tensor product: reduce over v for each u-row, then over u.
	mut rows := []f64{len: m.order * m.dim}
	for i in 0 .. m.order {
		r := cap_casteljau(m.coeffs[i * m.vorder * m.dim..], m.vorder, m.dim, sv)
		for j in 0 .. m.dim {
			rows[i * m.dim + j] = r[j]
		}
	}
	return cap_casteljau(rows, m.order, m.dim, su)
}

// Evaluates the enabled 1D maps at u and returns the vertex the spec would
// generate. Per GL spec 2.11.3 the evaluated color and texture coordinates
// apply only to this vertex; they never update the current state. Callers
// must ensure a GL_MAP1_VERTEX_3/4 map is enabled (otherwise glEvalCoord is
// ignored entirely).
fn cap_eval_vertex1(mut st CapState, ctx &Context, u f64) GlVertex {
	en4 := cap_map1_en(st, cap_gl_map1_vertex_4)
	mut xyzw := [f64(0), 0, 0, 1]!
	if en4 {
		res := cap_eval_target_1d(mut st, cap_gl_map1_vertex_4, u)
		xyzw = [res[0], res[1], res[2], res[3]]!
	} else {
		res := cap_eval_target_1d(mut st, cap_gl_map1_vertex_3, u)
		xyzw = [res[0], res[1], res[2], f64(1)]!
	}
	mut col := ctx.color
	if cap_map1_en(st, cap_gl_map1_color_4) {
		res := cap_eval_target_1d(mut st, cap_gl_map1_color_4, u)
		col = [clamp_unit(f32(res[0])), clamp_unit(f32(res[1])), clamp_unit(f32(res[2])),
			clamp_unit(f32(res[3]))]!
	}
	mut tc := ctx.texcoord
	if cap_map1_en(st, cap_gl_map1_texture_coord_4) {
		res := cap_eval_target_1d(mut st, cap_gl_map1_texture_coord_4, u)
		tc = [f32(res[0]), f32(res[1])]!
	} else if cap_map1_en(st, cap_gl_map1_texture_coord_3) {
		res := cap_eval_target_1d(mut st, cap_gl_map1_texture_coord_3, u)
		tc = [f32(res[0]), f32(res[1])]!
	} else if cap_map1_en(st, cap_gl_map1_texture_coord_2) {
		res := cap_eval_target_1d(mut st, cap_gl_map1_texture_coord_2, u)
		tc = [f32(res[0]), f32(res[1])]!
	} else if cap_map1_en(st, cap_gl_map1_texture_coord_1) {
		res := cap_eval_target_1d(mut st, cap_gl_map1_texture_coord_1, u)
		tc = [f32(res[0]), tc[1]]!
	}
	// Evaluated color index (GL_MAP1_INDEX) has no counterpart in the gen9
	// vertex format, and evaluated/auto-generated normals are dropped (no
	// lighting in the fixed-function pipeline).
	return GlVertex{
		x: f32(xyzw[0])
		y: f32(xyzw[1])
		z: f32(xyzw[2])
		w: f32(xyzw[3])
		r: col[0]
		g: col[1]
		b: col[2]
		a: col[3]
		u: tc[0]
		v: tc[1]
	}
}

fn cap_eval_vertex2(mut st CapState, ctx &Context, u f64, v f64) GlVertex {
	en4 := cap_map2_en(st, cap_gl_map2_vertex_4)
	mut xyzw := [f64(0), 0, 0, 1]!
	if en4 {
		res := cap_eval_target_2d(mut st, cap_gl_map2_vertex_4, u, v)
		xyzw = [res[0], res[1], res[2], res[3]]!
	} else {
		res := cap_eval_target_2d(mut st, cap_gl_map2_vertex_3, u, v)
		xyzw = [res[0], res[1], res[2], f64(1)]!
	}
	mut col := ctx.color
	if cap_map2_en(st, cap_gl_map2_color_4) {
		res := cap_eval_target_2d(mut st, cap_gl_map2_color_4, u, v)
		col = [clamp_unit(f32(res[0])), clamp_unit(f32(res[1])), clamp_unit(f32(res[2])),
			clamp_unit(f32(res[3]))]!
	}
	mut tc := ctx.texcoord
	if cap_map2_en(st, cap_gl_map2_texture_coord_4) {
		res := cap_eval_target_2d(mut st, cap_gl_map2_texture_coord_4, u, v)
		tc = [f32(res[0]), f32(res[1])]!
	} else if cap_map2_en(st, cap_gl_map2_texture_coord_3) {
		res := cap_eval_target_2d(mut st, cap_gl_map2_texture_coord_3, u, v)
		tc = [f32(res[0]), f32(res[1])]!
	} else if cap_map2_en(st, cap_gl_map2_texture_coord_2) {
		res := cap_eval_target_2d(mut st, cap_gl_map2_texture_coord_2, u, v)
		tc = [f32(res[0]), f32(res[1])]!
	} else if cap_map2_en(st, cap_gl_map2_texture_coord_1) {
		res := cap_eval_target_2d(mut st, cap_gl_map2_texture_coord_1, u, v)
		tc = [f32(res[0]), tc[1]]!
	}
	return GlVertex{
		x: f32(xyzw[0])
		y: f32(xyzw[1])
		z: f32(xyzw[2])
		w: f32(xyzw[3])
		r: col[0]
		g: col[1]
		b: col[2]
		a: col[3]
		u: tc[0]
		v: tc[1]
	}
}

fn cap_grid1_u(st &CapState, i int) f64 {
	return st.grid1_u1 + f64(i) * (st.grid1_u2 - st.grid1_u1) / f64(st.grid1_n)
}

fn cap_grid2_u(st &CapState, i int) f64 {
	return st.grid2_u1 + f64(i) * (st.grid2_u2 - st.grid2_u1) / f64(st.grid2_un)
}

fn cap_grid2_v(st &CapState, j int) f64 {
	return st.grid2_v1 + f64(j) * (st.grid2_v2 - st.grid2_v1) / f64(st.grid2_vn)
}

fn cap_eval_coord1(u f64) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if !ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	mut st := cap_state()
	if !cap_map1_en(st, cap_gl_map1_vertex_3) && !cap_map1_en(st, cap_gl_map1_vertex_4) {
		return
	}
	ctx.vertices << cap_eval_vertex1(mut st, ctx, u)
}

fn cap_eval_coord2(u f64, v f64) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if !ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	mut st := cap_state()
	if !cap_map2_en(st, cap_gl_map2_vertex_3) && !cap_map2_en(st, cap_gl_map2_vertex_4) {
		return
	}
	ctx.vertices << cap_eval_vertex2(mut st, ctx, u, v)
}

@[export: 'glMap1d']
pub fn mv_gl_map1d(target u32, u1 f64, u2 f64, stride i32, order i32, points &f64) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	slot := cap_map1_slot(target) or { -1 }
	if slot < 0 {
		set_gl_error(gl_invalid_enum)
		return
	}
	if u1 == u2 {
		set_gl_error(gl_invalid_value)
		return
	}
	if order < 1 || order > cap_max_eval_order {
		set_gl_error(gl_invalid_value)
		return
	}
	// Negative strides would read before the caller's buffer.
	if stride < 0 || points == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut st := cap_state()
	dim := cap_map_dim(target)
	mut coeffs := []f64{len: int(order) * dim}
	unsafe {
		for i in 0 .. int(order) {
			for j in 0 .. dim {
				coeffs[i * dim + j] = points[i * int(stride) + j]
			}
		}
	}
	st.map1[target] = &CapMap{
		order:  int(order)
		vorder: 1
		u1:     u1
		u2:     u2
		v1:     0.0
		v2:     1.0
		dim:    dim
		coeffs: coeffs
	}
}

@[export: 'glMap1f']
pub fn mv_gl_map1f(target u32, u1 f32, u2 f32, stride i32, order i32, points &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	slot := cap_map1_slot(target) or { -1 }
	if slot < 0 {
		set_gl_error(gl_invalid_enum)
		return
	}
	if u1 == u2 {
		set_gl_error(gl_invalid_value)
		return
	}
	if order < 1 || order > cap_max_eval_order {
		set_gl_error(gl_invalid_value)
		return
	}
	if stride < 0 || points == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut st := cap_state()
	dim := cap_map_dim(target)
	mut coeffs := []f64{len: int(order) * dim}
	unsafe {
		for i in 0 .. int(order) {
			for j in 0 .. dim {
				coeffs[i * dim + j] = f64(points[i * int(stride) + j])
			}
		}
	}
	st.map1[target] = &CapMap{
		order:  int(order)
		vorder: 1
		u1:     f64(u1)
		u2:     f64(u2)
		v1:     0.0
		v2:     1.0
		dim:    dim
		coeffs: coeffs
	}
}

@[export: 'glMap2d']
pub fn mv_gl_map2d(target u32, u1 f64, u2 f64, ustride i32, uorder i32, v1 f64, v2 f64, vstride i32, vorder i32, points &f64) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	slot := cap_map2_slot(target) or { -1 }
	if slot < 0 {
		set_gl_error(gl_invalid_enum)
		return
	}
	if u1 == u2 || v1 == v2 {
		set_gl_error(gl_invalid_value)
		return
	}
	if uorder < 1 || uorder > cap_max_eval_order || vorder < 1 || vorder > cap_max_eval_order {
		set_gl_error(gl_invalid_value)
		return
	}
	if ustride < 0 || vstride < 0 || points == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut st := cap_state()
	dim := cap_map_dim(target)
	mut coeffs := []f64{len: int(uorder) * int(vorder) * dim}
	unsafe {
		for i in 0 .. int(uorder) {
			for j in 0 .. int(vorder) {
				for k in 0 .. dim {
					coeffs[(i * int(vorder) + j) * dim + k] = points[i * int(ustride) + j * int(vstride) + k]
				}
			}
		}
	}
	st.map2[target] = &CapMap{
		order:  int(uorder)
		vorder: int(vorder)
		is2d:   true
		u1:     u1
		u2:     u2
		v1:     v1
		v2:     v2
		dim:    dim
		coeffs: coeffs
	}
}

@[export: 'glMap2f']
pub fn mv_gl_map2f(target u32, u1 f32, u2 f32, ustride i32, uorder i32, v1 f32, v2 f32, vstride i32, vorder i32, points &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	slot := cap_map2_slot(target) or { -1 }
	if slot < 0 {
		set_gl_error(gl_invalid_enum)
		return
	}
	if u1 == u2 || v1 == v2 {
		set_gl_error(gl_invalid_value)
		return
	}
	if uorder < 1 || uorder > cap_max_eval_order || vorder < 1 || vorder > cap_max_eval_order {
		set_gl_error(gl_invalid_value)
		return
	}
	if ustride < 0 || vstride < 0 || points == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut st := cap_state()
	dim := cap_map_dim(target)
	mut coeffs := []f64{len: int(uorder) * int(vorder) * dim}
	unsafe {
		for i in 0 .. int(uorder) {
			for j in 0 .. int(vorder) {
				for k in 0 .. dim {
					coeffs[(i * int(vorder) + j) * dim + k] = f64(points[i * int(ustride) + j * int(vstride) + k])
				}
			}
		}
	}
	st.map2[target] = &CapMap{
		order:  int(uorder)
		vorder: int(vorder)
		is2d:   true
		u1:     f64(u1)
		u2:     f64(u2)
		v1:     f64(v1)
		v2:     f64(v2)
		dim:    dim
		coeffs: coeffs
	}
}

@[export: 'glGetMapdv']
pub fn mv_gl_get_mapdv(target u32, query u32, v &f64) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut st := cap_state()
	m := cap_get_map(st, target, query) or { return }
	match query {
		cap_gl_coeff {
			for i, c in m.coeffs {
				unsafe {
					v[i] = c
				}
			}
		}
		cap_gl_order {
			if m.is2d {
				unsafe {
					v[0] = f64(m.order)
					v[1] = f64(m.vorder)
				}
			} else {
				unsafe {
					v[0] = f64(m.order)
				}
			}
		}
		cap_gl_domain {
			if m.is2d {
				unsafe {
					v[0] = m.u1
					v[1] = m.u2
					v[2] = m.v1
					v[3] = m.v2
				}
			} else {
				unsafe {
					v[0] = m.u1
					v[1] = m.u2
				}
			}
		}
		else {}
	}
}

@[export: 'glGetMapfv']
pub fn mv_gl_get_mapfv(target u32, query u32, v &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut st := cap_state()
	m := cap_get_map(st, target, query) or { return }
	match query {
		cap_gl_coeff {
			for i, c in m.coeffs {
				unsafe {
					v[i] = f32(c)
				}
			}
		}
		cap_gl_order {
			if m.is2d {
				unsafe {
					v[0] = f32(m.order)
					v[1] = f32(m.vorder)
				}
			} else {
				unsafe {
					v[0] = f32(m.order)
				}
			}
		}
		cap_gl_domain {
			if m.is2d {
				unsafe {
					v[0] = f32(m.u1)
					v[1] = f32(m.u2)
					v[2] = f32(m.v1)
					v[3] = f32(m.v2)
				}
			} else {
				unsafe {
					v[0] = f32(m.u1)
					v[1] = f32(m.u2)
				}
			}
		}
		else {}
	}
}

@[export: 'glGetMapiv']
pub fn mv_gl_get_mapiv(target u32, query u32, v &i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut st := cap_state()
	m := cap_get_map(st, target, query) or { return }
	match query {
		cap_gl_coeff {
			for i, c in m.coeffs {
				unsafe {
					v[i] = i32(c)
				}
			}
		}
		cap_gl_order {
			if m.is2d {
				unsafe {
					v[0] = i32(m.order)
					v[1] = i32(m.vorder)
				}
			} else {
				unsafe {
					v[0] = i32(m.order)
				}
			}
		}
		cap_gl_domain {
			if m.is2d {
				unsafe {
					v[0] = i32(m.u1)
					v[1] = i32(m.u2)
					v[2] = i32(m.v1)
					v[3] = i32(m.v2)
				}
			} else {
				unsafe {
					v[0] = i32(m.u1)
					v[1] = i32(m.u2)
				}
			}
		}
		else {}
	}
}

// Shared lookup for glGetMap: validates target and query, and distinguishes
// a non-map target (INVALID_ENUM) from a defined-but-unknown case
// (INVALID_OPERATION) exactly like the spec requires.
fn cap_get_map(st &CapState, target u32, query u32) ?&CapMap {
	if query != cap_gl_coeff && query != cap_gl_order && query != cap_gl_domain {
		set_gl_error(gl_invalid_enum)
		return none
	}
	if cap_map_dim(target) == 0 {
		set_gl_error(gl_invalid_enum)
		return none
	}
	if m := st.map1[target] {
		return m
	}
	if m := st.map2[target] {
		return m
	}
	set_gl_error(gl_invalid_operation)
	return none
}

@[export: 'glMapGrid1d']
pub fn mv_gl_map_grid1d(n i32, u1 f64, u2 f64) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if n < 1 {
		set_gl_error(gl_invalid_value)
		return
	}
	mut st := cap_state()
	st.grid1_n = int(n)
	st.grid1_u1 = u1
	st.grid1_u2 = u2
}

@[export: 'glMapGrid1f']
pub fn mv_gl_map_grid1f(n i32, u1 f32, u2 f32) {
	mv_gl_map_grid1d(n, f64(u1), f64(u2))
}

@[export: 'glMapGrid2d']
pub fn mv_gl_map_grid2d(un i32, u1 f64, u2 f64, vn i32, v1 f64, v2 f64) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if un < 1 || vn < 1 {
		set_gl_error(gl_invalid_value)
		return
	}
	mut st := cap_state()
	st.grid2_un = int(un)
	st.grid2_u1 = u1
	st.grid2_u2 = u2
	st.grid2_vn = int(vn)
	st.grid2_v1 = v1
	st.grid2_v2 = v2
}

@[export: 'glMapGrid2f']
pub fn mv_gl_map_grid2f(un i32, u1 f32, u2 f32, vn i32, v1 f32, v2 f32) {
	mv_gl_map_grid2d(un, f64(u1), f64(u2), vn, f64(v1), f64(v2))
}

@[export: 'glEvalCoord1f']
pub fn mv_gl_eval_coord1f(u f32) {
	cap_eval_coord1(f64(u))
}

@[export: 'glEvalCoord2f']
pub fn mv_gl_eval_coord2f(u f32, v f32) {
	cap_eval_coord2(f64(u), f64(v))
}

@[export: 'glEvalCoord1dv']
pub fn mv_gl_eval_coord1dv(u &f64) {
	if u == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_eval_coord1(unsafe { u[0] })
}

@[export: 'glEvalCoord1fv']
pub fn mv_gl_eval_coord1fv(u &f32) {
	if u == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_eval_coord1(f64(unsafe { u[0] }))
}

@[export: 'glEvalCoord2dv']
pub fn mv_gl_eval_coord2dv(u &f64) {
	if u == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_eval_coord2(unsafe { u[0] }, unsafe { u[1] })
}

@[export: 'glEvalCoord2fv']
pub fn mv_gl_eval_coord2fv(u &f32) {
	if u == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_eval_coord2(f64(unsafe { u[0] }), f64(unsafe { u[1] }))
}

@[export: 'glEvalPoint1']
pub fn mv_gl_eval_point1(i i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	mut st := cap_state()
	cap_eval_coord1(cap_grid1_u(st, int(i)))
}

@[export: 'glEvalPoint2']
pub fn mv_gl_eval_point2(i i32, j i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	mut st := cap_state()
	cap_eval_coord2(cap_grid2_u(st, int(i)), cap_grid2_v(st, int(j)))
}

@[export: 'glEvalMesh1']
pub fn mv_gl_eval_mesh1(mode u32, i1 i32, i2 i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if mode != cap_gl_point && mode != cap_gl_line {
		set_gl_error(gl_invalid_enum)
		return
	}
	mut st := cap_state()
	if !cap_map1_en(st, cap_gl_map1_vertex_3) && !cap_map1_en(st, cap_gl_map1_vertex_4) {
		return
	}
	n := st.grid1_n
	if i1 < 0 || i2 < 0 || i1 > n || i2 > n {
		set_gl_error(gl_invalid_value)
		return
	}
	// The gen9 pipeline rasterizes triangles and quads only; there is no
	// point or line rasterization, so GL_POINT/GL_LINE meshes emit no
	// primitives. Evaluated values do not update the current state (GL spec
	// 2.11.3), so the grid iteration would have no observable effect.
}

@[export: 'glEvalMesh2']
pub fn mv_gl_eval_mesh2(mode u32, i1 i32, i2 i32, j1 i32, j2 i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if mode != cap_gl_point && mode != cap_gl_line && mode != cap_gl_fill {
		set_gl_error(gl_invalid_enum)
		return
	}
	mut st := cap_state()
	if !cap_map2_en(st, cap_gl_map2_vertex_3) && !cap_map2_en(st, cap_gl_map2_vertex_4) {
		return
	}
	un := st.grid2_un
	vn := st.grid2_vn
	if i1 < 0 || i2 < 0 || i1 > un || i2 > un || j1 < 0 || j2 < 0 || j1 > vn || j2 > vn {
		set_gl_error(gl_invalid_value)
		return
	}
	if mode == cap_gl_fill {
		// The spec emits a GL_TRIANGLE_STRIP, which this pipeline cannot
		// rasterize; draw the equivalent surface as one quad per grid cell
		// through the same accumulate-and-flush path glEnd uses.
		mut raw := []GlVertex{}
		for j in j1 .. j2 {
			for i in i1 .. i2 {
				p00 := cap_eval_vertex2(mut st, ctx, cap_grid2_u(st, int(i)), cap_grid2_v(st, int(j)))
				p10 := cap_eval_vertex2(mut st, ctx, cap_grid2_u(st, int(i) + 1), cap_grid2_v(st, int(j)))
				p11 := cap_eval_vertex2(mut st, ctx, cap_grid2_u(st, int(i) + 1), cap_grid2_v(st, int(j) + 1))
				p01 := cap_eval_vertex2(mut st, ctx, cap_grid2_u(st, int(i)), cap_grid2_v(st, int(j) + 1))
				raw << p00
				raw << p10
				raw << p11
				raw << p01
			}
		}
		if raw.len > 0 {
			submit_primitives(mut ctx, gl_quads, raw)
		}
		return
	}
	// GL_POINT/GL_LINE: no point/line rasterization in the gen9 pipeline, so
	// no primitives can be emitted for these modes. Evaluated values do not
	// update the current state (GL spec 2.11.3), so the grid iteration has no
	// observable effect either; nothing to do beyond validation.
}

// ---- ARB_multitexture ----
//
// The gen9 pipeline samples a single texture layer driven by ctx.texcoord.
// glMultiTexCoord*ARB records the per-unit coordinates in CapState and
// mirrors the active unit's coordinates into ctx.texcoord at call time;
// switching the active unit later does not re-mirror stored coordinates.
// Only one coordinate layer reaches the hardware. Per-unit texture bindings
// and per-unit GL_TEXTURE_2D enables are not modeled: gl.v's bind/enable
// state is unit-less.

fn cap_unit_slot(unit u32) ?int {
	return match unit {
		cap_gl_texture0 { 0 }
		cap_gl_texture1 { 1 }
		cap_gl_texture2 { 2 }
		cap_gl_texture3 { 3 }
		cap_gl_texture4 { 4 }
		cap_gl_texture5 { 5 }
		cap_gl_texture6 { 6 }
		cap_gl_texture7 { 7 }
		else { none }
	}
}

fn cap_set_multi_tex_coord(unit u32, s f32, t f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	mut st := cap_state()
	slot := cap_unit_slot(unit) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	st.unit_s[slot] = s
	st.unit_t[slot] = t
	if slot == st.current_unit {
		ctx.texcoord = [s, t]!
	}
}

@[export: 'glActiveTextureARB']
pub fn mv_gl_active_texture_arb(texture u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	mut st := cap_state()
	slot := cap_unit_slot(texture) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	st.current_unit = slot
}

@[export: 'glMultiTexCoord1dvARB']
pub fn mv_gl_multi_tex_coord1dv_arb(target u32, v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, f32(unsafe { v[0] }), 0.0)
}

@[export: 'glMultiTexCoord1fvARB']
pub fn mv_gl_multi_tex_coord1fv_arb(target u32, v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, unsafe { v[0] }, 0.0)
}

@[export: 'glMultiTexCoord1ivARB']
pub fn mv_gl_multi_tex_coord1iv_arb(target u32, v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, f32(unsafe { v[0] }), 0.0)
}

@[export: 'glMultiTexCoord1svARB']
pub fn mv_gl_multi_tex_coord1sv_arb(target u32, v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, f32(unsafe { v[0] }), 0.0)
}

@[export: 'glMultiTexCoord2dvARB']
pub fn mv_gl_multi_tex_coord2dv_arb(target u32, v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glMultiTexCoord2fvARB']
pub fn mv_gl_multi_tex_coord2fv_arb(target u32, v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, unsafe { v[0] }, unsafe { v[1] })
}

@[export: 'glMultiTexCoord2ivARB']
pub fn mv_gl_multi_tex_coord2iv_arb(target u32, v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glMultiTexCoord2svARB']
pub fn mv_gl_multi_tex_coord2sv_arb(target u32, v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glMultiTexCoord3dvARB']
pub fn mv_gl_multi_tex_coord3dv_arb(target u32, v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glMultiTexCoord3fvARB']
pub fn mv_gl_multi_tex_coord3fv_arb(target u32, v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, unsafe { v[0] }, unsafe { v[1] })
}

@[export: 'glMultiTexCoord3ivARB']
pub fn mv_gl_multi_tex_coord3iv_arb(target u32, v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glMultiTexCoord3svARB']
pub fn mv_gl_multi_tex_coord3sv_arb(target u32, v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glMultiTexCoord4dvARB']
pub fn mv_gl_multi_tex_coord4dv_arb(target u32, v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	// The r and q components have no counterpart in the pipeline's 2D
	// texture-coordinate layer and are dropped.
	cap_set_multi_tex_coord(target, f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glMultiTexCoord4fvARB']
pub fn mv_gl_multi_tex_coord4fv_arb(target u32, v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, unsafe { v[0] }, unsafe { v[1] })
}

@[export: 'glMultiTexCoord4ivARB']
pub fn mv_gl_multi_tex_coord4iv_arb(target u32, v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glMultiTexCoord4svARB']
pub fn mv_gl_multi_tex_coord4sv_arb(target u32, v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_multi_tex_coord(target, f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

// ---- Blend color / blend equation ----

@[export: 'glBlendColor']
pub fn mv_gl_blend_color(red f32, green f32, blue f32, alpha f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	mut st := cap_state()
	st.blend_color = [clamp_unit(red), clamp_unit(green), clamp_unit(blue), clamp_unit(alpha)]!
}

@[export: 'glBlendEquation']
pub fn mv_gl_blend_equation(mode u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	mut st := cap_state()
	match mode {
		cap_gl_func_add {
			st.blend_equation = mode
		}
		cap_gl_func_subtract, cap_gl_func_reverse_subtract, cap_gl_min, cap_gl_max {
			// Stored per spec; the gen9 fixed-function blend unit always
			// applies FUNC_ADD, so these equations are recorded but have no
			// hardware effect.
			st.blend_equation = mode
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

// ---- Indexed color ----
//
// No hardware indexed-color mode exists; the current raster index is recorded
// for state completeness.

fn cap_set_index(c f64) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	mut st := cap_state()
	st.current_index = c
}

@[export: 'glIndexdv']
pub fn mv_gl_indexdv(c &f64) {
	if c == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_index(unsafe { c[0] })
}

@[export: 'glIndexfv']
pub fn mv_gl_indexfv(c &f32) {
	if c == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_index(f64(unsafe { c[0] }))
}

@[export: 'glIndexiv']
pub fn mv_gl_indexiv(c &i32) {
	if c == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_index(f64(unsafe { c[0] }))
}

@[export: 'glIndexsv']
pub fn mv_gl_indexsv(c &i16) {
	if c == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_index(f64(unsafe { c[0] }))
}

@[export: 'glIndexubv']
pub fn mv_gl_indexubv(c &u8) {
	if c == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	cap_set_index(f64(unsafe { c[0] }))
}

// ---- Imaging subset ----
//
// Color tables, convolution filters, histogram and minmax definitions are
// validated and stored here, and the glGet* queries serve the stored values
// back. The gen9 pipeline has no image-filtering hardware: stored tables and
// filters are never applied to pixel transfers (TexImage uploads in gl.v,
// DrawPixels, CopyPixels), so histogram counters stay zero and minmax stays
// at its spec-initial values for the lifetime of the context.

fn cap_format_components(format u32) int {
	return match format {
		gl_red { 1 }
		gl_alpha { 1 }
		gl_luminance { 1 }
		cap_gl_luminance_alpha { 2 }
		gl_rgb { 3 }
		gl_rgba { 4 }
		cap_gl_bgr { 3 }
		cap_gl_bgra { 4 }
		else { 0 }
	}
}

fn cap_valid_type(typ u32) bool {
	return typ == gl_unsigned_byte || typ == gl_float
}

fn cap_valid_internal_format(f u32) bool {
	if f >= 1 && f <= 4 {
		return true
	}
	return f == gl_alpha || f == gl_luminance || f == cap_gl_luminance_alpha || f == gl_rgb || f == gl_rgba || f == cap_gl_intensity
}

// Per-channel bit sizes (r, g, b, a, luminance, intensity) of an internal
// format; legacy internal formats 1..4 map to L, LA, RGB, RGBA.
fn cap_format_channel_sizes(f u32) (int, int, int, int, int, int) {
	if f >= 1 && f <= 4 {
		if f == 1 {
			return 0, 0, 0, 0, 8, 0
		}
		if f == 2 {
			return 0, 0, 0, 8, 8, 0
		}
		if f == 3 {
			return 8, 8, 8, 0, 0, 0
		}
		return 8, 8, 8, 8, 0, 0
	}
	return match f {
		gl_rgba { 8, 8, 8, 8, 0, 0 }
		gl_rgb { 8, 8, 8, 0, 0, 0 }
		gl_alpha { 0, 0, 0, 8, 0, 0 }
		gl_luminance { 0, 0, 0, 0, 8, 0 }
		cap_gl_luminance_alpha { 0, 0, 0, 8, 8, 0 }
		cap_gl_intensity { 0, 0, 0, 0, 0, 8 }
		else { 0, 0, 0, 0, 0, 0 }
	}
}

// Converts a (w x h) client image into normalized RGBA floats.
fn cap_unpack_rgba(data voidptr, w int, h int, format u32, typ u32) ?[]f32 {
	comps := cap_format_components(format)
	if comps == 0 || w <= 0 || h <= 0 {
		return none
	}
	mut align := 4
	mut ctx := current_gl_context()
	if ctx != unsafe { nil } && ctx.unpack_alignment > 0 {
		align = ctx.unpack_alignment
	}
	bpp := if typ == gl_unsigned_byte { 1 } else { 4 }
	row_bytes := w * comps * bpp
	stride := ((row_bytes + align - 1) / align) * align
	mut out := []f32{len: w * h * 4}
	if typ == gl_unsigned_byte {
		unsafe {
			for row in 0 .. h {
				srow := &u8(data) + u64(row) * u64(stride)
				for c in 0 .. w {
					q := srow + u64(c * comps)
					mut r8 := u8(0)
					mut g8 := u8(0)
					mut b8 := u8(0)
					mut a8 := u8(255)
					match format {
						gl_red {
							r8 = q[0]
						}
						gl_alpha {
							a8 = q[0]
						}
						gl_luminance {
							r8 = q[0]
							g8 = q[0]
							b8 = q[0]
						}
						cap_gl_luminance_alpha {
							r8 = q[0]
							g8 = q[0]
							b8 = q[0]
							a8 = q[1]
						}
						gl_rgb {
							r8 = q[0]
							g8 = q[1]
							b8 = q[2]
						}
						gl_rgba {
							r8 = q[0]
							g8 = q[1]
							b8 = q[2]
							a8 = q[3]
						}
						cap_gl_bgr {
							b8 = q[0]
							g8 = q[1]
							r8 = q[2]
						}
						cap_gl_bgra {
							b8 = q[0]
							g8 = q[1]
							r8 = q[2]
							a8 = q[3]
						}
						else {}
					}
					o := (row * w + c) * 4
					out[o] = f32(r8) / 255.0
					out[o + 1] = f32(g8) / 255.0
					out[o + 2] = f32(b8) / 255.0
					out[o + 3] = f32(a8) / 255.0
				}
			}
		}
	} else {
		unsafe {
			for row in 0 .. h {
				srow := &f32(voidptr(&u8(data) + u64(row) * u64(stride)))
				for c in 0 .. w {
					q := srow + c * comps
					mut r8 := f32(0)
					mut g8 := f32(0)
					mut b8 := f32(0)
					mut a8 := f32(1)
					match format {
						gl_red {
							r8 = q[0]
						}
						gl_alpha {
							a8 = q[0]
						}
						gl_luminance {
							r8 = q[0]
							g8 = q[0]
							b8 = q[0]
						}
						cap_gl_luminance_alpha {
							r8 = q[0]
							g8 = q[0]
							b8 = q[0]
							a8 = q[1]
						}
						gl_rgb {
							r8 = q[0]
							g8 = q[1]
							b8 = q[2]
						}
						gl_rgba {
							r8 = q[0]
							g8 = q[1]
							b8 = q[2]
							a8 = q[3]
						}
						cap_gl_bgr {
							b8 = q[0]
							g8 = q[1]
							r8 = q[2]
						}
						cap_gl_bgra {
							b8 = q[0]
							g8 = q[1]
							r8 = q[2]
							a8 = q[3]
						}
						else {}
					}
					o := (row * w + c) * 4
					out[o] = r8
					out[o + 1] = g8
					out[o + 2] = b8
					out[o + 3] = a8
				}
			}
		}
	}
	return out
}

// Writes one pixel of the given format/type into a client buffer.
fn cap_pack_rgba(dst voidptr, pix int, format u32, typ u32, rgba [4]f32) {
	comps := cap_format_components(format)
	if comps == 0 {
		return
	}
	r := rgba[0]
	g := rgba[1]
	b := rgba[2]
	a := rgba[3]
	l := (r + g + b) / 3.0
	if typ == gl_unsigned_byte {
		br := color_to_u8(r)
		bg := color_to_u8(g)
		bb := color_to_u8(b)
		ba := color_to_u8(a)
		bl := color_to_u8(l)
		p := unsafe { &u8(dst) + pix * comps }
		unsafe {
			match format {
				gl_red {
					p[0] = br
				}
				gl_alpha {
					p[0] = ba
				}
				gl_luminance {
					p[0] = bl
				}
				cap_gl_luminance_alpha {
					p[0] = bl
					p[1] = ba
				}
				gl_rgb {
					p[0] = br
					p[1] = bg
					p[2] = bb
				}
				gl_rgba {
					p[0] = br
					p[1] = bg
					p[2] = bb
					p[3] = ba
				}
				cap_gl_bgr {
					p[0] = bb
					p[1] = bg
					p[2] = br
				}
				cap_gl_bgra {
					p[0] = bb
					p[1] = bg
					p[2] = br
					p[3] = ba
				}
				else {}
			}
		}
	} else {
		p := unsafe { &f32(dst) + pix * comps }
		unsafe {
			match format {
				gl_red {
					p[0] = r
				}
				gl_alpha {
					p[0] = a
				}
				gl_luminance {
					p[0] = l
				}
				cap_gl_luminance_alpha {
					p[0] = l
					p[1] = a
				}
				gl_rgb {
					p[0] = r
					p[1] = g
					p[2] = b
				}
				gl_rgba {
					p[0] = r
					p[1] = g
					p[2] = b
					p[3] = a
				}
				cap_gl_bgr {
					p[0] = b
					p[1] = g
					p[2] = r
				}
				cap_gl_bgra {
					p[0] = b
					p[1] = g
					p[2] = r
					p[3] = a
				}
				else {}
			}
		}
	}
}

// Reads an (w x h) region of the read buffer as normalized RGBA floats,
// mirroring glReadPixels (bottom-up rows, BGRA swap for BGRA surfaces).
fn cap_read_fb_rgba(x int, y int, w int, h int) ?[]f32 {
	if g_current_context == unsafe { nil } || g_read_surface == unsafe { nil } {
		return none
	}
	s := g_read_surface
	if x < 0 || y < 0 || x + w > s.width || y + h > s.height || w <= 0 || h <= 0 {
		return none
	}
	wait_surface(s) or { return none }
	buf := s.active_buffer()
	mapped := buf.map(false) or { return none }
	mut out := []f32{len: w * h * 4}
	unsafe {
		for row in 0 .. h {
			src_y := s.height - 1 - (y + row)
			srow := &u8(mapped) + u64(src_y) * u64(s.pitch) + u64(x) * 4
			for col in 0 .. w {
				off := col * 4
				mut r := f32(srow[off + 0])
				g := f32(srow[off + 1])
				mut b := f32(srow[off + 2])
				a := f32(srow[off + 3])
				if s.is_bgra {
					tmp := r
					r = b
					b = tmp
				}
				o := (row * w + col) * 4
				out[o] = r / 255.0
				out[o + 1] = g / 255.0
				out[o + 2] = b / 255.0
				out[o + 3] = a / 255.0
			}
		}
	}
	buf.unmap() or {}
	return out
}

fn cap_color_table_target(target u32) ?bool {
	// Returns false for real targets and true for proxy targets.
	return match target {
		cap_gl_color_table, cap_gl_post_convolution_color_table,
		cap_gl_post_color_matrix_color_table {
			false
		}
		cap_gl_proxy_color_table, cap_gl_proxy_post_convolution_color_table,
		cap_gl_proxy_post_color_matrix_color_table {
			true
		}
		else { none }
	}
}

// True only for the three non-proxy color-table targets.
fn cap_real_color_table_target(target u32) bool {
	t := cap_color_table_target(target) or { return false }
	return !t
}

fn cap_color_table(mut st CapState, target u32, proxy bool) &CapColorTable {
	if proxy {
		if t := st.proxy_tables[target] {
			return t
		}
	} else {
		if t := st.color_tables[target] {
			return t
		}
	}
	t := &CapColorTable{
		format: gl_rgba
		scale:  [f32(1), 1, 1, 1]!
	}
	if proxy {
		st.proxy_tables[target] = t
	} else {
		st.color_tables[target] = t
	}
	return t
}

fn cap_convolution_target(target u32) bool {
	return target == cap_gl_convolution_1d || target == cap_gl_convolution_2d || target == cap_gl_separable_2d
}

fn cap_convolution(mut st CapState, target u32) &CapConvolution {
	if c := st.convolutions[target] {
		return c
	}
	c := &CapConvolution{
		height:      1
		border_mode: cap_gl_reduce
		scale:       [f32(1), 1, 1, 1]!
	}
	st.convolutions[target] = c
	return c
}

@[export: 'glColorTable']
pub fn mv_gl_color_table(target u32, internalformat u32, width i32, format u32, typ u32, data voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	proxy := cap_color_table_target(target) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	if !cap_valid_internal_format(internalformat) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if width < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if width > cap_max_table_size {
		set_gl_error(cap_gl_table_too_large)
		return
	}
	mut st := cap_state()
	mut tbl := cap_color_table(mut st, target, proxy)
	tbl.format = internalformat
	tbl.width = int(width)
	if proxy {
		// Proxy targets validate and record format/width without holding data.
		tbl.data = []f32{}
		return
	}
	comps := cap_format_components(format)
	if comps == 0 || !cap_valid_type(typ) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if int(width) == 0 || data == unsafe { nil } {
		tbl.data = []f32{len: int(width) * 4}
		return
	}
	px := cap_unpack_rgba(data, int(width), 1, format, typ) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	tbl.data = px
}

fn cap_color_table_params(mut st CapState, target u32, pname u32, params voidptr, is_float bool) {
	proxy := cap_color_table_target(target) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut tbl := cap_color_table(mut st, target, proxy)
	match pname {
		cap_gl_color_table_scale {
			for i in 0 .. 4 {
				cap_write_param(params, i, is_float, tbl.scale[i])
			}
		}
		cap_gl_color_table_bias {
			for i in 0 .. 4 {
				cap_write_param(params, i, is_float, tbl.bias[i])
			}
		}
		cap_gl_color_table_format {
			cap_write_param(params, 0, is_float, f32(tbl.format))
		}
		cap_gl_color_table_width {
			cap_write_param(params, 0, is_float, f32(tbl.width))
		}
		cap_gl_color_table_red_size, cap_gl_color_table_green_size, cap_gl_color_table_blue_size,
		cap_gl_color_table_alpha_size, cap_gl_color_table_luminance_size,
		cap_gl_color_table_intensity_size {
			r, g, b, a, l, inten := cap_format_channel_sizes(tbl.format)
			v := match pname {
				cap_gl_color_table_red_size { r }
				cap_gl_color_table_green_size { g }
				cap_gl_color_table_blue_size { b }
				cap_gl_color_table_alpha_size { a }
				cap_gl_color_table_luminance_size { l }
				else { inten }
			}
			cap_write_param(params, 0, is_float, f32(v))
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

fn cap_write_param(params voidptr, idx int, is_float bool, v f32) {
	if is_float {
		unsafe {
			(&f32(params))[idx] = v
		}
	} else {
		unsafe {
			(&i32(params))[idx] = i32(v)
		}
	}
}

@[export: 'glColorTableParameterfv']
pub fn mv_gl_color_table_parameterfv(target u32, pname u32, params &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	mut st := cap_state()
	cap_set_table_params(mut st, target, pname, voidptr(params), true)
}

fn cap_set_table_params(mut st CapState, target u32, pname u32, params voidptr, is_float bool) {
	proxy := cap_color_table_target(target) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut tbl := cap_color_table(mut st, target, proxy)
	match pname {
		cap_gl_color_table_scale {
			for i in 0 .. 4 {
				tbl.scale[i] = cap_read_param(params, i, is_float)
			}
		}
		cap_gl_color_table_bias {
			for i in 0 .. 4 {
				tbl.bias[i] = cap_read_param(params, i, is_float)
			}
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

fn cap_read_param(params voidptr, idx int, is_float bool) f32 {
	if is_float {
		return unsafe { (&f32(params))[idx] }
	}
	return f32(unsafe { (&i32(params))[idx] })
}

@[export: 'glColorTableParameteriv']
pub fn mv_gl_color_table_parameteriv(target u32, pname u32, params &i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	mut st := cap_state()
	cap_set_table_params(mut st, target, pname, voidptr(params), false)
}

@[export: 'glGetColorTableParameterfv']
pub fn mv_gl_get_color_table_parameterfv(target u32, pname u32, params &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	mut st := cap_state()
	cap_color_table_params(mut st, target, pname, voidptr(params), true)
}

@[export: 'glGetColorTableParameteriv']
pub fn mv_gl_get_color_table_parameteriv(target u32, pname u32, params &i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	mut st := cap_state()
	cap_color_table_params(mut st, target, pname, voidptr(params), false)
}

@[export: 'glGetColorTable']
pub fn mv_gl_get_color_table(target u32, format u32, typ u32, data voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if !cap_real_color_table_target(target) {
		// Proxy targets are not queryable with glGetColorTable.
		set_gl_error(gl_invalid_enum)
		return
	}
	comps := cap_format_components(format)
	if comps == 0 || !cap_valid_type(typ) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if data == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut tblst := cap_state()
	mut tbl := cap_color_table(mut tblst, target, false)
	for p in 0 .. tbl.width {
		rgba := [tbl.data[p * 4], tbl.data[p * 4 + 1], tbl.data[p * 4 + 2], tbl.data[p * 4 + 3]]!
		cap_pack_rgba(data, p, format, typ, rgba)
	}
}

@[export: 'glColorSubTable']
pub fn mv_gl_color_sub_table(target u32, start i32, count i32, format u32, typ u32, data voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if !cap_real_color_table_target(target) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if start < 0 || count < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	comps := cap_format_components(format)
	if comps == 0 || !cap_valid_type(typ) {
		set_gl_error(gl_invalid_enum)
		return
	}
	mut tblst := cap_state()
	mut tbl := cap_color_table(mut tblst, target, false)
	if int(start) + int(count) > tbl.width {
		set_gl_error(gl_invalid_value)
		return
	}
	if count == 0 {
		return
	}
	if data == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	px := cap_unpack_rgba(data, int(count), 1, format, typ) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	for i, v in px {
		tbl.data[int(start) * 4 + i] = v
	}
}

@[export: 'glCopyColorTable']
pub fn mv_gl_copy_color_table(target u32, internalformat u32, x i32, y i32, width i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	proxy := cap_color_table_target(target) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	if !cap_valid_internal_format(internalformat) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if width < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if width > cap_max_table_size {
		set_gl_error(cap_gl_table_too_large)
		return
	}
	mut st := cap_state()
	mut tbl := cap_color_table(mut st, target, proxy)
	tbl.format = internalformat
	tbl.width = int(width)
	if proxy {
		tbl.data = []f32{}
		return
	}
	px := cap_read_fb_rgba(int(x), int(y), int(width), 1) or {
		set_gl_error(gl_invalid_value)
		return
	}
	tbl.data = px
}

@[export: 'glCopyColorSubTable']
pub fn mv_gl_copy_color_sub_table(target u32, start i32, x i32, y i32, width i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if !cap_real_color_table_target(target) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if start < 0 || width < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	mut tblst := cap_state()
	mut tbl := cap_color_table(mut tblst, target, false)
	if int(start) + int(width) > tbl.width {
		set_gl_error(gl_invalid_value)
		return
	}
	if width == 0 {
		return
	}
	px := cap_read_fb_rgba(int(x), int(y), int(width), 1) or {
		set_gl_error(gl_invalid_value)
		return
	}
	for i, v in px {
		tbl.data[int(start) * 4 + i] = v
	}
}

@[export: 'glConvolutionFilter1D']
pub fn mv_gl_convolution_filter1_d(target u32, internalformat u32, width i32, format u32, typ u32, data voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if !cap_convolution_target(target) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if !cap_valid_internal_format(internalformat) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if width < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if width > cap_max_filter_size {
		set_gl_error(cap_gl_table_too_large)
		return
	}
	comps := cap_format_components(format)
	if comps == 0 || !cap_valid_type(typ) {
		set_gl_error(gl_invalid_enum)
		return
	}
	mut cst := cap_state()
	mut c := cap_convolution(mut cst, target)
	c.width = int(width)
	c.height = 1
	if int(width) == 0 || data == unsafe { nil } {
		c.data = []f32{len: int(width) * 4}
		return
	}
	px := cap_unpack_rgba(data, int(width), 1, format, typ) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	c.data = px
}

@[export: 'glConvolutionFilter2D']
pub fn mv_gl_convolution_filter2_d(target u32, internalformat u32, width i32, height i32, format u32, typ u32, data voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if !cap_convolution_target(target) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if !cap_valid_internal_format(internalformat) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if width < 0 || height < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if width > cap_max_filter_size || height > cap_max_filter_size {
		set_gl_error(cap_gl_table_too_large)
		return
	}
	comps := cap_format_components(format)
	if comps == 0 || !cap_valid_type(typ) {
		set_gl_error(gl_invalid_enum)
		return
	}
	mut cst := cap_state()
	mut c := cap_convolution(mut cst, target)
	c.width = int(width)
	c.height = int(height)
	if int(width) == 0 || int(height) == 0 || data == unsafe { nil } {
		c.data = []f32{len: int(width) * int(height) * 4}
		return
	}
	px := cap_unpack_rgba(data, int(width), int(height), format, typ) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	c.data = px
}

fn cap_convolution_param(mut st CapState, target u32, pname u32, params voidptr, is_float bool) {
	if !cap_convolution_target(target) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut c := cap_convolution(mut st, target)
	match pname {
		cap_gl_convolution_border_mode {
			mode := cap_read_param(params, 0, is_float)
			m := u32(int(mode))
			if m != cap_gl_reduce && m != cap_gl_constant_border && m != cap_gl_replicate_border {
				set_gl_error(gl_invalid_enum)
				return
			}
			c.border_mode = m
		}
		cap_gl_convolution_filter_scale {
			for i in 0 .. 4 {
				c.scale[i] = cap_read_param(params, i, is_float)
			}
		}
		cap_gl_convolution_filter_bias {
			for i in 0 .. 4 {
				c.bias[i] = cap_read_param(params, i, is_float)
			}
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

fn cap_convolution_param_scalar(mut st CapState, target u32, pname u32, param f32) {
	if !cap_convolution_target(target) {
		set_gl_error(gl_invalid_enum)
		return
	}
	mut c := cap_convolution(mut st, target)
	match pname {
		cap_gl_convolution_border_mode {
			m := u32(int(param))
			if m != cap_gl_reduce && m != cap_gl_constant_border && m != cap_gl_replicate_border {
				set_gl_error(gl_invalid_enum)
				return
			}
			c.border_mode = m
		}
		cap_gl_convolution_filter_scale {
			for i in 0 .. 4 {
				c.scale[i] = param
			}
		}
		cap_gl_convolution_filter_bias {
			for i in 0 .. 4 {
				c.bias[i] = param
			}
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

@[export: 'glConvolutionParameterf']
pub fn mv_gl_convolution_parameterf(target u32, pname u32, param f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	mut st := cap_state()
	cap_convolution_param_scalar(mut st, target, pname, param)
}

@[export: 'glConvolutionParameterfv']
pub fn mv_gl_convolution_parameterfv(target u32, pname u32, params &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	mut st := cap_state()
	cap_convolution_param(mut st, target, pname, voidptr(params), true)
}

@[export: 'glConvolutionParameteri']
pub fn mv_gl_convolution_parameteri(target u32, pname u32, param i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	mut st := cap_state()
	cap_convolution_param_scalar(mut st, target, pname, f32(param))
}

@[export: 'glConvolutionParameteriv']
pub fn mv_gl_convolution_parameteriv(target u32, pname u32, params &i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	mut st := cap_state()
	cap_convolution_param(mut st, target, pname, voidptr(params), false)
}

@[export: 'glCopyConvolutionFilter1D']
pub fn mv_gl_copy_convolution_filter1_d(target u32, internalformat u32, x i32, y i32, width i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if !cap_convolution_target(target) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if !cap_valid_internal_format(internalformat) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if width < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if width > cap_max_filter_size {
		set_gl_error(cap_gl_table_too_large)
		return
	}
	mut cst := cap_state()
	mut c := cap_convolution(mut cst, target)
	c.width = int(width)
	c.height = 1
	px := cap_read_fb_rgba(int(x), int(y), int(width), 1) or {
		set_gl_error(gl_invalid_value)
		return
	}
	c.data = px
}

@[export: 'glCopyConvolutionFilter2D']
pub fn mv_gl_copy_convolution_filter2_d(target u32, internalformat u32, x i32, y i32, width i32, height i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if !cap_convolution_target(target) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if !cap_valid_internal_format(internalformat) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if width < 0 || height < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if width > cap_max_filter_size || height > cap_max_filter_size {
		set_gl_error(cap_gl_table_too_large)
		return
	}
	mut cst := cap_state()
	mut c := cap_convolution(mut cst, target)
	c.width = int(width)
	c.height = int(height)
	px := cap_read_fb_rgba(int(x), int(y), int(width), int(height)) or {
		set_gl_error(gl_invalid_value)
		return
	}
	c.data = px
}

@[export: 'glSeparableFilter2D']
pub fn mv_gl_separable_filter2_d(target u32, internalformat u32, width i32, height i32, format u32, typ u32, row voidptr, column voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != cap_gl_separable_2d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if !cap_valid_internal_format(internalformat) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if width < 0 || height < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if width > cap_max_filter_size || height > cap_max_filter_size {
		set_gl_error(cap_gl_table_too_large)
		return
	}
	comps := cap_format_components(format)
	if comps == 0 || !cap_valid_type(typ) {
		set_gl_error(gl_invalid_enum)
		return
	}
	mut cst := cap_state()
	mut c := cap_convolution(mut cst, target)
	c.width = int(width)
	c.height = int(height)
	c.data = []f32{}
	if int(width) == 0 || row == unsafe { nil } {
		c.row = []f32{len: int(width) * 4}
	} else {
		c.row = cap_unpack_rgba(row, int(width), 1, format, typ) or {
			set_gl_error(gl_invalid_enum)
			return
		}
	}
	if int(height) == 0 || column == unsafe { nil } {
		c.column = []f32{len: int(height) * 4}
	} else {
		// The column filter is a one-wide, height-tall image.
		c.column = cap_unpack_rgba(column, 1, int(height), format, typ) or {
			set_gl_error(gl_invalid_enum)
			return
		}
	}
}

@[export: 'glHistogram']
pub fn mv_gl_histogram(target u32, width i32, internalformat u32, sink u8) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != cap_gl_histogram && target != cap_gl_proxy_histogram {
		set_gl_error(gl_invalid_enum)
		return
	}
	if !cap_valid_internal_format(internalformat) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if width < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if width > cap_max_table_size {
		set_gl_error(cap_gl_table_too_large)
		return
	}
	if width > 0 && (width & (width - 1)) != 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	mut st := cap_state()
	proxy := target == cap_gl_proxy_histogram
	mut h := if proxy { st.proxy_histogram } else { st.histogram }
	h.width = int(width)
	h.format = internalformat
	h.sink = sink != 0
	if !proxy {
		h.counts = []f32{len: int(width) * 4}
	}
}

@[export: 'glResetHistogram']
pub fn mv_gl_reset_histogram(target u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != cap_gl_histogram {
		set_gl_error(gl_invalid_enum)
		return
	}
	mut h := cap_state().histogram
	for i in 0 .. h.counts.len {
		h.counts[i] = 0.0
	}
}

@[export: 'glMinmax']
pub fn mv_gl_minmax(target u32, internalformat u32, sink u8) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != cap_gl_minmax {
		set_gl_error(gl_invalid_enum)
		return
	}
	if !cap_valid_internal_format(internalformat) {
		set_gl_error(gl_invalid_enum)
		return
	}
	mut mm := cap_state().minmax
	mm.format = internalformat
	mm.sink = sink != 0
	cap_reset_minmax()
}

fn cap_reset_minmax() {
	mut mm := cap_state().minmax
	mm.min_v = [f32(1), 1, 1, 1]!
	mm.max_v = [f32(0), 0, 0, 0]!
}

@[export: 'glResetMinmax']
pub fn mv_gl_reset_minmax(target u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if target != cap_gl_minmax {
		set_gl_error(gl_invalid_enum)
		return
	}
	cap_reset_minmax()
}

@[export: 'glGetConvolutionFilter']
pub fn mv_gl_get_convolution_filter(target u32, format u32, typ u32, image voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != cap_gl_convolution_1d && target != cap_gl_convolution_2d {
		set_gl_error(gl_invalid_enum)
		return
	}
	comps := cap_format_components(format)
	if comps == 0 || !cap_valid_type(typ) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if image == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut cst := cap_state()
	mut c := cap_convolution(mut cst, target)
	for p in 0 .. c.width * c.height {
		o := p * 4
		rgba := [c.data[o], c.data[o + 1], c.data[o + 2], c.data[o + 3]]!
		cap_pack_rgba(image, p, format, typ, rgba)
	}
}

fn cap_convolution_params(mut st CapState, target u32, pname u32, params voidptr, is_float bool) {
	if !cap_convolution_target(target) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut c := cap_convolution(mut st, target)
	match pname {
		cap_gl_convolution_width {
			cap_write_param(params, 0, is_float, f32(c.width))
		}
		cap_gl_convolution_height {
			cap_write_param(params, 0, is_float, f32(c.height))
		}
		cap_gl_convolution_border_mode {
			cap_write_param(params, 0, is_float, f32(c.border_mode))
		}
		cap_gl_convolution_filter_scale {
			for i in 0 .. 4 {
				cap_write_param(params, i, is_float, c.scale[i])
			}
		}
		cap_gl_convolution_filter_bias {
			for i in 0 .. 4 {
				cap_write_param(params, i, is_float, c.bias[i])
			}
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

@[export: 'glGetConvolutionParameterfv']
pub fn mv_gl_get_convolution_parameterfv(target u32, pname u32, params &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	mut st := cap_state()
	cap_convolution_params(mut st, target, pname, voidptr(params), true)
}

@[export: 'glGetConvolutionParameteriv']
pub fn mv_gl_get_convolution_parameteriv(target u32, pname u32, params &i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	mut st := cap_state()
	cap_convolution_params(mut st, target, pname, voidptr(params), false)
}

@[export: 'glGetHistogram']
pub fn mv_gl_get_histogram(target u32, reset u8, format u32, typ u32, values voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != cap_gl_histogram {
		set_gl_error(gl_invalid_enum)
		return
	}
	comps := cap_format_components(format)
	if comps == 0 || !cap_valid_type(typ) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if values == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut h := cap_state().histogram
	for p in 0 .. h.width {
		o := p * 4
		rgba := [h.counts[o], h.counts[o + 1], h.counts[o + 2], h.counts[o + 3]]!
		cap_pack_rgba(values, p, format, typ, rgba)
	}
	if reset != 0 {
		for i in 0 .. h.counts.len {
			h.counts[i] = 0.0
		}
	}
}

fn cap_histogram_params(st &CapState, target u32, pname u32, params voidptr, is_float bool) {
	if target != cap_gl_histogram && target != cap_gl_proxy_histogram {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	h := if target == cap_gl_proxy_histogram { st.proxy_histogram } else { st.histogram }
	match pname {
		cap_gl_histogram_width {
			cap_write_param(params, 0, is_float, f32(h.width))
		}
		cap_gl_histogram_format {
			cap_write_param(params, 0, is_float, f32(h.format))
		}
		cap_gl_histogram_red_size, cap_gl_histogram_green_size, cap_gl_histogram_blue_size,
		cap_gl_histogram_alpha_size, cap_gl_histogram_luminance_size {
			r, g, b, a, l, _ := cap_format_channel_sizes(h.format)
			v := match pname {
				cap_gl_histogram_red_size { r }
				cap_gl_histogram_green_size { g }
				cap_gl_histogram_blue_size { b }
				cap_gl_histogram_alpha_size { a }
				else { l }
			}
			cap_write_param(params, 0, is_float, f32(v))
		}
		cap_gl_histogram_sink {
			cap_write_param(params, 0, is_float, if h.sink { f32(1) } else { f32(0) })
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

@[export: 'glGetHistogramParameterfv']
pub fn mv_gl_get_histogram_parameterfv(target u32, pname u32, params &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	cap_histogram_params(cap_state(), target, pname, voidptr(params), true)
}

@[export: 'glGetHistogramParameteriv']
pub fn mv_gl_get_histogram_parameteriv(target u32, pname u32, params &i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	cap_histogram_params(cap_state(), target, pname, voidptr(params), false)
}

@[export: 'glGetMinmax']
pub fn mv_gl_get_minmax(target u32, reset u8, format u32, typ u32, values voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != cap_gl_minmax {
		set_gl_error(gl_invalid_enum)
		return
	}
	comps := cap_format_components(format)
	if comps == 0 || !cap_valid_type(typ) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if values == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mut mm := cap_state().minmax
	cap_pack_rgba(values, 0, format, typ, mm.min_v)
	cap_pack_rgba(values, 1, format, typ, mm.max_v)
	if reset != 0 {
		cap_reset_minmax()
	}
}

fn cap_minmax_params(st &CapState, target u32, pname u32, params voidptr, is_float bool) {
	if target != cap_gl_minmax {
		set_gl_error(gl_invalid_enum)
		return
	}
	if params == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mm := st.minmax
	match pname {
		cap_gl_minmax_format {
			cap_write_param(params, 0, is_float, f32(mm.format))
		}
		cap_gl_minmax_sink {
			cap_write_param(params, 0, is_float, if mm.sink { f32(1) } else { f32(0) })
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

@[export: 'glGetMinmaxParameterfv']
pub fn mv_gl_get_minmax_parameterfv(target u32, pname u32, params &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	cap_minmax_params(cap_state(), target, pname, voidptr(params), true)
}

@[export: 'glGetMinmaxParameteriv']
pub fn mv_gl_get_minmax_parameteriv(target u32, pname u32, params &i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	cap_minmax_params(cap_state(), target, pname, voidptr(params), false)
}

@[export: 'glGetSeparableFilter']
pub fn mv_gl_get_separable_filter(target u32, format u32, typ u32, row voidptr, column voidptr, span voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != cap_gl_separable_2d {
		set_gl_error(gl_invalid_enum)
		return
	}
	comps := cap_format_components(format)
	if comps == 0 || !cap_valid_type(typ) {
		set_gl_error(gl_invalid_enum)
		return
	}
	if row == unsafe { nil } || column == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	// span is unused for glGetSeparableFilter.
	_ = span
	mut cst := cap_state()
	mut c := cap_convolution(mut cst, target)
	for p in 0 .. c.width {
		rgba := [c.row[p * 4], c.row[p * 4 + 1], c.row[p * 4 + 2], c.row[p * 4 + 3]]!
		cap_pack_rgba(row, p, format, typ, rgba)
	}
	for p in 0 .. c.height {
		rgba := [c.column[p * 4], c.column[p * 4 + 1], c.column[p * 4 + 2], c.column[p * 4 + 3]]!
		cap_pack_rgba(column, p, format, typ, rgba)
	}
}

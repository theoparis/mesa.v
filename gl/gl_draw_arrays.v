module gl

// Immediate-mode vertex/color/normal/texcoord entry points (the `*v` variants),
// client array pointers for attributes the gen9 pipeline does not consume,
// raster position state and selection/feedback/name-stack object state.
//
// Hardware reality notes:
// - The gen9 pipeline only renders triangles, so glRect decomposes into two
//   triangles through the same submit_primitives path glEnd uses.
// - There is no lighting or depth/stencil, so glNormal* only records the
//   current normal.
// - There is no pixel path, so glBitmap advances the raster position without
//   drawing the 1-bit mask.
// - Selection and feedback never generate hits or vertices: glRenderMode
//   reports zero hits for GL_SELECT and the number of floats written (only
//   glPassThrough writes) for GL_FEEDBACK. The buffers themselves are real
//   object state so clients can drive the machinery without crashing us.

const da_gl_render = u32(0x1c00)
const da_gl_feedback = u32(0x1c02)
const da_gl_select = u32(0x1c03)
const da_gl_stack_overflow = u32(0x0503)
const da_gl_stack_underflow = u32(0x0504)
const da_gl_byte = u32(0x1400)
const da_gl_short = u32(0x1402)
const da_gl_unsigned_short = u32(0x1403)
const da_gl_int = u32(0x1404)
const da_gl_unsigned_int = u32(0x1405)
const da_gl_double = u32(0x140a)
const da_gl_2d = u32(0x0600)
const da_gl_3d = u32(0x0601)
const da_gl_3d_color = u32(0x0602)
const da_gl_3d_color_texture = u32(0x0603)
const da_gl_4d_color_texture = u32(0x0604)
const da_gl_pass_through_token = u32(0x0700)
const da_max_name_stack_depth = 64

struct DaRasterPos {
mut:
	x     f32
	y     f32
	z     f32
	w     f32
	valid bool
}

// Current normal (recorded state; lighting is not implemented).
__global g_da_normal = [f32(0), 0, 1]!
__global g_da_edge_flag = true
// Client-side array pointers for attributes the pipeline ignores.
__global g_da_normal_type = u32(0)
__global g_da_normal_stride = i32(0)
__global g_da_normal_ptr = voidptr(unsafe { nil })
__global g_da_index_type = u32(0)
__global g_da_index_stride = i32(0)
__global g_da_index_ptr = voidptr(unsafe { nil })
__global g_da_edge_stride = i32(0)
__global g_da_edge_ptr = voidptr(unsafe { nil })
// Raster position: modelview+projection transformed last raster position.
__global g_da_raster_pos = DaRasterPos{}
// Selection state.
__global g_da_render_mode = u32(0x1c00) // GL_RENDER
__global g_da_select_size = i32(0)
__global g_da_select_ptr = voidptr(unsafe { nil })
__global g_da_select_hits = i32(0)
// Feedback state.
__global g_da_feedback_size = i32(0)
__global g_da_feedback_type = u32(0)
__global g_da_feedback_ptr = voidptr(unsafe { nil })
__global g_da_feedback_count = i32(0)
__global g_da_feedback_overflow = false
__global g_da_name_stack = []u32{}

// GL component conversions: unsigned values map linearly over [0,1], signed
// values over [-1,1] with the midpoint at zero; float passes through and is
// clamped when consumed.
fn da_color_from_byte(c i8) f32 {
	return (f32(c) * 2.0 + 1.0) / 255.0
}

fn da_color_from_short(c i16) f32 {
	return (f32(c) * 2.0 + 1.0) / 65535.0
}

fn da_color_from_int(c i32) f32 {
	return f32(c) / 2147483647.0
}

fn da_color_from_ubyte(c u8) f32 {
	return f32(c) / 255.0
}

fn da_color_from_ushort(c u16) f32 {
	return f32(c) / 65535.0
}

fn da_color_from_uint(c u32) f32 {
	return f32(c) / 4294967295.0
}

// da_set_raster_pos transforms (x, y, z, w) by modelview*projection and
// records it as the current raster position. GL_INVALID_OPERATION inside
// glBegin/glEnd; an out-of-clip-volume position just invalidates it.
fn da_set_raster_pos(x f32, y f32, z f32, w f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	mvp := mul_mat4(ctx.projection, ctx.modelview)
	cx, cy, cz, cw := transform_vec4(mvp, x, y, z, w)
	valid := cw > 0.0 && cx >= -cw && cx <= cw && cy >= -cw && cy <= cw
		&& cz >= -cw && cz <= cw
	g_da_raster_pos = DaRasterPos{
		x:     cx
		y:     cy
		z:     cz
		w:     cw
		valid: valid
	}
}

// da_draw_rect renders the rectangle (x1, y1)-(x2, y2) as two triangles via
// the shared triangle submission path. glRect is not allowed inside a
// glBegin/glEnd pair.
fn da_draw_rect(x1 f32, y1 f32, x2 f32, y2 f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	xs := [x1, x2, x2, x1]!
	ys := [y1, y1, y2, y2]!
	order := [0, 1, 2, 0, 2, 3]!
	mut verts := []GlVertex{cap: 6}
	for i in order {
		verts << GlVertex{
			x: xs[i]
			y: ys[i]
			z: 0.0
			w: 1.0
			r: ctx.color[0]
			g: ctx.color[1]
			b: ctx.color[2]
			a: ctx.color[3]
			u: ctx.texcoord[0]
			v: ctx.texcoord[1]
		}
	}
	submit_primitives(mut ctx, gl_triangles, verts)
}

// --- glColor*v: set the current color; legal inside and outside glBegin ---

@[export: 'glColor3bv']
pub fn mv_gl_color3bv(v &i8) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	mv_gl_color3f(da_color_from_byte(c0), da_color_from_byte(c1), da_color_from_byte(c2))
}

@[export: 'glColor3dv']
pub fn mv_gl_color3dv(v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	mv_gl_color3f(f32(c0), f32(c1), f32(c2))
}

@[export: 'glColor3fv']
pub fn mv_gl_color3fv(v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	mv_gl_color3f(c0, c1, c2)
}

@[export: 'glColor3iv']
pub fn mv_gl_color3iv(v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	mv_gl_color3f(da_color_from_int(c0), da_color_from_int(c1), da_color_from_int(c2))
}

@[export: 'glColor3sv']
pub fn mv_gl_color3sv(v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	mv_gl_color3f(da_color_from_short(c0), da_color_from_short(c1), da_color_from_short(c2))
}

@[export: 'glColor3ubv']
pub fn mv_gl_color3ubv(v &u8) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	mv_gl_color3f(da_color_from_ubyte(c0), da_color_from_ubyte(c1), da_color_from_ubyte(c2))
}

@[export: 'glColor3uiv']
pub fn mv_gl_color3uiv(v &u32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	mv_gl_color3f(da_color_from_uint(c0), da_color_from_uint(c1), da_color_from_uint(c2))
}

@[export: 'glColor3usv']
pub fn mv_gl_color3usv(v &u16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	mv_gl_color3f(da_color_from_ushort(c0), da_color_from_ushort(c1), da_color_from_ushort(c2))
}

@[export: 'glColor4bv']
pub fn mv_gl_color4bv(v &i8) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	c3 := unsafe { v[3] }
	mv_gl_color4f(da_color_from_byte(c0), da_color_from_byte(c1), da_color_from_byte(c2),
		da_color_from_byte(c3))
}

@[export: 'glColor4dv']
pub fn mv_gl_color4dv(v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	c3 := unsafe { v[3] }
	mv_gl_color4f(f32(c0), f32(c1), f32(c2), f32(c3))
}

@[export: 'glColor4fv']
pub fn mv_gl_color4fv(v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	c3 := unsafe { v[3] }
	mv_gl_color4f(c0, c1, c2, c3)
}

@[export: 'glColor4iv']
pub fn mv_gl_color4iv(v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	c3 := unsafe { v[3] }
	mv_gl_color4f(da_color_from_int(c0), da_color_from_int(c1), da_color_from_int(c2),
		da_color_from_int(c3))
}

@[export: 'glColor4sv']
pub fn mv_gl_color4sv(v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	c3 := unsafe { v[3] }
	mv_gl_color4f(da_color_from_short(c0), da_color_from_short(c1), da_color_from_short(c2),
		da_color_from_short(c3))
}

@[export: 'glColor4ubv']
pub fn mv_gl_color4ubv(v &u8) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	c3 := unsafe { v[3] }
	mv_gl_color4f(da_color_from_ubyte(c0), da_color_from_ubyte(c1), da_color_from_ubyte(c2),
		da_color_from_ubyte(c3))
}

@[export: 'glColor4uiv']
pub fn mv_gl_color4uiv(v &u32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	c3 := unsafe { v[3] }
	mv_gl_color4f(da_color_from_uint(c0), da_color_from_uint(c1), da_color_from_uint(c2),
		da_color_from_uint(c3))
}

@[export: 'glColor4usv']
pub fn mv_gl_color4usv(v &u16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	c3 := unsafe { v[3] }
	mv_gl_color4f(da_color_from_ushort(c0), da_color_from_ushort(c1), da_color_from_ushort(c2),
		da_color_from_ushort(c3))
}

// --- glVertex*v: require an active glBegin/glEnd pair ---

@[export: 'glVertex2dv']
pub fn mv_gl_vertex2dv(v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	mv_gl_vertex2f(f32(x), f32(y))
}

@[export: 'glVertex2fv']
pub fn mv_gl_vertex2fv(v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	mv_gl_vertex2f(x, y)
}

@[export: 'glVertex2iv']
pub fn mv_gl_vertex2iv(v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	mv_gl_vertex2f(f32(x), f32(y))
}

@[export: 'glVertex2sv']
pub fn mv_gl_vertex2sv(v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	mv_gl_vertex2f(f32(x), f32(y))
}

@[export: 'glVertex3dv']
pub fn mv_gl_vertex3dv(v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	mv_gl_vertex3f(f32(x), f32(y), f32(z))
}

@[export: 'glVertex3fv']
pub fn mv_gl_vertex3fv(v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	mv_gl_vertex3f(x, y, z)
}

@[export: 'glVertex3iv']
pub fn mv_gl_vertex3iv(v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	mv_gl_vertex3f(f32(x), f32(y), f32(z))
}

@[export: 'glVertex3sv']
pub fn mv_gl_vertex3sv(v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	mv_gl_vertex3f(f32(x), f32(y), f32(z))
}

@[export: 'glVertex4dv']
pub fn mv_gl_vertex4dv(v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	w := unsafe { v[3] }
	mv_gl_vertex4f(f32(x), f32(y), f32(z), f32(w))
}

@[export: 'glVertex4fv']
pub fn mv_gl_vertex4fv(v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	w := unsafe { v[3] }
	mv_gl_vertex4f(x, y, z, w)
}

@[export: 'glVertex4iv']
pub fn mv_gl_vertex4iv(v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	w := unsafe { v[3] }
	mv_gl_vertex4f(f32(x), f32(y), f32(z), f32(w))
}

@[export: 'glVertex4sv']
pub fn mv_gl_vertex4sv(v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	w := unsafe { v[3] }
	mv_gl_vertex4f(f32(x), f32(y), f32(z), f32(w))
}

// --- glTexCoord*v: set the current texture coordinate (u, v only) ---
// glTexCoord1 sets t=0; the r/q components of the 3/4 variants are ignored
// (projective texturing is not supported by the pipeline).

@[export: 'glTexCoord1dv']
pub fn mv_gl_tex_coord1dv(v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(f32(unsafe { v[0] }), 0.0)
}

@[export: 'glTexCoord1fv']
pub fn mv_gl_tex_coord1fv(v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(unsafe { v[0] }, 0.0)
}

@[export: 'glTexCoord1iv']
pub fn mv_gl_tex_coord1iv(v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(f32(unsafe { v[0] }), 0.0)
}

@[export: 'glTexCoord1sv']
pub fn mv_gl_tex_coord1sv(v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(f32(unsafe { v[0] }), 0.0)
}

@[export: 'glTexCoord2dv']
pub fn mv_gl_tex_coord2dv(v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glTexCoord2fv']
pub fn mv_gl_tex_coord2fv(v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(unsafe { v[0] }, unsafe { v[1] })
}

@[export: 'glTexCoord2iv']
pub fn mv_gl_tex_coord2iv(v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glTexCoord2sv']
pub fn mv_gl_tex_coord2sv(v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glTexCoord3dv']
pub fn mv_gl_tex_coord3dv(v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glTexCoord3fv']
pub fn mv_gl_tex_coord3fv(v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(unsafe { v[0] }, unsafe { v[1] })
}

@[export: 'glTexCoord3iv']
pub fn mv_gl_tex_coord3iv(v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glTexCoord3sv']
pub fn mv_gl_tex_coord3sv(v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glTexCoord4dv']
pub fn mv_gl_tex_coord4dv(v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glTexCoord4fv']
pub fn mv_gl_tex_coord4fv(v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(unsafe { v[0] }, unsafe { v[1] })
}

@[export: 'glTexCoord4iv']
pub fn mv_gl_tex_coord4iv(v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

@[export: 'glTexCoord4sv']
pub fn mv_gl_tex_coord4sv(v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	mv_gl_tex_coord2f(f32(unsafe { v[0] }), f32(unsafe { v[1] }))
}

// --- glNormal3*v: record the current normal (accepted state) ---
@[export: 'glNormal3f']
pub fn mv_gl_normal3f(nx f32, ny f32, nz f32) {
	g_da_normal = [nx, ny, nz]!
}

@[export: 'glNormal3bv']
pub fn mv_gl_normal3bv(v &i8) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	g_da_normal = [da_color_from_byte(c0), da_color_from_byte(c1), da_color_from_byte(c2)]!
}

@[export: 'glNormal3dv']
pub fn mv_gl_normal3dv(v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	g_da_normal = [f32(c0), f32(c1), f32(c2)]!
}

@[export: 'glNormal3fv']
pub fn mv_gl_normal3fv(v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	g_da_normal = [c0, c1, c2]!
}

@[export: 'glNormal3iv']
pub fn mv_gl_normal3iv(v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	g_da_normal = [da_color_from_int(c0), da_color_from_int(c1), da_color_from_int(c2)]!
}

@[export: 'glNormal3sv']
pub fn mv_gl_normal3sv(v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	c0 := unsafe { v[0] }
	c1 := unsafe { v[1] }
	c2 := unsafe { v[2] }
	g_da_normal = [da_color_from_short(c0), da_color_from_short(c1), da_color_from_short(c2)]!
}

// --- glRasterPos*v: transform and record the raster position ---

@[export: 'glRasterPos2dv']
pub fn mv_gl_raster_pos2dv(v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	da_set_raster_pos(f32(x), f32(y), 0.0, 1.0)
}

@[export: 'glRasterPos2fv']
pub fn mv_gl_raster_pos2fv(v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	da_set_raster_pos(x, y, 0.0, 1.0)
}

@[export: 'glRasterPos2iv']
pub fn mv_gl_raster_pos2iv(v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	da_set_raster_pos(f32(x), f32(y), 0.0, 1.0)
}

@[export: 'glRasterPos2sv']
pub fn mv_gl_raster_pos2sv(v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	da_set_raster_pos(f32(x), f32(y), 0.0, 1.0)
}

@[export: 'glRasterPos3dv']
pub fn mv_gl_raster_pos3dv(v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	da_set_raster_pos(f32(x), f32(y), f32(z), 1.0)
}

@[export: 'glRasterPos3fv']
pub fn mv_gl_raster_pos3fv(v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	da_set_raster_pos(x, y, z, 1.0)
}

@[export: 'glRasterPos3iv']
pub fn mv_gl_raster_pos3iv(v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	da_set_raster_pos(f32(x), f32(y), f32(z), 1.0)
}

@[export: 'glRasterPos3sv']
pub fn mv_gl_raster_pos3sv(v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	da_set_raster_pos(f32(x), f32(y), f32(z), 1.0)
}

@[export: 'glRasterPos4dv']
pub fn mv_gl_raster_pos4dv(v &f64) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	w := unsafe { v[3] }
	da_set_raster_pos(f32(x), f32(y), f32(z), f32(w))
}

@[export: 'glRasterPos4fv']
pub fn mv_gl_raster_pos4fv(v &f32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	w := unsafe { v[3] }
	da_set_raster_pos(x, y, z, w)
}

@[export: 'glRasterPos4iv']
pub fn mv_gl_raster_pos4iv(v &i32) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	w := unsafe { v[3] }
	da_set_raster_pos(f32(x), f32(y), f32(z), f32(w))
}

@[export: 'glRasterPos4sv']
pub fn mv_gl_raster_pos4sv(v &i16) {
	if v == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x := unsafe { v[0] }
	y := unsafe { v[1] }
	z := unsafe { v[2] }
	w := unsafe { v[3] }
	da_set_raster_pos(f32(x), f32(y), f32(z), f32(w))
}

// --- glRect*v: two triangles, outside glBegin/glEnd only ---

@[export: 'glRectdv']
pub fn mv_gl_rectdv(v1 &f64, v2 &f64) {
	if v1 == unsafe { nil } || v2 == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x1 := unsafe { v1[0] }
	y1 := unsafe { v1[1] }
	x2 := unsafe { v2[0] }
	y2 := unsafe { v2[1] }
	da_draw_rect(f32(x1), f32(y1), f32(x2), f32(y2))
}

@[export: 'glRectfv']
pub fn mv_gl_rectfv(v1 &f32, v2 &f32) {
	if v1 == unsafe { nil } || v2 == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x1 := unsafe { v1[0] }
	y1 := unsafe { v1[1] }
	x2 := unsafe { v2[0] }
	y2 := unsafe { v2[1] }
	da_draw_rect(x1, y1, x2, y2)
}

@[export: 'glRectiv']
pub fn mv_gl_rectiv(v1 &i32, v2 &i32) {
	if v1 == unsafe { nil } || v2 == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x1 := unsafe { v1[0] }
	y1 := unsafe { v1[1] }
	x2 := unsafe { v2[0] }
	y2 := unsafe { v2[1] }
	da_draw_rect(f32(x1), f32(y1), f32(x2), f32(y2))
}

@[export: 'glRectsv']
pub fn mv_gl_rectsv(v1 &i16, v2 &i16) {
	if v1 == unsafe { nil } || v2 == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	x1 := unsafe { v1[0] }
	y1 := unsafe { v1[1] }
	x2 := unsafe { v2[0] }
	y2 := unsafe { v2[1] }
	da_draw_rect(f32(x1), f32(y1), f32(x2), f32(y2))
}

// --- glBitmap: raster-position state; no pixel path on gen9 ---

@[export: 'glBitmap']
pub fn mv_gl_bitmap(width i32, height i32, xorig f32, yorig f32, xmove f32, ymove f32, bitmap voidptr) {
	_ = xorig
	_ = yorig
	_ = bitmap
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if width < 0 || height < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if !g_da_raster_pos.valid {
		// Invalid raster position: glBitmap is a silent no-op per spec.
		return
	}
	// The gen9 pipeline has no 1-bit mask path, so the bitmap itself is not
	// rendered; the raster position still advances as the spec requires.
	g_da_raster_pos.x += xmove
	g_da_raster_pos.y += ymove
}

// --- edge flag / index / normal client arrays (accepted state) ---

@[export: 'glEdgeFlagv']
pub fn mv_gl_edge_flagv(flag &u8) {
	if flag == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	g_da_edge_flag = unsafe { flag[0] } != 0
}

@[export: 'glEdgeFlagPointer']
pub fn mv_gl_edge_flag_pointer(stride i32, ptr voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if stride < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	g_da_edge_stride = stride
	g_da_edge_ptr = ptr
}

@[export: 'glIndexPointer']
pub fn mv_gl_index_pointer(typ u32, stride i32, ptr voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if stride < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	match typ {
		da_gl_short, da_gl_int, gl_float, da_gl_double {
			g_da_index_type = typ
			g_da_index_stride = stride
			g_da_index_ptr = ptr
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

@[export: 'glNormalPointer']
pub fn mv_gl_normal_pointer(typ u32, stride i32, ptr voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if stride < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	match typ {
		da_gl_byte, da_gl_short, da_gl_int, gl_float, da_gl_double {
			g_da_normal_type = typ
			g_da_normal_stride = stride
			g_da_normal_ptr = ptr
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

// --- selection / feedback machinery ---
// The pipeline never produces selection hits or feedback vertices; the buffers
// are recorded so the mode switches behave per spec.

@[export: 'glSelectBuffer']
pub fn mv_gl_select_buffer(size i32, buffer &u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if size < 0 || (size > 0 && buffer == unsafe { nil }) {
		set_gl_error(gl_invalid_value)
		return
	}
	if g_da_render_mode == da_gl_select {
		set_gl_error(gl_invalid_operation)
		return
	}
	g_da_select_size = size
	g_da_select_ptr = voidptr(buffer)
}

@[export: 'glFeedbackBuffer']
pub fn mv_gl_feedback_buffer(size i32, typ u32, buffer &f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if size < 0 || buffer == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	match typ {
		da_gl_2d, da_gl_3d, da_gl_3d_color, da_gl_3d_color_texture, da_gl_4d_color_texture {}
		else {
			set_gl_error(gl_invalid_enum)
			return
		}
	}
	if g_da_render_mode == da_gl_feedback {
		set_gl_error(gl_invalid_operation)
		return
	}
	g_da_feedback_size = size
	g_da_feedback_type = typ
	g_da_feedback_ptr = voidptr(buffer)
	g_da_feedback_count = 0
	g_da_feedback_overflow = false
}

@[export: 'glRenderMode']
pub fn mv_gl_render_mode(mode u32) i32 {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return 0
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return 0
	}
	if mode != da_gl_render && mode != da_gl_select && mode != da_gl_feedback {
		set_gl_error(gl_invalid_enum)
		return 0
	}
	if mode != g_da_render_mode {
		if mode == da_gl_select && g_da_select_size <= 0 {
			set_gl_error(gl_invalid_operation)
			return 0
		}
		if mode == da_gl_feedback && g_da_feedback_size <= 0 {
			set_gl_error(gl_invalid_operation)
			return 0
		}
		// Return value: hit count for leaving selection, float count for
		// leaving feedback (negated buffer size on overflow) — both zero
		// because this pipeline generates no hits or feedback vertices.
		mut retval := 0
		if g_da_render_mode == da_gl_select {
			retval = g_da_select_hits
			g_da_select_hits = 0
		} else if g_da_render_mode == da_gl_feedback {
			retval = if g_da_feedback_overflow { -g_da_feedback_size } else { g_da_feedback_count }
			g_da_feedback_count = 0
			g_da_feedback_overflow = false
		}
		g_da_render_mode = mode
		return retval
	}
	return 0
}

@[export: 'glPassThrough']
pub fn mv_gl_pass_through(token f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if g_da_render_mode != da_gl_feedback {
		return
	}
	if g_da_feedback_ptr == unsafe { nil } || g_da_feedback_overflow {
		return
	}
	if g_da_feedback_count + 2 > g_da_feedback_size {
		g_da_feedback_overflow = true
		return
	}
	p := unsafe { &f32(g_da_feedback_ptr) }
	unsafe {
		p[g_da_feedback_count] = f32(da_gl_pass_through_token)
		p[g_da_feedback_count + 1] = token
	}
	g_da_feedback_count += 2
}

// --- name stack (selection object state) ---

@[export: 'glInitNames']
pub fn mv_gl_init_names() {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	g_da_name_stack = []
}

@[export: 'glLoadName']
pub fn mv_gl_load_name(name u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if g_da_render_mode != da_gl_select {
		return
	}
	if g_da_name_stack.len == 0 {
		set_gl_error(gl_invalid_operation)
		return
	}
	g_da_name_stack[g_da_name_stack.len - 1] = name
}

@[export: 'glPushName']
pub fn mv_gl_push_name(name u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if g_da_render_mode != da_gl_select {
		return
	}
	if g_da_name_stack.len >= da_max_name_stack_depth {
		set_gl_error(da_gl_stack_overflow)
		return
	}
	g_da_name_stack << name
}

@[export: 'glPopName']
pub fn mv_gl_pop_name() {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if g_da_render_mode != da_gl_select {
		return
	}
	if g_da_name_stack.len == 0 {
		set_gl_error(da_gl_stack_underflow)
		return
	}
	g_da_name_stack.pop()
}

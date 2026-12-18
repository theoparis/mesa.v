module gl

// Vertex Buffer Objects (VBO/EBO/PBO), Vertex Array Objects (VAO),
// generic vertex attributes, and indexed/instanced draw paths for GL 2.1+.

const gl_array_buffer = u32(0x8892)
const gl_element_array_buffer = u32(0x8893)
const gl_pixel_pack_buffer = u32(0x88eb)
const gl_pixel_unpack_buffer = u32(0x88ec)

const gl_triangle_strip = u32(0x0005)
const gl_triangle_fan = u32(0x0006)
const gl_lines = u32(0x0001)
const gl_line_loop = u32(0x0002)
const gl_line_strip = u32(0x0003)
const gl_points = u32(0x0000)

const gl_byte = u32(0x1400)
const gl_short = u32(0x1402)
const gl_unsigned_short = u32(0x1403)
const gl_int = u32(0x1404)
const gl_unsigned_int = u32(0x1405)

fn ensure_buffer(mut ctx Context, id u32) &BufferObject {
	if id in ctx.buffers {
		return ctx.buffers[id] or { panic('unreachable') }
	}
	b := &BufferObject{
		id: id
	}
	ctx.buffers[id] = b
	return b
}

fn current_vao(ctx &Context) &VertexArrayObject {
	if ctx.bound_vao != 0 {
		if v := ctx.vaos[ctx.bound_vao] {
			return v
		}
	}
	return ctx.default_vao
}

fn bound_buffer_for_target(ctx &Context, target u32) ?u32 {
	return match target {
		gl_array_buffer { ctx.bound_array_buf }
		gl_element_array_buffer {
			vao := current_vao(ctx)
			if vao.ebo_id != 0 { vao.ebo_id } else { ctx.bound_element_buf }
		}
		gl_pixel_pack_buffer { ctx.bound_pixel_pack }
		gl_pixel_unpack_buffer { ctx.bound_pixel_unpack }
		else { none }
	}
}

@[export: 'glGenBuffers']
pub fn mv_gl_gen_buffers(n i32, buffers &u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if n < 0 || buffers == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	for i in 0 .. int(n) {
		id := ctx.next_buffer_id
		ctx.next_buffer_id++
		ensure_buffer(mut ctx, id)
		unsafe {
			buffers[i] = id
		}
	}
}

@[export: 'glDeleteBuffers']
pub fn mv_gl_delete_buffers(n i32, buffers &u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if n < 0 || buffers == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	for i in 0 .. int(n) {
		id := unsafe { buffers[i] }
		if id == 0 {
			continue
		}
		if ctx.bound_array_buf == id {
			ctx.bound_array_buf = 0
		}
		if ctx.bound_element_buf == id {
			ctx.bound_element_buf = 0
		}
		if ctx.bound_pixel_pack == id {
			ctx.bound_pixel_pack = 0
		}
		if ctx.bound_pixel_unpack == id {
			ctx.bound_pixel_unpack = 0
		}
		ctx.buffers.delete(id)
	}
}

@[export: 'glBindBuffer']
pub fn mv_gl_bind_buffer(target u32, buffer u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if buffer != 0 {
		ensure_buffer(mut ctx, buffer)
	}
	match target {
		gl_array_buffer {
			ctx.bound_array_buf = buffer
		}
		gl_element_array_buffer {
			ctx.bound_element_buf = buffer
			mut vao := current_vao(ctx)
			vao.ebo_id = buffer
		}
		gl_pixel_pack_buffer {
			ctx.bound_pixel_pack = buffer
		}
		gl_pixel_unpack_buffer {
			ctx.bound_pixel_unpack = buffer
		}
		else {
			set_gl_error(gl_invalid_enum)
		}
	}
}

@[export: 'glBufferData']
pub fn mv_gl_buffer_data(target u32, size isize, data voidptr, usage u32) {
	_ = usage
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if size < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	id := bound_buffer_for_target(ctx, target) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	if id == 0 {
		set_gl_error(gl_invalid_operation)
		return
	}
	mut buf := ensure_buffer(mut ctx, id)
	buf.data = []u8{len: int(size)}
	if data != unsafe { nil } && size > 0 {
		unsafe {
			C.memcpy(buf.data.data, data, u64(size))
		}
	}
	buf.mapped = false
}

@[export: 'glBufferStorage']
pub fn mv_gl_buffer_storage(target u32, size isize, data voidptr, flags u32) {
	mv_gl_buffer_data(target, size, data, flags)
}

@[export: 'glBufferSubData']
pub fn mv_gl_buffer_sub_data(target u32, offset isize, size isize, data voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if offset < 0 || size < 0 || data == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	id := bound_buffer_for_target(ctx, target) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	if id == 0 {
		set_gl_error(gl_invalid_operation)
		return
	}
	mut buf := ensure_buffer(mut ctx, id)
	if int(offset + size) > buf.data.len {
		set_gl_error(gl_invalid_value)
		return
	}
	if size > 0 {
		unsafe {
			C.memcpy(&u8(buf.data.data) + offset, data, u64(size))
		}
	}
}

@[export: 'glMapBuffer']
pub fn mv_gl_map_buffer(target u32, access u32) voidptr {
	_ = access
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return unsafe { nil }
	}
	id := bound_buffer_for_target(ctx, target) or {
		set_gl_error(gl_invalid_enum)
		return unsafe { nil }
	}
	if id == 0 {
		set_gl_error(gl_invalid_operation)
		return unsafe { nil }
	}
	mut buf := ensure_buffer(mut ctx, id)
	if buf.data.len == 0 {
		return unsafe { nil }
	}
	buf.mapped = true
	buf.map_off = 0
	buf.map_len = buf.data.len
	return buf.data.data
}

@[export: 'glMapBufferRange']
pub fn mv_gl_map_buffer_range(target u32, offset isize, length isize, access u32) voidptr {
	_ = access
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return unsafe { nil }
	}
	if offset < 0 || length < 0 {
		set_gl_error(gl_invalid_value)
		return unsafe { nil }
	}
	id := bound_buffer_for_target(ctx, target) or {
		set_gl_error(gl_invalid_enum)
		return unsafe { nil }
	}
	if id == 0 {
		set_gl_error(gl_invalid_operation)
		return unsafe { nil }
	}
	mut buf := ensure_buffer(mut ctx, id)
	if int(offset + length) > buf.data.len || buf.data.len == 0 {
		set_gl_error(gl_invalid_value)
		return unsafe { nil }
	}
	buf.mapped = true
	buf.map_off = int(offset)
	buf.map_len = int(length)
	return unsafe { voidptr(&u8(buf.data.data) + offset) }
}

@[export: 'glUnmapBuffer']
pub fn mv_gl_unmap_buffer(target u32) u8 {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return 0
	}
	id := bound_buffer_for_target(ctx, target) or {
		set_gl_error(gl_invalid_enum)
		return 0
	}
	if id == 0 {
		set_gl_error(gl_invalid_operation)
		return 0
	}
	mut buf := ensure_buffer(mut ctx, id)
	buf.mapped = false
	return 1
}

// Vertex Array Objects (GL_ARB_vertex_array_object)

@[export: 'glGenVertexArrays']
pub fn mv_gl_gen_vertex_arrays(n i32, arrays &u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if n < 0 || arrays == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	for i in 0 .. int(n) {
		id := ctx.next_vao_id
		ctx.next_vao_id++
		ctx.vaos[id] = &VertexArrayObject{ id: id }
		unsafe {
			arrays[i] = id
		}
	}
}

@[export: 'glDeleteVertexArrays']
pub fn mv_gl_delete_vertex_arrays(n i32, arrays &u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if n < 0 || arrays == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	for i in 0 .. int(n) {
		id := unsafe { arrays[i] }
		if id == 0 {
			continue
		}
		if ctx.bound_vao == id {
			ctx.bound_vao = 0
		}
		ctx.vaos.delete(id)
	}
}

@[export: 'glBindVertexArray']
pub fn mv_gl_bind_vertex_array(array u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if array != 0 && array !in ctx.vaos {
		ctx.vaos[array] = &VertexArrayObject{ id: array }
	}
	ctx.bound_vao = array
}

// Generic vertex attribute arrays

@[export: 'glEnableVertexAttribArray']
pub fn mv_gl_enable_vertex_attrib_array(index u32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if index >= 16 {
		set_gl_error(gl_invalid_value)
		return
	}
	mut vao := current_vao(ctx)
	vao.attribs[index].enabled = true
}

@[export: 'glDisableVertexAttribArray']
pub fn mv_gl_disable_vertex_attrib_array(index u32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if index >= 16 {
		set_gl_error(gl_invalid_value)
		return
	}
	mut vao := current_vao(ctx)
	vao.attribs[index].enabled = false
}

@[export: 'glVertexAttribPointer']
pub fn mv_gl_vertex_attrib_pointer(index u32, size i32, typ u32, normalized u8, stride i32, ptr voidptr) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if index >= 16 || size < 1 || size > 4 || stride < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	mut vao := current_vao(ctx)
	vao.attribs[index].size = size
	vao.attribs[index].typ = typ
	vao.attribs[index].normalized = normalized != 0
	vao.attribs[index].stride = stride
	vao.attribs[index].ptr = ptr
	vao.attribs[index].vbo_id = ctx.bound_array_buf
}

@[export: 'glVertexAttribDivisor']
pub fn mv_gl_vertex_attrib_divisor(index u32, divisor u32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } || index >= 16 {
		return
	}
	mut vao := current_vao(ctx)
	vao.attribs[index].divisor = divisor
}

fn attrib_elem_size(typ u32) int {
	return match typ {
		gl_byte, gl_unsigned_byte { 1 }
		gl_short, gl_unsigned_short { 2 }
		else { 4 }
	}
}

fn read_attrib_f32(ctx &Context, a VertexAttribState, idx int) [4]f32 {
	mut out := [f32(0), 0, 0, 1]!
	mut base := voidptr(unsafe { nil })
	if a.vbo_id != 0 {
		buf := ctx.buffers[a.vbo_id] or { return out }
		if buf.data.len == 0 {
			return out
		}
		off := usize(a.ptr)
		if off >= usize(buf.data.len) {
			return out
		}
		base = unsafe { voidptr(&u8(buf.data.data) + off) }
	} else {
		base = a.ptr
	}
	if base == unsafe { nil } {
		return out
	}
	esize := attrib_elem_size(a.typ)
	stride := if a.stride > 0 { int(a.stride) } else { int(a.size) * esize }
	p := unsafe { &u8(base) + idx * stride }
	for c in 0 .. int(a.size) {
		unsafe {
			cp := p + c * esize
			out[c] = match a.typ {
				gl_float {
					*(&f32(cp))
				}
				gl_short {
					v := f32(*(&i16(cp)))
					if a.normalized { v / 32767.0 } else { v }
				}
				gl_unsigned_short {
					v := f32(*(&u16(cp)))
					if a.normalized { v / 65535.0 } else { v }
				}
				gl_byte {
					v := f32(*(&i8(cp)))
					if a.normalized { v / 127.0 } else { v }
				}
				gl_unsigned_byte {
					v := f32(*cp)
					if a.normalized { v / 255.0 } else { v }
				}
				gl_int {
					f32(*(&i32(cp)))
				}
				gl_unsigned_int {
					f32(*(&u32(cp)))
				}
				else {
					f32(0)
				}
			}
		}
	}
	return out
}

// Convert any supported primitive topology into a flat GL_TRIANGLES vertex list.
fn expand_topology_to_triangles(mode u32, raw []GlVertex) []GlVertex {
	match mode {
		gl_triangles {
			n := (raw.len / 3) * 3
			return raw[..n]
		}
		gl_quads {
			quads := raw.len / 4
			mut out := []GlVertex{cap: quads * 6}
			for q in 0 .. quads {
				b := q * 4
				out << raw[b + 0]
				out << raw[b + 1]
				out << raw[b + 2]
				out << raw[b + 0]
				out << raw[b + 2]
				out << raw[b + 3]
			}
			return out
		}
		gl_triangle_strip {
			if raw.len < 3 {
				return []GlVertex{}
			}
			mut out := []GlVertex{cap: (raw.len - 2) * 3}
			for i in 0 .. raw.len - 2 {
				if i % 2 == 0 {
					out << raw[i]
					out << raw[i + 1]
					out << raw[i + 2]
				} else {
					out << raw[i + 1]
					out << raw[i]
					out << raw[i + 2]
				}
			}
			return out
		}
		gl_triangle_fan {
			if raw.len < 3 {
				return []GlVertex{}
			}
			mut out := []GlVertex{cap: (raw.len - 2) * 3}
			for i in 1 .. raw.len - 1 {
				out << raw[0]
				out << raw[i]
				out << raw[i + 1]
			}
			return out
		}
		else {
			return []GlVertex{}
		}
	}
}

fn read_program_vertex(ctx &Context, vao &VertexArrayObject, idx int) GlVertex {
	mut pos := [f32(0), 0, 0, 1]!
	mut col := [f32(1), 1, 1, 1]!
	mut uv := [f32(0), 0]!
	mut uv2 := [f32(0), 0]!
	// Attribute 0 is position (glamor binds GLAMOR_VERTEX_POS = 0,
	// GLAMOR_VERTEX_SOURCE = 1, GLAMOR_VERTEX_MASK = 2).
	mut pos_slot := 0
	mut src_slot := 1
	mut mask_slot := 2
	mut layer_slot := 2
	if prog := ctx.programs[ctx.current_program] {
		if p := prog.attrib_locs['primitive'] {
			pos_slot = int(p)
		} else if p := prog.attrib_locs['position'] {
			pos_slot = int(p)
		} else if p := prog.attrib_locs['v_position'] {
			pos_slot = int(p)
		}
		if s := prog.attrib_locs['v_texcoord0'] {
			src_slot = int(s)
		} else if s := prog.attrib_locs['v_texcoord'] {
			src_slot = int(s)
		} else if s := prog.attrib_locs['source'] {
			src_slot = int(s)
		}
		if m := prog.attrib_locs['v_texcoord1'] {
			mask_slot = int(m)
		}
		if l := prog.attrib_locs['a_layer'] {
			layer_slot = int(l)
		} else if l := prog.attrib_locs['layer'] {
			layer_slot = int(l)
		}
	}
	if pos_slot >= 0 && pos_slot < 16 && vao.attribs[pos_slot].enabled {
		pos = read_attrib_f32(ctx, vao.attribs[pos_slot], idx)
	} else if vao.attribs[0].enabled {
		pos = read_attrib_f32(ctx, vao.attribs[0], idx)
	}
	if src_slot >= 0 && src_slot < 16 && vao.attribs[src_slot].enabled {
		a1 := read_attrib_f32(ctx, vao.attribs[src_slot], idx)
		uv = [a1[0], a1[1]]!
	} else if vao.attribs[1].enabled {
		a1 := read_attrib_f32(ctx, vao.attribs[1], idx)
		uv = [a1[0], a1[1]]!
	}
	if mask_slot >= 0 && mask_slot < 16 && vao.attribs[mask_slot].enabled {
		a2 := read_attrib_f32(ctx, vao.attribs[mask_slot], idx)
		uv2 = [a2[0], a2[1]]!
	}
	mut layer := f32(0)
	if layer_slot >= 0 && layer_slot < 16 && vao.attribs[layer_slot].enabled {
		al := read_attrib_f32(ctx, vao.attribs[layer_slot], idx)
		layer = al[0]
	}
	raw_x := pos[0]
	raw_y := pos[1]
	// Apply program uniforms (glamor solid fg/source color, fill_pos/glyph_pos UV, v_matrix transform).
	if prog := ctx.programs[ctx.current_program] {
		atlas_scaled := prog.atlas_dim_inv != 1.0
		if atlas_scaled {
			// glamor's glyph shader: glyph_pos = source.xy * ATLAS_DIM_INV
			uv[0] *= prog.atlas_dim_inv
			uv[1] *= prog.atlas_dim_inv
		}
		if prog.solid_fg_loc > 0 {
			if u := prog.uniforms[prog.solid_fg_loc] {
				col = [u.fvals[0], u.fvals[1], u.fvals[2], u.fvals[3]]!
			}
		}
		mut uv_scaled := atlas_scaled
		if !vao.attribs[1].enabled && prog.fill_size_inv_loc > 0 {
			mut off_x := f32(0)
			mut off_y := f32(0)
			if prog.fill_offset_loc > 0 {
				if uo := prog.uniforms[prog.fill_offset_loc] {
					off_x = uo.fvals[0]
					off_y = uo.fvals[1]
				}
			}
			if us := prog.uniforms[prog.fill_size_inv_loc] {
				uv[0] = (off_x + raw_x) * us.fvals[0]
				uv[1] = (off_y + raw_y) * us.fvals[1]
				uv_scaled = true
			}
		}
		if !uv_scaled {
			// Last-resort fallback: shader gives UVs in texel units of the
			// texture bound to the unit its sampler uniform selects.
			mut unit := 0
			if prog.sampler_loc > 0 {
				if su := prog.uniforms[prog.sampler_loc] {
					if su.ivals[0] >= 0 && su.ivals[0] < 16 {
						unit = int(su.ivals[0])
					}
				}
			}
			if ti := ctx.bound_textures_2d[unit] {
				if tx := ctx.textures[ti] {
					if tx.width > 1 && tx.height > 1 {
						uv[0] = uv[0] / f32(tx.width)
						uv[1] = uv[1] / f32(tx.height)
					}
				}
			}
		}
		_ = uv_scaled
		if prog.u_size_loc > 0 {
			if us := prog.uniforms[prog.u_size_loc] {
				if us.count == 2 && us.fvals[0] > 0 && us.fvals[1] > 0 {
					// sokol-style pixel-space UI vertex shader:
					// pos.x = x / u_size.x * 2 - 1; pos.y = 1 - y / u_size.y * 2
					pos[0] = raw_x / us.fvals[0] * 2.0 - 1.0
					pos[1] = 1.0 - raw_y / us.fvals[1] * 2.0
				}
			}
		}
		if prog.offset_loc > 0 {
			if uo := prog.uniforms[prog.offset_loc] {
				pos[0] += uo.fvals[0]
				pos[1] += uo.fvals[1]
				pos[2] += uo.fvals[2]
			}
		}
		if prog.vp_matrix_loc > 0 {
			if um := prog.uniforms[prog.vp_matrix_loc] {
				if um.count == 16 {
					tx, ty, tz, tw := transform_vec4(um.fvals, pos[0], pos[1], pos[2], pos[3])
					pos = [tx, ty, tz, tw]!
				}
			}
		}
		if prog.v_matrix_loc > 0 {
			if u := prog.uniforms[prog.v_matrix_loc] {
				// glamor's v_matrix is vec4(scale_x, off_x, scale_y, off_y):
				// gl_Position.x = raw_x * v_matrix.x + v_matrix.y
				// gl_Position.y = raw_y * v_matrix.z + v_matrix.w
				if u.count == 4 {
					pos[0] = raw_x * u.fvals[0] + u.fvals[1]
					pos[1] = raw_y * u.fvals[2] + u.fvals[3]
				}
			}
		}
		// Generic color attribute (slot 3 or named a_color/color) if enabled.
		mut col_slot := 3
		if c := prog.attrib_locs['a_color'] {
			col_slot = int(c)
		} else if c := prog.attrib_locs['color'] {
			col_slot = int(c)
		}
		if col_slot >= 0 && col_slot < 16 && vao.attribs[col_slot].enabled {
			c4 := read_attrib_f32(ctx, vao.attribs[col_slot], idx)
			col = [c4[0], c4[1], c4[2], c4[3]]!
		}
	}
	return GlVertex{
		x:     pos[0]
		y:     pos[1]
		z:     pos[2]
		w:     pos[3]
		r:     col[0]
		g:     col[1]
		b:     col[2]
		a:     col[3]
		u:     uv[0]
		v:     uv[1]
		u2:    uv2[0]
		v2:    uv2[1]
		layer: layer
	}
}

fn emit_line_segment_quad(mut out []GlVertex, a GlVertex, b GlVertex, half_px_x f32, half_px_y f32) {
	dx := b.x - a.x
	dy := b.y - a.y
	// Compute perpendicular normal in NDC scaled to ~1 pixel width.
	mut nx := -dy
	mut ny := dx
	len2 := nx * nx + ny * ny
	if len2 < 1e-12 {
		nx = half_px_x
		ny = 0
	} else {
		// Scale to 0.5-pixel half-width along each axis.
		adx := if dx < 0 { -dx } else { dx }
		ady := if dy < 0 { -dy } else { dy }
		if adx >= ady {
			// Mostly horizontal line: expand vertically.
			nx = 0
			ny = half_px_y
		} else {
			// Mostly vertical line: expand horizontally.
			nx = half_px_x
			ny = 0
		}
	}
	v0 := GlVertex{ ...a, x: a.x - nx, y: a.y - ny }
	v1 := GlVertex{ ...a, x: a.x + nx, y: a.y + ny }
	v2 := GlVertex{ ...b, x: b.x + nx, y: b.y + ny }
	v3 := GlVertex{ ...b, x: b.x - nx, y: b.y - ny }
	out << v0
	out << v1
	out << v2
	out << v0
	out << v2
	out << v3
}

fn expand_lines_or_points(ctx &Context, mode u32, raw []GlVertex) []GlVertex {
	vw := if ctx.viewport[2] > 0 { f32(ctx.viewport[2]) } else { f32(1) }
	vh := if ctx.viewport[3] > 0 { f32(ctx.viewport[3]) } else { f32(1) }
	half_x := f32(1.0) / vw
	half_y := f32(1.0) / vh
	mut out := []GlVertex{}
	match mode {
		gl_lines {
			segs := raw.len / 2
			out = []GlVertex{cap: segs * 6}
			for i in 0 .. segs {
				emit_line_segment_quad(mut out, raw[i * 2], raw[i * 2 + 1], half_x, half_y)
			}
		}
		gl_line_strip {
			if raw.len >= 2 {
				out = []GlVertex{cap: (raw.len - 1) * 6}
				for i in 0 .. raw.len - 1 {
					emit_line_segment_quad(mut out, raw[i], raw[i + 1], half_x, half_y)
				}
			}
		}
		gl_line_loop {
			if raw.len >= 2 {
				out = []GlVertex{cap: raw.len * 6}
				for i in 0 .. raw.len - 1 {
					emit_line_segment_quad(mut out, raw[i], raw[i + 1], half_x, half_y)
				}
				emit_line_segment_quad(mut out, raw[raw.len - 1], raw[0], half_x, half_y)
			}
		}
		gl_points {
			px := half_x * 1.2
			py := half_y * 1.2
			out = []GlVertex{cap: raw.len * 6}
			for p in raw {
				v0 := GlVertex{ ...p, x: p.x - px, y: p.y - py }
				v1 := GlVertex{ ...p, x: p.x + px, y: p.y - py }
				v2 := GlVertex{ ...p, x: p.x + px, y: p.y + py }
				v3 := GlVertex{ ...p, x: p.x - px, y: p.y + py }
				out << v0
				out << v1
				out << v2
				out << v0
				out << v2
				out << v3
			}
		}
		else {}
	}
	return out
}

@[export: 'glDrawElements']
pub fn mv_gl_draw_elements(mode u32, count i32, typ u32, indices voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || count <= 0 {
		return
	}
	vao := current_vao(ctx)
	ebo_id := if vao.ebo_id != 0 { vao.ebo_id } else { ctx.bound_element_buf }
	mut idx_ptr := indices
	if ebo_id != 0 {
		buf := ctx.buffers[ebo_id] or { return }
		off := usize(indices)
		if off >= usize(buf.data.len) {
			return
		}
		idx_ptr = unsafe { voidptr(&u8(buf.data.data) + off) }
	}
	if idx_ptr == unsafe { nil } {
		return
	}
	use_prog := ctx.current_program != 0 && vao.attribs[0].enabled
	mut raw := []GlVertex{cap: int(count)}
	for i in 0 .. int(count) {
		vidx := unsafe {
			match typ {
				gl_unsigned_byte { int((&u8(idx_ptr))[i]) }
				gl_unsigned_short { int((&u16(idx_ptr))[i]) }
				gl_unsigned_int { int((&u32(idx_ptr))[i]) }
				else { i }
			}
		}
		if use_prog {
			mut vx := read_program_vertex(ctx, vao, vidx)
			// shaders assign gl_Position.zw = vec2(0,1); attrs are data
			vx.z = 0.0
			vx.w = 1.0
			raw << vx
		} else {
			raw << read_va_vertex(ctx, vidx)
		}
	}
	tris := if mode == gl_lines || mode == gl_line_strip || mode == gl_line_loop || mode == gl_points {
		expand_lines_or_points(ctx, mode, raw)
	} else {
		expand_topology_to_triangles(mode, raw)
	}
	if tris.len >= 3 {
		submit_primitives(mut ctx, gl_triangles, tris)
	}
}

@[export: 'glDrawArraysInstanced']
pub fn mv_gl_draw_arrays_instanced(mode u32, first i32, count i32, instancecount i32) {
	if instancecount <= 0 {
		return
	}
	for _ in 0 .. int(instancecount) {
		mv_gl_draw_arrays(mode, first, count)
	}
}

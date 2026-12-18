module gl

import math

// Vertex Buffer Objects (VBO/EBO/PBO), Vertex Array Objects (VAO),
// generic vertex attributes, and indexed/instanced draw paths for GL 2.1+.

const gl_array_buffer = u32(0x8892)
const gl_uniform_buffer = u32(0x8a11)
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
		gl_uniform_buffer { ctx.bound_uniform_buf }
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
		if ctx.bound_uniform_buf == id {
			ctx.bound_uniform_buf = 0
		}
		if buf := ctx.buffers[id] {
			ctx.buffers.delete(id)
			// VAOs store names, not pointers to these CPU-side objects.
			unsafe {
				buf.data.free()
				free(buf)
			}
		}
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
		gl_uniform_buffer {
			ctx.bound_uniform_buf = buffer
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
	if size > 0x7fffffff {
		set_gl_error(gl_out_of_memory)
		return
	}
	// Draws copy vertex data into the batch before returning. The CPU store
	// can therefore be reused even when the previous draw is still in flight.
	if buf.data.len != int(size) {
		buf.data = []u8{len: int(size)}
	}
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

// Legacy GL clients also resolve these names directly through GLVND.
@[export: 'glGenBuffersARB']
pub fn mv_gl_gen_buffers_arb(n i32, buffers &u32) {
	mv_gl_gen_buffers(n, buffers)
}

@[export: 'glDeleteBuffersARB']
pub fn mv_gl_delete_buffers_arb(n i32, buffers &u32) {
	mv_gl_delete_buffers(n, buffers)
}

@[export: 'glBindBufferARB']
pub fn mv_gl_bind_buffer_arb(target u32, buffer u32) {
	mv_gl_bind_buffer(target, buffer)
}

@[export: 'glBufferDataARB']
pub fn mv_gl_buffer_data_arb(target u32, size isize, data voidptr, usage u32) {
	mv_gl_buffer_data(target, size, data, usage)
}

@[export: 'glBufferSubDataARB']
pub fn mv_gl_buffer_sub_data_arb(target u32, offset isize, size isize, data voidptr) {
	mv_gl_buffer_sub_data(target, offset, size, data)
}

@[export: 'glMapBufferARB']
pub fn mv_gl_map_buffer_arb(target u32, access u32) voidptr {
	return mv_gl_map_buffer(target, access)
}

@[export: 'glUnmapBufferARB']
pub fn mv_gl_unmap_buffer_arb(target u32) u8 {
	return mv_gl_unmap_buffer(target)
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

// Normalized integer attribute conversion (e.g. sokol's .ubyte4n): map the
// full integer range onto [0,1] (unsigned) or [-1,1] (signed).
fn norm_value(raw f32, typ u32) f32 {
	return match typ {
		gl_unsigned_byte { raw / 255.0 }
		gl_byte { math.max(f32(-1.0), raw / 127.0) }
		gl_unsigned_short { raw / 65535.0 }
		gl_short { math.max(f32(-1.0), raw / 32767.0) }
		gl_unsigned_int { raw / 4294967295.0 }
		gl_int { math.max(f32(-1.0), raw / 2147483647.0) }
		else { raw }
	}
}

// Resolve an attribute's base address once per draw (a V map lookup per
// attribute per vertex dominates otherwise). Returns nil if unreadable.
fn resolve_attrib_base(ctx &Context, a &VertexAttribState) voidptr {
	if a.vbo_id != 0 {
		buf := ctx.buffers[a.vbo_id] or { return unsafe { nil } }
		if buf.data.len == 0 {
			return unsafe { nil }
		}
		off := usize(a.ptr)
		if off >= usize(buf.data.len) {
			return unsafe { nil }
		}
		return unsafe { voidptr(&u8(buf.data.data) + off) }
	}
	return a.ptr
}

fn read_attrib_f32(ctx &Context, a &VertexAttribState, idx int) [4]f32 {
	return read_attrib_from(resolve_attrib_base(ctx, a), a, idx)
}

fn read_attrib_from(base voidptr, a &VertexAttribState, idx int) [4]f32 {
	mut out := [f32(0), 0, 0, 1]!
	if base == unsafe { nil } {
		return out
	}
	// Fast path: 4-component float (the common case: packed pos/uv/normal
	// vec4 attributes), read as one 16-byte load.
	if a.typ == gl_float && a.size == 4 {
		stride := if a.stride > 0 { int(a.stride) } else { 16 }
		p := unsafe { &f32(voidptr(&u8(base) + idx * stride)) }
		unsafe {
			return [p[0], p[1], p[2], p[3]]!
		}
	}
	if a.typ == gl_float {
		stride := if a.stride > 0 { int(a.stride) } else { int(a.size) * 4 }
		p := unsafe { &f32(voidptr(&u8(base) + idx * stride)) }
		n := int(a.size)
		unsafe {
			out[0] = p[0]
			if n > 1 {
				out[1] = p[1]
			}
			if n > 2 {
				out[2] = p[2]
			}
		}
		return out
	}
	esize := attrib_elem_size(a.typ)
	stride := if a.stride > 0 { int(a.stride) } else { int(a.size) * esize }
	p := unsafe { &u8(base) + idx * stride }
	n := int(a.size)
	match a.typ {
		gl_unsigned_byte {
			unsafe {
				for c in 0 .. n {
					v := f32(p[c])
					out[c] = if a.normalized { v / 255.0 } else { v }
				}
			}
		}
		gl_byte {
			unsafe {
				for c in 0 .. n {
					v := f32(*(&i8(p + c)))
					out[c] = if a.normalized { math.max(f32(-1.0), v / 127.0) } else { v }
				}
			}
		}
		gl_short {
			unsafe {
				for c in 0 .. n {
					v := f32(*(&i16(p + c * 2)))
					out[c] = if a.normalized { math.max(f32(-1.0), v / 32767.0) } else { v }
				}
			}
		}
		gl_unsigned_short {
			unsafe {
				for c in 0 .. n {
					v := f32(*(&u16(p + c * 2)))
					out[c] = if a.normalized { v / 65535.0 } else { v }
				}
			}
		}
		gl_int {
			unsafe {
				for c in 0 .. n {
					out[c] = f32(*(&i32(p + c * 4)))
				}
			}
		}
		gl_unsigned_int {
			unsafe {
				for c in 0 .. n {
					out[c] = f32(*(&u32(p + c * 4)))
				}
			}
		}
		else {}
	}
	return out
}

// Convert any supported primitive topology into a flat GL_TRIANGLES vertex list.
fn expand_topology_to_triangles(mode u32, raw &[]GlVertex) []GlVertex {
	match mode {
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

// Per-draw snapshot of everything read_program_vertex needs. Resolving the
// program's attribute slots (string map lookups) and uniform values once per
// draw instead of once per vertex is the difference between 1.5 fps and a
// usable frame rate under sokol_gfx workloads.
struct DrawProgramState {
mut:
	has_prog        bool
	pos_slot        int
	src_slot        int
	mask_slot       int
	layer_slot      int
	col_slot        int
	has_fg          bool
	fg              [4]f32
	atlas_inv       f32 = 1.0
	has_fill_inv    bool
	fill_offset     [2]f32
	fill_inv        [2]f32
	has_texel_scale bool
	texel_scale     [2]f32
	has_u_size      bool
	u_size          [2]f32
	has_offset      bool
	offset          [3]f32
	has_mvp         bool
	mvp             [16]f32
	has_v_matrix    bool
	v_matrix        [4]f32
	// Pre-resolved attribute base addresses (indexed by attribute slot).
	bases [16]voidptr
}

fn resolve_draw_program(ctx &Context, vao &VertexArrayObject) DrawProgramState {
	mut ds := DrawProgramState{
		pos_slot:   0
		src_slot:   1
		mask_slot:  -1
		layer_slot: -1
		col_slot:   3
	}
	prog := ctx.programs[ctx.current_program] or { return ds }
	ds.has_prog = true
	if p := prog.attrib_locs['primitive'] {
		ds.pos_slot = int(p)
	} else if p := prog.attrib_locs['position'] {
		ds.pos_slot = int(p)
	} else if p := prog.attrib_locs['v_position'] {
		ds.pos_slot = int(p)
	}
	if s := prog.attrib_locs['v_texcoord0'] {
		ds.src_slot = int(s)
	} else if s := prog.attrib_locs['v_texcoord'] {
		ds.src_slot = int(s)
	} else if s := prog.attrib_locs['source'] {
		ds.src_slot = int(s)
	}
	if prog.uses_mask {
		ds.mask_slot = int(prog.attrib_locs['v_texcoord1'] or { u32(2) })
	}
	if prog.array_sampler.len != 0 {
		ds.layer_slot = 2
		if l := prog.attrib_locs['a_layer'] {
			ds.layer_slot = int(l)
		} else if l := prog.attrib_locs['layer'] {
			ds.layer_slot = int(l)
		}
	}
	for cname in ['a_color', 'color', 'col', 'v_color', 'vertex_color', 'a_col'] {
		if c := prog.attrib_locs[cname] {
			ds.col_slot = int(c)
			break
		}
	}
	for slot in [ds.pos_slot, ds.src_slot, ds.mask_slot, ds.layer_slot, ds.col_slot] {
		if slot >= 0 && slot < 16 && vao.attribs[slot].enabled {
			ds.bases[slot] = resolve_attrib_base(ctx, vao.attribs[slot])
		}
	}
	if prog.atlas_dim_inv != 1.0 {
		ds.atlas_inv = prog.atlas_dim_inv
	}
	if prog.solid_fg_loc > 0 {
		if u := prog.uniforms[prog.solid_fg_loc] {
			ds.has_fg = true
			ds.fg = [u.fvals[0], u.fvals[1], u.fvals[2], u.fvals[3]]!
		}
	}
	if prog.fill_size_inv_loc > 0 {
		if us := prog.uniforms[prog.fill_size_inv_loc] {
			ds.has_fill_inv = true
			ds.fill_inv = [us.fvals[0], us.fvals[1]]!
			if prog.fill_offset_loc > 0 {
				if uo := prog.uniforms[prog.fill_offset_loc] {
					ds.fill_offset = [uo.fvals[0], uo.fvals[1]]!
				}
			}
		}
	}
	// Only the legacy glamor path uses the texel-space fallback. Array
	// shaders already supply normalized UVs within the selected layer.
	if prog.v_matrix_loc > 0 && prog.array_sampler.len == 0 {
		mut unit := 0
		if su := prog.uniforms[prog.sampler_loc] {
			if su.ivals[0] >= 0 && su.ivals[0] < 16 {
				unit = int(su.ivals[0])
			}
		}
		if tx := ctx.textures[ctx.bound_textures_2d[unit]] {
			if tx.width > 1 && tx.height > 1 {
				ds.has_texel_scale = true
				ds.texel_scale = [1.0 / f32(tx.width), 1.0 / f32(tx.height)]!
			}
		}
	}
	if prog.u_size_loc > 0 {
		if us := prog.uniforms[prog.u_size_loc] {
			if us.count == 2 && us.fvals[0] > 0 && us.fvals[1] > 0 {
				ds.has_u_size = true
				ds.u_size = [us.fvals[0], us.fvals[1]]!
			}
		}
	}
	if prog.offset_loc > 0 {
		if uo := prog.uniforms[prog.offset_loc] {
			ds.has_offset = true
			ds.offset = [uo.fvals[0], uo.fvals[1], uo.fvals[2]]!
		}
	}
	if prog.vp_matrix_loc > 0 {
		if um := prog.uniforms[prog.vp_matrix_loc] {
			if um.count == 16 {
				ds.has_mvp = true
				for i in 0 .. 16 {
					ds.mvp[i] = um.fvals[i]
				}
			}
		}
	}
	if prog.v_matrix_loc > 0 {
		if u := prog.uniforms[prog.v_matrix_loc] {
			if u.count == 4 {
				ds.has_v_matrix = true
				ds.v_matrix = [u.fvals[0], u.fvals[1], u.fvals[2], u.fvals[3]]!
			}
		}
	}
	return ds
}

// Keep the draw snapshot on the stack. Taking its address here causes V
// to heap-promote the caller's local on every draw with -gc none.
@[inline]
fn read_program_vertex(ctx &Context, vao &VertexArrayObject, idx int, ds DrawProgramState) GlVertex {
	mut pos := [f32(0), 0, 0, 1]!
	mut col := [f32(1), 1, 1, 1]!
	mut uv := [f32(0), 0]!
	mut uv2 := [f32(0), 0]!
	if ds.pos_slot >= 0 && ds.pos_slot < 16 && vao.attribs[ds.pos_slot].enabled {
		pos = read_attrib_from(ds.bases[ds.pos_slot], &vao.attribs[ds.pos_slot], idx)
	} else if vao.attribs[0].enabled {
		pos = read_attrib_f32(ctx, &vao.attribs[0], idx)
	}
	if ds.src_slot >= 0 && ds.src_slot < 16 && vao.attribs[ds.src_slot].enabled {
		a1 := read_attrib_from(ds.bases[ds.src_slot], &vao.attribs[ds.src_slot], idx)
		uv = [a1[0], a1[1]]!
	} else if vao.attribs[1].enabled {
		a1 := read_attrib_f32(ctx, &vao.attribs[1], idx)
		uv = [a1[0], a1[1]]!
	}
	if ds.mask_slot >= 0 && ds.mask_slot < 16 && vao.attribs[ds.mask_slot].enabled {
		a2 := read_attrib_from(ds.bases[ds.mask_slot], &vao.attribs[ds.mask_slot], idx)
		uv2 = [a2[0], a2[1]]!
	}
	mut layer := f32(0)
	if ds.layer_slot >= 0 && ds.layer_slot < 16 && vao.attribs[ds.layer_slot].enabled {
		al := read_attrib_from(ds.bases[ds.layer_slot], &vao.attribs[ds.layer_slot], idx)
		layer = al[0]
	}
	raw_x := pos[0]
	raw_y := pos[1]
	if ds.has_prog {
		mut uv_scaled := false
		if ds.atlas_inv != 1.0 {
			uv[0] *= ds.atlas_inv
			uv[1] *= ds.atlas_inv
			uv_scaled = true
		}
		if ds.has_fg {
			col = ds.fg
		}
		if !vao.attribs[1].enabled && ds.has_fill_inv {
			uv[0] = (ds.fill_offset[0] + raw_x) * ds.fill_inv[0]
			uv[1] = (ds.fill_offset[1] + raw_y) * ds.fill_inv[1]
			uv_scaled = true
		}
		if !uv_scaled && ds.has_texel_scale {
			uv[0] *= ds.texel_scale[0]
			uv[1] *= ds.texel_scale[1]
		}
		if ds.has_u_size {
			pos[0] = raw_x / ds.u_size[0] * 2.0 - 1.0
			pos[1] = 1.0 - raw_y / ds.u_size[1] * 2.0
		}
		if ds.has_offset {
			pos[0] += ds.offset[0]
			pos[1] += ds.offset[1]
			pos[2] += ds.offset[2]
		}
		if ds.has_mvp {
			tx, ty, tz, tw := transform_vec4(ds.mvp, pos[0], pos[1], pos[2], pos[3])
			pos = [tx, ty, tz, tw]!
		} else {
			// glamor's shaders set gl_Position.zw = vec2(0,1); attribute zw
			// are data, not clip coordinates.
			pos[2] = 0.0
			pos[3] = 1.0
		}
		if ds.has_v_matrix {
			pos[0] = raw_x * ds.v_matrix[0] + ds.v_matrix[1]
			pos[1] = raw_y * ds.v_matrix[2] + ds.v_matrix[3]
		}
		if ds.col_slot >= 0 && ds.col_slot < 16 && vao.attribs[ds.col_slot].enabled {
			c4 := read_attrib_from(ds.bases[ds.col_slot], &vao.attribs[ds.col_slot], idx)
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

fn expand_lines_or_points(ctx &Context, mode u32, raw &[]GlVertex) []GlVertex {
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

// A non-nil index pointer selects indexed fetch; otherwise start at first.
struct TriangleStream {
	count   int
	first   int
	indices voidptr
	typ     u32
}

@[inline]
fn element_index(indices voidptr, typ u32, i int) int {
	unsafe {
		return match typ {
			gl_unsigned_byte { int((&u8(indices))[i]) }
			gl_unsigned_short { int((&u16(indices))[i]) }
			gl_unsigned_int { int((&u32(indices))[i]) }
			else { i }
		}
	}
}

// Decode directly into the mapped Gen9 pool. Cache packed vertices locally
// rather than reading shared indices back from the GPU mapping.
fn stream_triangles(ctx &Context, stream TriangleStream, vbo voidptr, count int, array_texture bool) {
	vao := current_vao(ctx)
	ds := resolve_draw_program(ctx, vao)
	mut keys := [16]u64{}
	mut packed := [16][12]f32{}
	unsafe {
		mut dst := &f32(vbo)
		for i in 0 .. count {
			idx := if stream.indices == nil {
				stream.first + i
			} else {
				element_index(stream.indices, stream.typ, i)
			}
			slot := idx & 15
			key := u64(idx) + 1
			if keys[slot] != key {
				v := read_program_vertex(ctx, vao, idx, ds)
				packed[slot] = [v.x, v.y, v.z, v.w, v.r, v.g, v.b, v.a, v.u, v.v,
					if array_texture { v.layer } else { v.u2 }, v.v2]!
				keys[slot] = key
			}
			C.memcpy(dst + i * 12, &packed[slot][0], sizeof(packed[0]))
		}
	}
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
	if use_prog && mode == gl_triangles && C.mv_trace_enabled() == 0 {
		submit_draw(mut ctx, mode, []GlVertex{}, TriangleStream{ count: int(count), indices: idx_ptr, typ: typ })
		return
	}
	ds := resolve_draw_program(ctx, vao)
	mut raw := []GlVertex{cap: int(count)}
	for i in 0 .. int(count) {
		vidx := element_index(idx_ptr, typ, i)
		if use_prog {
			raw << read_program_vertex(ctx, vao, vidx, ds)
		} else {
			raw << read_va_vertex(ctx, vidx)
		}
	}
	submit_vertex_array(mut ctx, mode, raw)
}

fn submit_vertex_array(mut ctx Context, mode u32, raw &[]GlVertex) {
	if mode == gl_triangles || mode == gl_quads {
		submit_primitives(mut ctx, mode, raw)
		return
	}
	mut tris := if mode == gl_lines || mode == gl_line_strip || mode == gl_line_loop || mode == gl_points {
		expand_lines_or_points(ctx, mode, raw)
	} else {
		expand_topology_to_triangles(mode, raw)
	}
	if tris.len >= 3 {
		submit_primitives(mut ctx, gl_triangles, tris)
	}
	unsafe { tris.free() }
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

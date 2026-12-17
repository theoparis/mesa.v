module gl

import math

// Display lists (GL 2.1 chapter 5): name allocation, compilation, replay.
//
// This file owns glGenLists/glDeleteLists/glIsList/glListBase/glNewList/
// glEndList/glCallList/glCallLists, the name allocation bitmap and the
// recorded command stream.
//
// Recording model
// ---------------
// Commands routed through this file capture themselves: glCallList and
// glCallLists issued during glNewList..glEndList are recorded AND executed
// inline, which is exactly what GL_COMPILE_AND_EXECUTE requires.
//
// Immediate-mode commands (glBegin/glColor*/glTranslatef/...) are implemented
// in gl.v, which this slice must not edit. Until the one-line dl_record_* hook
// calls documented below are wired into gl.v, those commands still execute
// during compilation but are NOT recorded — a deliberate, documented deviation
// from the spec. Notably glVertex2i and the other integer vertex variants are
// still stubs in gl_stubs.v: during compilation they raise
// GL_INVALID_OPERATION and are neither executed nor recorded.
//
// glGenLists/glDeleteLists/glIsList/glListBase execute immediately and are
// correctly NOT compiled into the stream (GL 2.1 table 5.5); glNewList and
// glEndList issued while compiling are rejected with GL_INVALID_OPERATION per
// the spec, so no recording hooks exist for them.
//
// Replay goes through the real implementations (mv_gl_* helpers and
// submit_primitives), so an executed list renders exactly like its
// immediate-mode original and leaves the same persistent state behind
// (color, texcoord, matrices, clear color, blend, enables).

// One recorded command. Fields other than `op` are interpreted per op; see
// dl_run_command for the mapping.
struct DlCommand {
mut:
	op       u32
	mode     u32 // dl_op_primitive: glBegin mode; dl_op_matrix_mode: new matrix mode
	id       u32 // dl_op_call: display list name
	count    i32 // dl_op_call_lists: number of indices
	f        [4]f32
	u        [2]u32
	vertices []GlVertex // dl_op_primitive: captured vertex stream
	bytes    []u8       // dl_op_call_lists: private copy of the index buffer
}

const dl_op_primitive = u32(1)
const dl_op_color = u32(2)
const dl_op_texcoord = u32(3)
const dl_op_matrix_mode = u32(4)
const dl_op_load_identity = u32(5)
const dl_op_translate = u32(6)
const dl_op_rotate = u32(7)
const dl_op_scale = u32(8)
const dl_op_clear_color = u32(9)
const dl_op_blend_func = u32(10)
const dl_op_enable = u32(11)
const dl_op_disable = u32(12)
const dl_op_line_width = u32(13)
const dl_op_point_size = u32(14)
const dl_op_call = u32(15)
const dl_op_call_lists = u32(16)

// GL constants not present in gl.v; the dl_ prefix avoids module-wide name
// collisions.
const dl_gl_compile = u32(0x1300)
const dl_gl_compile_and_execute = u32(0x1301)
const dl_gl_byte = u32(0x1400)
const dl_gl_short = u32(0x1402)
const dl_gl_unsigned_short = u32(0x1403)
const dl_gl_int = u32(0x1404)
const dl_gl_unsigned_int = u32(0x1405)
const dl_gl_2_bytes = u32(0x1407)
const dl_gl_3_bytes = u32(0x1408)
const dl_gl_4_bytes = u32(0x1409)
const dl_gl_unsigned_int_8_8_8_8 = u32(0x8035)
const dl_gl_unsigned_int_8_8_8_8_rev = u32(0x8367)

// glCallList nesting limit (GL 2.1 section 5.4 guarantees at least 64 levels).
const dl_max_call_depth = 64

// Name allocation bitmap. Index 0 is reserved and never set: name 0 is never a
// display list.
__global dl_used = []bool{}

// Compiled command streams by name. A name set in dl_used without an entry
// here was allocated but never compiled; calling it executes an empty list.
__global dl_lists = map[u32][]DlCommand{}

__global dl_base = u32(0)
__global dl_compiling = false
__global dl_compiling_id = u32(0)
__global dl_record_buf = []DlCommand{}

// Nesting depth of currently executing display lists; 0 while no replay runs.
__global dl_replay_depth = 0

fn dl_allocated(list u32) bool {
	return list != 0 && int(list) < dl_used.len && dl_used[int(list)]
}

fn dl_alloc_range(count int) u32 {
	if dl_used.len == 0 {
		dl_used << false
	}
	// First fit: the lowest run of `count` consecutive free names.
	mut run_start := 0
	mut run_len := 0
	for i := 1; i < dl_used.len; i++ {
		if dl_used[i] {
			run_len = 0
			continue
		}
		if run_len == 0 {
			run_start = i
		}
		run_len++
		if run_len == count {
			for j in run_start .. run_start + count {
				dl_used[j] = true
			}
			return u32(run_start)
		}
	}
	// No hole is large enough: grow at the end.
	run_start = dl_used.len
	for _ in 0 .. count {
		dl_used << true
	}
	return u32(run_start)
}

@[export: 'glGenLists']
pub fn mv_gl_gen_lists(n i32) u32 {
	if current_gl_context() == unsafe { nil } {
		return 0
	}
	if n < 0 {
		set_gl_error(gl_invalid_value)
		return 0
	}
	if n == 0 {
		return 0
	}
	return dl_alloc_range(int(n))
}

@[export: 'glDeleteLists']
pub fn mv_gl_delete_lists(base u32, count i32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	if count < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	for i in 0 .. i64(count) {
		// u64 arithmetic: base + count may exceed the u32 range.
		id := u64(base) + u64(i)
		if id == 0 || id >= u64(dl_used.len) {
			continue
		}
		dl_used[int(id)] = false
		dl_lists.delete(u32(id))
		if dl_compiling && dl_compiling_id == u32(id) {
			// Deleting the list being compiled cancels compilation.
			dl_compiling = false
			dl_compiling_id = 0
			dl_record_buf = []DlCommand{}
		}
	}
}

@[export: 'glIsList']
pub fn mv_gl_is_list(list u32) u8 {
	if current_gl_context() == unsafe { nil } {
		return 0
	}
	if dl_allocated(list) {
		return 1
	}
	return 0
}

@[export: 'glListBase']
pub fn mv_gl_list_base(base u32) {
	if current_gl_context() == unsafe { nil } {
		return
	}
	dl_base = base
}

@[export: 'glNewList']
pub fn mv_gl_new_list(list u32, mode u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin || dl_compiling {
		set_gl_error(gl_invalid_operation)
		return
	}
	if mode != dl_gl_compile && mode != dl_gl_compile_and_execute {
		set_gl_error(gl_invalid_enum)
		return
	}
	if !dl_allocated(list) {
		set_gl_error(gl_invalid_value)
		return
	}
	dl_compiling = true
	dl_compiling_id = list
	// Redefining a list discards its previous content.
	dl_record_buf = []DlCommand{}
}

@[export: 'glEndList']
pub fn mv_gl_end_list() {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if !dl_compiling {
		set_gl_error(gl_invalid_operation)
		return
	}
	dl_lists[dl_compiling_id] = dl_record_buf
	dl_record_buf = []DlCommand{}
	dl_compiling = false
	dl_compiling_id = 0
	// GL_COMPILE_AND_EXECUTE needs no replay pass: every captured command also
	// executed inline as it was issued.
}

fn dl_execute_list(list u32, depth int) {
	if depth >= dl_max_call_depth {
		set_gl_error(gl_invalid_operation)
		return
	}
	if !dl_allocated(list) {
		set_gl_error(gl_invalid_value)
		return
	}
	cmds := dl_lists[list] or {
		// Allocated but never compiled: an empty list executes silently.
		return
	}
	dl_replay_depth++
	defer {
		dl_replay_depth--
	}
	for i in 0 .. cmds.len {
		dl_run_command(cmds[i], depth + 1)
	}
}

fn dl_run_command(cmd &DlCommand, depth int) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	match cmd.op {
		dl_op_primitive {
			// Replays a captured glBegin/glEnd pair through the same path
			// glEnd uses, so rendering matches the original draw.
			submit_primitives(mut ctx, cmd.mode, cmd.vertices)
		}
		dl_op_color {
			mv_gl_color4f(cmd.f[0], cmd.f[1], cmd.f[2], cmd.f[3])
		}
		dl_op_texcoord {
			mv_gl_tex_coord2f(cmd.f[0], cmd.f[1])
		}
		dl_op_matrix_mode {
			mv_gl_matrix_mode(cmd.mode)
		}
		dl_op_load_identity {
			mv_gl_load_identity()
		}
		dl_op_translate {
			dl_mult_current_matrix(dl_translate_matrix(cmd.f[0], cmd.f[1], cmd.f[2]))
		}
		dl_op_rotate {
			dl_mult_current_matrix(dl_rotate_matrix(cmd.f[0], cmd.f[1], cmd.f[2], cmd.f[3]))
		}
		dl_op_scale {
			dl_mult_current_matrix(dl_scale_matrix(cmd.f[0], cmd.f[1], cmd.f[2]))
		}
		dl_op_clear_color {
			mv_gl_clear_color(cmd.f[0], cmd.f[1], cmd.f[2], cmd.f[3])
		}
		dl_op_blend_func {
			mv_gl_blend_func(cmd.u[0], cmd.u[1])
		}
		dl_op_enable {
			mv_gl_enable(cmd.u[0])
		}
		dl_op_disable {
			mv_gl_disable(cmd.u[0])
		}
		dl_op_line_width, dl_op_point_size {
			// Recorded for stream fidelity; replay is a no-op because the gen9
			// path rasterizes triangles only and the module has no line width
			// or point size state. If such state is added later, replay these
			// ops through its implementation here.
		}
		dl_op_call {
			dl_execute_list(cmd.id, depth)
		}
		dl_op_call_lists {
			dl_run_call_lists(cmd.count, cmd.u[0], cmd.bytes.data, depth)
		}
		else {}
	}
}

fn dl_mult_current_matrix(m [16]f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	set_current_matrix(mut ctx, mul_mat4(get_current_matrix(ctx), m))
}

fn dl_translate_matrix(x f32, y f32, z f32) [16]f32 {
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
		x,
		y,
		z,
		1,
	]!
}

fn dl_scale_matrix(x f32, y f32, z f32) [16]f32 {
	return [
		x,
		0,
		0,
		0,
		0,
		y,
		0,
		0,
		0,
		0,
		z,
		0,
		0,
		0,
		0,
		1,
	]!
}

// Standard GL rotation about axis (x, y, z), column-major like the matrices in
// gl.v.
fn dl_rotate_matrix(angle_deg f32, x f32, y f32, z f32) [16]f32 {
	mut ax := x
	mut ay := y
	mut az := z
	l := f32(math.sqrt(f64(ax * ax + ay * ay + az * az)))
	if l == 0.0 {
		// Degenerate axis: the result is undefined in GL; use identity.
		return identity_mat4()
	}
	ax /= l
	ay /= l
	az /= l
	rad := f64(angle_deg) * (math.pi / 180.0)
	c := f32(math.cos(rad))
	s := f32(math.sin(rad))
	ic := 1.0 - c
	return [
		ax * ax * ic + c,
		ay * ax * ic + az * s,
		ax * az * ic - ay * s,
		f32(0),
		ax * ay * ic - az * s,
		ay * ay * ic + c,
		ay * az * ic + ax * s,
		f32(0),
		ax * az * ic + ay * s,
		ay * az * ic - ax * s,
		az * az * ic + c,
		f32(0),
		f32(0),
		f32(0),
		f32(0),
		f32(1),
	]!
}

fn dl_callists_type_size(typ u32) ?int {
	return match typ {
		dl_gl_byte, gl_unsigned_byte { 1 }
		dl_gl_short, dl_gl_unsigned_short { 2 }
		dl_gl_int, dl_gl_unsigned_int, gl_float { 4 }
		dl_gl_2_bytes { 2 }
		dl_gl_3_bytes { 3 }
		dl_gl_4_bytes { 4 }
		dl_gl_unsigned_int_8_8_8_8, dl_gl_unsigned_int_8_8_8_8_rev { 4 }
		else { none }
	}
}

// Decodes element `p` of a glCallLists buffer. Signed types wrap via two's
// complement, GL_FLOAT truncates as in C; GL_UNSIGNED_INT_8_8_8_8[_REV] read
// native-endian words like GL_UNSIGNED_INT.
fn dl_decode_callists_index(typ u32, p &u8) u32 {
	unsafe {
		match typ {
			dl_gl_byte { return u32(i8(*p)) }
			gl_unsigned_byte { return u32(*p) }
			dl_gl_short {
				mut v := i16(0)
				C.memcpy(&v, p, 2)
				return u32(v)
			}
			dl_gl_unsigned_short {
				mut v := u16(0)
				C.memcpy(&v, p, 2)
				return u32(v)
			}
			dl_gl_int {
				mut v := i32(0)
				C.memcpy(&v, p, 4)
				return u32(v)
			}
			dl_gl_unsigned_int, dl_gl_unsigned_int_8_8_8_8, dl_gl_unsigned_int_8_8_8_8_rev {
				mut v := u32(0)
				C.memcpy(&v, p, 4)
				return v
			}
			gl_float {
				mut v := f32(0)
				C.memcpy(&v, p, 4)
				return u32(v)
			}
			dl_gl_2_bytes { return u32(p[0]) << 8 | u32(p[1]) }
			dl_gl_3_bytes { return u32(p[0]) << 16 | u32(p[1]) << 8 | u32(p[2]) }
			dl_gl_4_bytes { return u32(p[0]) << 24 | u32(p[1]) << 16 | u32(p[2]) << 8 | u32(p[3]) }
			else { return 0 }
		}
	}
}

fn dl_copy_bytes(src voidptr, n_bytes u64) []u8 {
	if src == unsafe { nil } || n_bytes == 0 {
		return []u8{}
	}
	mut out := []u8{len: int(n_bytes)}
	unsafe {
		C.memcpy(out.data, src, n_bytes)
	}
	return out
}

fn dl_run_call_lists(count i32, typ u32, lists voidptr, depth int) {
	if lists == unsafe { nil } || count <= 0 {
		return
	}
	sz := dl_callists_type_size(typ) or { return }
	unsafe {
		p := &u8(lists)
		for i in 0 .. int(count) {
			num := dl_decode_callists_index(typ, p + i * sz)
			dl_execute_list(u32(u64(dl_base) + u64(num)), depth)
		}
	}
}

@[export: 'glCallList']
pub fn mv_gl_call_list(list u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if list == 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	if dl_should_record() {
		dl_record_buf << DlCommand{ op: dl_op_call, id: list }
	}
	dl_execute_list(list, 0)
}

@[export: 'glCallLists']
pub fn mv_gl_call_lists(n i32, typ u32, lists voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if ctx.in_begin {
		set_gl_error(gl_invalid_operation)
		return
	}
	if n < 0 {
		set_gl_error(gl_invalid_value)
		return
	}
	sz := dl_callists_type_size(typ) or {
		set_gl_error(gl_invalid_enum)
		return
	}
	if n > 0 && lists == unsafe { nil } {
		set_gl_error(gl_invalid_value)
		return
	}
	if n == 0 {
		return
	}
	if dl_should_record() {
		// The caller's buffer may be freed before the list executes: keep a
		// private copy of the raw indices; the list base is applied at
		// execution time, exactly like the immediate-mode call.
		dl_record_buf << DlCommand{
			op:    dl_op_call_lists
			count: n
			u:     [typ, 0]!
			bytes: dl_copy_bytes(lists, u64(n) * u64(sz))
		}
	}
	dl_run_call_lists(n, typ, lists, 0)
}

// dl_should_record reports whether commands issued right now must be captured
// into the display list being compiled. Commands replayed from a nested
// glCallList/glCallLists (dl_replay_depth > 0) are already represented by
// their recorded call op and must not be captured a second time.
fn dl_should_record() bool {
	return dl_compiling && dl_replay_depth == 0
}

// ---- recording hooks --------------------------------------------------------
//
// gl.v owns the immediate-mode entry points, so their capture points live
// there; this file only provides the hooks. Wiring one is a single guarded
// call in the matching gl.v function, placed after its validation so only
// accepted commands are recorded, e.g. in mv_gl_color4f:
//
//     if dl_should_record() {
//         dl_record_color(red, green, blue, alpha)
//     }
//
// Until a hook is wired, the matching command still executes during
// compilation but is not recorded (see the deviation note at the top).
// glColor* non-float variants convert to normalized floats and call
// dl_record_color. glVertex* needs no hook: the whole vertex stream is
// captured by dl_record_primitive, wired at the top of mv_gl_end with
// (ctx.begin_mode, ctx.vertices).

fn dl_record_primitive(mode u32, vertices []GlVertex) {
	dl_record_buf << DlCommand{
		op:       dl_op_primitive
		mode:     mode
		vertices: vertices.clone()
	}
}

fn dl_record_color(red f32, green f32, blue f32, alpha f32) {
	dl_record_buf << DlCommand{ op: dl_op_color, f: [red, green, blue, alpha]! }
}

fn dl_record_texcoord(s f32, t f32) {
	dl_record_buf << DlCommand{ op: dl_op_texcoord, f: [s, t, 0, 0]! }
}

fn dl_record_matrix_mode(mode u32) {
	dl_record_buf << DlCommand{ op: dl_op_matrix_mode, mode: mode }
}

fn dl_record_load_identity() {
	dl_record_buf << DlCommand{ op: dl_op_load_identity }
}

fn dl_record_translate(x f32, y f32, z f32) {
	dl_record_buf << DlCommand{ op: dl_op_translate, f: [x, y, z, 0]! }
}

fn dl_record_rotate(angle f32, x f32, y f32, z f32) {
	dl_record_buf << DlCommand{ op: dl_op_rotate, f: [angle, x, y, z]! }
}

fn dl_record_scale(x f32, y f32, z f32) {
	dl_record_buf << DlCommand{ op: dl_op_scale, f: [x, y, z, 0]! }
}

fn dl_record_clear_color(red f32, green f32, blue f32, alpha f32) {
	dl_record_buf << DlCommand{ op: dl_op_clear_color, f: [red, green, blue, alpha]! }
}

fn dl_record_blend_func(sfactor u32, dfactor u32) {
	dl_record_buf << DlCommand{ op: dl_op_blend_func, u: [sfactor, dfactor]! }
}

fn dl_record_enable(cap u32) {
	dl_record_buf << DlCommand{ op: dl_op_enable, u: [cap, 0]! }
}

fn dl_record_disable(cap u32) {
	dl_record_buf << DlCommand{ op: dl_op_disable, u: [cap, 0]! }
}

fn dl_record_line_width(width f32) {
	dl_record_buf << DlCommand{ op: dl_op_line_width, f: [width, 0, 0, 0]! }
}

fn dl_record_point_size(size f32) {
	dl_record_buf << DlCommand{ op: dl_op_point_size, f: [size, 0, 0, 0]! }
}

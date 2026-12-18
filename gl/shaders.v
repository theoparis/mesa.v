module gl

import strconv

// Shader & Program object API (GL 2.0 / GLSL 1.20 subset).
// Tracks shader source, compile/link status, attribute bindings, and uniform
// state. Programs drive the Gen9 fixed-function/textured EU kernels via
// uniform inspection (fg color, v_matrix transform, sampler2D presence) so
// glamor's shader compilation, linking, and uniform uploads succeed cleanly.

const gl_fragment_shader = u32(0x8b30)
const gl_vertex_shader = u32(0x8b31)
const gl_compile_status = u32(0x8b81)
const gl_link_status = u32(0x8b82)
const gl_info_log_length = u32(0x8b84)

fn program_uses_texture(ctx &Context) bool {
	if prog := ctx.programs[ctx.current_program] {
		return prog.uses_texture
	}
	return false
}

fn cstr_to_v(s &char, length i32) string {
	if s == unsafe { nil } {
		return ''
	}
	if length < 0 {
		return unsafe { cstring_to_vstring(s) }
	}
	return unsafe { tos(&u8(s), int(length)).clone() }
}

@[export: 'glCreateShader']
pub fn mv_gl_create_shader(shader_type u32) u32 {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return 0
	}
	if shader_type != gl_vertex_shader && shader_type != gl_fragment_shader {
		set_gl_error(gl_invalid_enum)
		return 0
	}
	id := ctx.next_shader_id
	ctx.next_shader_id++
	ctx.shaders[id] = &ShaderObject{
		id:  id
		typ: shader_type
	}
	return id
}

@[export: 'glDeleteShader']
pub fn mv_gl_delete_shader(shader u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || shader == 0 {
		return
	}
	ctx.shaders.delete(shader)
}

@[export: 'glShaderSource']
pub fn mv_gl_shader_source(shader u32, count i32, strings &&char, lengths &i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || count < 0 || strings == unsafe { nil } {
		return
	}
	mut sh := ctx.shaders[shader] or {
		set_gl_error(gl_invalid_value)
		return
	}
	mut src := ''
	for i in 0 .. int(count) {
		s := unsafe { strings[i] }
		l := if lengths != unsafe { nil } { unsafe { lengths[i] } } else { i32(-1) }
		src += cstr_to_v(s, l)
	}
	sh.source = src
}

@[export: 'glCompileShader']
pub fn mv_gl_compile_shader(shader u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	mut sh := ctx.shaders[shader] or {
		set_gl_error(gl_invalid_value)
		return
	}
	sh.compiled = sh.source.len > 0
	sh.log = ''
}

@[export: 'glGetShaderiv']
pub fn mv_gl_get_shaderiv(shader u32, pname u32, params &i32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } || params == unsafe { nil } {
		return
	}
	sh := ctx.shaders[shader] or {
		set_gl_error(gl_invalid_value)
		return
	}
	unsafe {
		*params = match pname {
			gl_compile_status {
				if sh.compiled { i32(1) } else { i32(0) }
			}
			gl_info_log_length { i32(sh.log.len + 1) }
			else { i32(0) }
		}
	}
}

@[export: 'glGetShaderInfoLog']
pub fn mv_gl_get_shader_info_log(shader u32, max_length i32, length &i32, info_log &char) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } || max_length <= 0 || info_log == unsafe { nil } {
		return
	}
	sh := ctx.shaders[shader] or { return }
	n := if sh.log.len < int(max_length) - 1 { sh.log.len } else { int(max_length) - 1 }
	if n > 0 {
		unsafe {
			C.memcpy(info_log, sh.log.str, u64(n))
		}
	}
	unsafe {
		info_log[n] = 0
	}
	if length != unsafe { nil } {
		unsafe {
			*length = i32(n)
		}
	}
}

@[export: 'glCreateProgram']
pub fn mv_gl_create_program() u32 {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return 0
	}
	id := ctx.next_shader_id
	ctx.next_shader_id++
	ctx.programs[id] = &ProgramObject{
		id:                id
		attrib_locs:       map[string]u32{}
		uniform_locs:      map[string]i32{}
		uniforms:          map[i32]&UniformValue{}
		next_uniform:      1
		solid_fg_loc:      -1
		v_matrix_loc:      -1
		fill_offset_loc:   -1
		fill_size_inv_loc: -1
		sampler_loc:       -1
		mask_sampler_loc:  -1
		vp_matrix_loc:     -1
		offset_loc:        -1
		u_size_loc:        -1
		tex_sampler_loc:   -1
		atlas_dim_inv:     1.0
	}
	return id
}

@[export: 'glDeleteProgram']
pub fn mv_gl_delete_program(program u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || program == 0 {
		return
	}
	if ctx.current_program == program {
		ctx.current_program = 0
	}
	ctx.programs.delete(program)
}

@[export: 'glAttachShader']
pub fn mv_gl_attach_shader(program u32, shader u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	mut prog := ctx.programs[program] or {
		set_gl_error(gl_invalid_value)
		return
	}
	sh := ctx.shaders[shader] or {
		set_gl_error(gl_invalid_value)
		return
	}
	if sh.typ == gl_vertex_shader {
		prog.vs_id = shader
		prog.vs_src = sh.source
	} else {
		prog.fs_id = shader
		prog.fs_src = sh.source
	}
}

@[export: 'glDetachShader']
pub fn mv_gl_detach_shader(program u32, shader u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	mut prog := ctx.programs[program] or { return }
	if prog.vs_id == shader {
		prog.vs_id = 0
	}
	if prog.fs_id == shader {
		prog.fs_id = 0
	}
}

@[export: 'glBindAttribLocation']
pub fn mv_gl_bind_attrib_location(program u32, index u32, name &char) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || name == unsafe { nil } {
		return
	}
	mut prog := ctx.programs[program] or { return }
	prog.attrib_locs[unsafe { cstring_to_vstring(name) }] = index
}

struct AlphaCutout {
	uniform   string
	component int
	literal   f32
}

// Recognize the fixed texture path's supported discard form:
// vec4 sampled = texture(...); if (sampled.a < cutoff) discard;
// The Gen9 alpha test sees the fixed kernel's (sample alpha * vertex alpha).
// This equals sampled alpha for opaque vertex tints.
fn parse_alpha_cutout(src &string) AlphaCutout {
	if !src.contains('discard') {
		return AlphaCutout{}
	}
	code := src.fields().join('')
	for statement in code.split(';') {
		if !statement.ends_with('discard') {
			continue
		}
		start := statement.last_index('if(') or { continue }
		end := statement.index_after(')', start + 3) or { continue }
		tail := statement[end + 1..]
		if tail != 'discard' && tail != '{discard' {
			continue
		}
		left, right := statement[start + 3..end].split_once('<') or { continue }
		if !left.ends_with('.a') || !code.contains('vec4${left[..left.len - 2]}=texture(') {
			continue
		}
		if value := strconv.atof64(right) {
			return AlphaCutout{ literal: f32(value) }
		}
		if name, swizzle := right.split_once('.') {
			if swizzle.len == 1 && code.contains('uniformvec4${name};') {
				if component := 'xyzw'.index(swizzle) {
					return AlphaCutout{ uniform: name, component: component }
				}
			}
		} else if code.contains('uniformfloat${right};') {
			return AlphaCutout{ uniform: right }
		}
	}
	return AlphaCutout{}
}

fn (prog &ProgramObject) cutout_ref() f32 {
	cutout := &prog.alpha_cutout
	if cutout.uniform.len == 0 {
		return cutout.literal
	}
	loc := prog.uniform_locs[cutout.uniform] or { return 0 }
	value := prog.uniforms[loc] or { return 0 }
	return value.fvals[cutout.component]
}

@[export: 'glLinkProgram']
pub fn mv_gl_link_program(program u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	mut prog := ctx.programs[program] or {
		set_gl_error(gl_invalid_value)
		return
	}
	prog.uses_texture = false
	mut fs_src := prog.fs_src
	if fs := ctx.shaders[prog.fs_id] {
		if fs.source.len > 0 {
			fs_src = fs.source
		}
	}
	// Only treat a program as textured if the fragment shader actually declares
	// a sampler2D uniform; glamor's GLSL 1.20 header includes `#define texture texture2D`
	// even on solid-fill shaders.
	prog.uses_texture = fs_src.contains('sampler2D')
	prog.alpha_cutout = parse_alpha_cutout(&fs_src)
	// The fixed texture kernel can sample one source. Prefer the array
	// sampler over auxiliary 2D lookups (e.g. animation metadata).
	prog.array_sampler = ''
	for statement in fs_src.split(';') {
		words := statement.fields()
		for i in 1 .. words.len - 1 {
			if words[i - 1] == 'uniform' && words[i] == 'sampler2DArray' {
				prog.array_sampler = words[i + 1]
				break
			}
		}
		if prog.array_sampler.len != 0 {
			break
		}
	}
	prog.uses_mask = fs_src.contains('mask_sampler') && fs_src.contains('source_sampler')
	mut vs_src := prog.vs_src
	if vs := ctx.shaders[prog.vs_id] {
		if vs.source.len > 0 {
			vs_src = vs.source
		}
	}
	mut fs_src2 := prog.fs_src
	if fs := ctx.shaders[prog.fs_id] {
		if fs.source.len > 0 {
			fs_src2 = fs.source
		}
	}
	prog.atlas_dim_inv = 1.0
	src_for_atlas := if vs_src.contains('ATLAS_DIM_INV') { vs_src } else { fs_src2 }
	if idx := src_for_atlas.index('#define ATLAS_DIM_INV ') {
		rest := src_for_atlas[idx + 22..].trim_left(' \t')
		mut end := 0
		for end < rest.len && rest[end] != `\n` && rest[end] != `\r` && rest[end] != ` ` && rest[end] != `\t` {
			end++
		}
		if end > 0 {
			val := rest[..end].f32()
			if val > 0.0 {
				prog.atlas_dim_inv = val
			}
		}
	}
	prog.linked = true
	prog.log = ''
}

@[export: 'glGetProgramiv']
pub fn mv_gl_get_programiv(program u32, pname u32, params &i32) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } || params == unsafe { nil } {
		return
	}
	prog := ctx.programs[program] or {
		set_gl_error(gl_invalid_value)
		return
	}
	unsafe {
		*params = match pname {
			gl_link_status {
				if prog.linked { i32(1) } else { i32(0) }
			}
			gl_info_log_length { i32(prog.log.len + 1) }
			else { i32(0) }
		}
	}
}

@[export: 'glGetProgramInfoLog']
pub fn mv_gl_get_program_info_log(program u32, max_length i32, length &i32, info_log &char) {
	ctx := current_gl_context()
	if ctx == unsafe { nil } || max_length <= 0 || info_log == unsafe { nil } {
		return
	}
	prog := ctx.programs[program] or { return }
	n := if prog.log.len < int(max_length) - 1 { prog.log.len } else { int(max_length) - 1 }
	if n > 0 {
		unsafe {
			C.memcpy(info_log, prog.log.str, u64(n))
		}
	}
	unsafe {
		info_log[n] = 0
	}
	if length != unsafe { nil } {
		unsafe {
			*length = i32(n)
		}
	}
}

@[export: 'glUseProgram']
pub fn mv_gl_use_program(program u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if program != 0 && program !in ctx.programs {
		set_gl_error(gl_invalid_value)
		return
	}
	ctx.current_program = program
}

@[export: 'glGetUniformLocation']
pub fn mv_gl_get_uniform_location(program u32, name &char) i32 {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || name == unsafe { nil } {
		return -1
	}
	mut prog := ctx.programs[program] or {
		set_gl_error(gl_invalid_value)
		return -1
	}
	n := unsafe { cstring_to_vstring(name) }
	if loc := prog.uniform_locs[n] {
		return loc
	}
	loc := prog.next_uniform
	prog.next_uniform++
	prog.uniform_locs[n] = loc
	prog.uniforms[loc] = &UniformValue{
		name: n
		loc:  loc
	}
	if n == 'fg' || n == 'color' || n == 'u_color' || n == 'source' {
		prog.solid_fg_loc = loc
	}
	if n == 'v_matrix' {
		prog.v_matrix_loc = loc
	}
	if n == 'fill_offset' {
		prog.fill_offset_loc = loc
	}
	if n == 'fill_size_inv' {
		prog.fill_size_inv_loc = loc
	}
	if n == prog.array_sampler || (prog.array_sampler.len == 0
		&& (n == 'sampler' || n == 'source_sampler' || n == 'atlas')) {
		prog.sampler_loc = loc
	}
	if n == 'mask_sampler' {
		prog.mask_sampler_loc = loc
		if prog.sampler_loc < 0 && prog.array_sampler.len == 0 {
			prog.sampler_loc = loc
		}
	}
	if n == 'u_vp' || n == 'vp' || n == 'mvp' || n == 'u_mvp' || n == 'proj' {
		prog.vp_matrix_loc = loc
	}
	if n == 'u_offset' || n == 'offset' {
		prog.offset_loc = loc
	}
	if n == 'u_size' {
		prog.u_size_loc = loc
	}
	if n == 'tex' || n == 'u_tex' || n == 'texture' {
		prog.tex_sampler_loc = loc
		if prog.sampler_loc < 0 && prog.array_sampler.len == 0 {
			prog.sampler_loc = loc
		}
	}
	return loc
}

fn ensure_uniform(mut prog ProgramObject, loc i32) ?&UniformValue {
	if loc <= 0 {
		return none
	}
	if u := prog.uniforms[loc] {
		return u
	}
	return none
}

@[export: 'glUniform1i']
pub fn mv_gl_uniform1i(location i32, v0 i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || ctx.current_program == 0 {
		return
	}
	mut prog := ctx.programs[ctx.current_program] or { return }
	mut u := ensure_uniform(mut prog, location) or { return }
	u.ivals[0] = v0
	u.count = 1
}

@[export: 'glUniform1f']
pub fn mv_gl_uniform1f(location i32, v0 f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || ctx.current_program == 0 {
		return
	}
	mut prog := ctx.programs[ctx.current_program] or { return }
	mut u := ensure_uniform(mut prog, location) or { return }
	u.fvals[0] = v0
	u.count = 1
}

@[export: 'glUniform1fv']
pub fn mv_gl_uniform1fv(location i32, count i32, value &f32) {
	if count <= 0 || value == unsafe { nil } {
		return
	}
	mv_gl_uniform1f(location, unsafe { value[0] })
}

@[export: 'glUniform2f']
pub fn mv_gl_uniform2f(location i32, v0 f32, v1 f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || ctx.current_program == 0 {
		return
	}
	mut prog := ctx.programs[ctx.current_program] or { return }
	mut u := ensure_uniform(mut prog, location) or { return }
	u.fvals[0] = v0
	u.fvals[1] = v1
	u.count = 2
}

@[export: 'glUniform2fv']
pub fn mv_gl_uniform2fv(location i32, count i32, value &f32) {
	if count <= 0 || value == unsafe { nil } {
		return
	}
	unsafe {
		mv_gl_uniform2f(location, value[0], value[1])
	}
}

@[export: 'glUniform4f']
pub fn mv_gl_uniform4f(location i32, v0 f32, v1 f32, v2 f32, v3 f32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || ctx.current_program == 0 {
		return
	}
	mut prog := ctx.programs[ctx.current_program] or { return }
	mut u := ensure_uniform(mut prog, location) or { return }
	u.fvals[0] = v0
	u.fvals[1] = v1
	u.fvals[2] = v2
	u.fvals[3] = v3
	u.count = 4
}

@[export: 'glUniform4fv']
pub fn mv_gl_uniform4fv(location i32, count i32, value &f32) {
	if count <= 0 || value == unsafe { nil } {
		return
	}
	unsafe {
		mv_gl_uniform4f(location, value[0], value[1], value[2], value[3])
	}
}

@[export: 'glUniform4ui']
pub fn mv_gl_uniform4ui(location i32, v0 u32, v1 u32, v2 u32, v3 u32) {
	mv_gl_uniform4f(location, f32(v0), f32(v1), f32(v2), f32(v3))
}

@[export: 'glUniformMatrix3fv']
pub fn mv_gl_uniform_matrix3fv(location i32, count i32, transpose u8, value &f32) {
	_ = transpose
	if count <= 0 || value == unsafe { nil } {
		return
	}
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || ctx.current_program == 0 {
		return
	}
	mut prog := ctx.programs[ctx.current_program] or { return }
	mut u := ensure_uniform(mut prog, location) or { return }
	for i in 0 .. 9 {
		u.fvals[i] = unsafe { value[i] }
	}
	u.count = 9
}

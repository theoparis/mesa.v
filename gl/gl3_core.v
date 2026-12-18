module gl

import drm
import intel.gen9

// GL 3.x+ entry points required by sokol_gfx (SOKOL_GLCORE + EGL):
// glGetStringi, samplers, renderbuffers, clearBuffer*, drawElementsInstanced,
// uniform*v/Matrix4fv, getAttribLocation, stencil/blend/colorMaski, etc.

const gl_extension_list = [
	c'GL_OES_EGL_image',
	c'GL_ARB_framebuffer_object',
	c'GL_EXT_framebuffer_object',
	c'GL_ARB_vertex_array_object',
	c'GL_OES_vertex_array_object',
	c'GL_ARB_texture_border_clamp',
	c'GL_OES_texture_border_clamp',
	c'GL_ARB_texture_non_power_of_two',
	c'GL_ARB_texture_rg',
	c'GL_EXT_texture_format_BGRA8888',
	c'GL_ARB_map_buffer_range',
	c'GL_EXT_unpack_subimage',
	c'GL_ARB_texture_swizzle',
	c'GL_ARB_sampler_objects',
	// GL_ARB_instanced_arrays is deliberately NOT advertised: glamor would
	// then emit gl_VertexID-driven instanced draws that require executing the
	// app's GLSL. Without it, glamor falls back to its GL_QUADS path
	// (glamor.c: "if glsl >= 130 && !instanced_arrays -> glsl_version = 120").
	c'GL_ARB_framebuffer_sRGB',
]

@[export: 'glGetStringi']
pub fn mv_gl_get_stringi(name u32, index u32) &char {
	if current_gl_context() == unsafe { nil } {
		return unsafe { &char(nil) }
	}
	if name != gl_extensions {
		set_gl_error(gl_invalid_enum)
		return unsafe { &char(nil) }
	}
	if int(index) >= gl_extension_list.len {
		set_gl_error(gl_invalid_value)
		return unsafe { &char(nil) }
	}
	return gl_extension_list[index]
}

@[export: 'glGetAttribLocation']
pub fn mv_gl_get_attrib_location(program u32, name &char) i32 {
	ctx := current_gl_context()
	if ctx == unsafe { nil } || name == unsafe { nil } {
		return -1
	}
	prog := ctx.programs[program] or { return -1 }
	n := unsafe { cstring_to_vstring(name) }
	if loc := prog.attrib_locs[n] {
		return i32(loc)
	}
	return match n {
		'primitive', 'position', 'v_position', 'a_pos', 'pos' { 0 }
		'v_texcoord0', 'v_texcoord', 'source', 'a_uv', 'uv', 'uvl' { 1 }
		'v_texcoord1', 'a_layer', 'layer' { 2 }
		'a_color', 'color', 'col' { 3 }
		'a_light', 'light' { 4 }
		else { -1 }
	}
}

@[export: 'glUniform1iv']
pub fn mv_gl_uniform1iv(location i32, count i32, value &i32) {
	if count <= 0 || value == unsafe { nil } {
		return
	}
	mv_gl_uniform1i(location, unsafe { value[0] })
}

@[export: 'glUniform2iv']
pub fn mv_gl_uniform2iv(location i32, count i32, value &i32) {
	if count <= 0 || value == unsafe { nil } {
		return
	}
	unsafe { mv_gl_uniform2f(location, f32(value[0]), f32(value[1])) }
}

@[export: 'glUniform3fv']
pub fn mv_gl_uniform3fv(location i32, count i32, value &f32) {
	if count <= 0 || value == unsafe { nil } {
		return
	}
	unsafe { mv_gl_uniform4f(location, value[0], value[1], value[2], 0.0) }
}

@[export: 'glUniform3iv']
pub fn mv_gl_uniform3iv(location i32, count i32, value &i32) {
	if count <= 0 || value == unsafe { nil } {
		return
	}
	unsafe { mv_gl_uniform4f(location, f32(value[0]), f32(value[1]), f32(value[2]), 0.0) }
}

@[export: 'glUniform4iv']
pub fn mv_gl_uniform4iv(location i32, count i32, value &i32) {
	if count <= 0 || value == unsafe { nil } {
		return
	}
	unsafe { mv_gl_uniform4f(location, f32(value[0]), f32(value[1]), f32(value[2]), f32(value[3])) }
}

@[export: 'glUniformMatrix4fv']
pub fn mv_gl_uniform_matrix4fv(location i32, count i32, transpose u8, value &f32) {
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
	for i in 0 .. 16 {
		u.fvals[i] = unsafe { value[i] }
	}
	u.count = 16
}

@[export: 'glVertexAttribIPointer']
pub fn mv_gl_vertex_attrib_ipointer(index u32, size i32, typ u32, stride i32, ptr voidptr) {
	mv_gl_vertex_attrib_pointer(index, size, typ, 0, stride, ptr)
}

@[export: 'glDrawElementsInstanced']
pub fn mv_gl_draw_elements_instanced(mode u32, count i32, typ u32, indices voidptr, instancecount i32) {
	if instancecount <= 0 {
		return
	}
	for _ in 0 .. int(instancecount) {
		mv_gl_draw_elements(mode, count, typ, indices)
	}
}

@[export: 'glClearBufferfv']
pub fn mv_gl_clear_bufferfv(buffer u32, drawbuffer i32, value &f32) {
	_ = drawbuffer
	if current_gl_context() == unsafe { nil } || value == unsafe { nil } {
		return
	}
	unsafe {
		if buffer == 0x1800 { // GL_COLOR
			mv_gl_clear_color(value[0], value[1], value[2], value[3])
			mv_gl_clear(gl_color_buffer_bit)
		} else if buffer == 0x1801 { // GL_DEPTH
			mv_gl_clear_depth(f64(value[0]))
			mv_gl_clear(gl_depth_buffer_bit)
		}
	}
}

@[export: 'glClearBufferiv']
pub fn mv_gl_clear_bufferiv(buffer u32, drawbuffer i32, value &i32) {
	_ = buffer
	_ = drawbuffer
	_ = value
}

@[export: 'glClearBufferfi']
pub fn mv_gl_clear_bufferfi(buffer u32, drawbuffer i32, depth f32, stencil i32) {
	_ = buffer
	_ = drawbuffer
	_ = stencil
	if current_gl_context() == unsafe { nil } {
		return
	}
	mv_gl_clear_depth(f64(depth))
	mv_gl_clear(gl_depth_buffer_bit)
}

@[export: 'glGenSamplers']
pub fn mv_gl_gen_samplers(n i32, samplers &u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || n < 0 || samplers == unsafe { nil } {
		return
	}
	for i in 0 .. int(n) {
		id := ctx.next_sampler_id
		ctx.next_sampler_id++
		ctx.samplers[id] = &SamplerObject{ id: id }
		unsafe { samplers[i] = id }
	}
}

@[export: 'glDeleteSamplers']
pub fn mv_gl_delete_samplers(n i32, samplers &u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || n < 0 || samplers == unsafe { nil } {
		return
	}
	for i in 0 .. int(n) {
		id := unsafe { samplers[i] }
		for u in 0 .. 16 {
			if ctx.bound_samplers[u] == id {
				ctx.bound_samplers[u] = 0
			}
		}
		ctx.samplers.delete(id)
	}
}

@[export: 'glBindSampler']
pub fn mv_gl_bind_sampler(unit u32, sampler u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || unit >= 16 {
		return
	}
	if sampler != 0 && sampler !in ctx.samplers {
		ctx.samplers[sampler] = &SamplerObject{ id: sampler }
	}
	ctx.bound_samplers[unit] = sampler
}

@[export: 'glSamplerParameteri']
pub fn mv_gl_sampler_parameteri(sampler u32, pname u32, param i32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	mut s := ctx.samplers[sampler] or { return }
	match pname {
		gl_texture_min_filter { s.min_linear = (param == gl_linear || param == 0x2703) }
		gl_texture_mag_filter { s.mag_linear = (param == gl_linear) }
		gl_texture_wrap_s {
			s.clamp_s = (param == gl_clamp || param == gl_clamp_to_edge || param == gl_clamp_to_border)
		}
		gl_texture_wrap_t {
			s.clamp_t = (param == gl_clamp || param == gl_clamp_to_edge || param == gl_clamp_to_border)
		}
		else {}
	}
}

@[export: 'glSamplerParameterf']
pub fn mv_gl_sampler_parameterf(sampler u32, pname u32, param f32) {
	mv_gl_sampler_parameteri(sampler, pname, i32(param))
}

@[export: 'glSamplerParameterfv']
pub fn mv_gl_sampler_parameterfv(sampler u32, pname u32, params &f32) {
	_ = sampler
	_ = pname
	_ = params
}

@[export: 'glGenRenderbuffers']
pub fn mv_gl_gen_renderbuffers(n i32, renderbuffers &u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || n < 0 || renderbuffers == unsafe { nil } {
		return
	}
	for i in 0 .. int(n) {
		id := ctx.next_rbo_id
		ctx.next_rbo_id++
		ctx.rbos[id] = &RenderbufferObject{ id: id }
		unsafe { renderbuffers[i] = id }
	}
}

@[export: 'glDeleteRenderbuffers']
pub fn mv_gl_delete_renderbuffers(n i32, renderbuffers &u32) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || n < 0 || renderbuffers == unsafe { nil } {
		return
	}
	for i in 0 .. int(n) {
		id := unsafe { renderbuffers[i] }
		if ctx.bound_rbo == id {
			ctx.bound_rbo = 0
		}
		ctx.rbos.delete(id)
	}
}

@[export: 'glBindRenderbuffer']
pub fn mv_gl_bind_renderbuffer(target u32, renderbuffer u32) {
	_ = target
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if renderbuffer != 0 && renderbuffer !in ctx.rbos {
		ctx.rbos[renderbuffer] = &RenderbufferObject{ id: renderbuffer }
	}
	ctx.bound_rbo = renderbuffer
}

@[export: 'glRenderbufferStorage']
pub fn mv_gl_renderbuffer_storage(target u32, internalformat u32, width i32, height i32) {
	_ = target
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || ctx.bound_rbo == 0 {
		return
	}
	mut rbo := ctx.rbos[ctx.bound_rbo] or { return }
	rbo.format = internalformat
	rbo.width = int(width)
	rbo.height = int(height)
}

@[export: 'glRenderbufferStorageMultisample']
pub fn mv_gl_renderbuffer_storage_multisample(target u32, samples i32, internalformat u32, width i32, height i32) {
	_ = samples
	mv_gl_renderbuffer_storage(target, internalformat, width, height)
}

@[export: 'glFramebufferRenderbuffer']
pub fn mv_gl_framebuffer_renderbuffer(target u32, attachment u32, renderbuffertarget u32, renderbuffer u32) {
	_ = target
	_ = renderbuffertarget
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } || ctx.bound_draw_fbo == 0 {
		return
	}
	mut fb := ensure_fbo(mut ctx, ctx.bound_draw_fbo)
	if attachment == 0x8d00 || attachment == 0x821a { // GL_DEPTH_ATTACHMENT / GL_DEPTH_STENCIL_ATTACHMENT
		fb.depth_rbo_id = renderbuffer
	} else if attachment == gl_color_attachment0 {
		fb.color_rbo_id = renderbuffer
		if renderbuffer != 0 {
			fb.color_tex_id = 0
		}
	}
}

@[export: 'glFramebufferTextureLayer']
pub fn mv_gl_framebuffer_texture_layer(target u32, attachment u32, texture u32, level i32, layer i32) {
	_ = layer
	mv_gl_framebuffer_texture_2d(target, attachment, gl_texture_2d, texture, level)
}

@[export: 'glDrawBuffers']
pub fn mv_gl_draw_buffers(n i32, bufs &u32) {
	_ = n
	_ = bufs
}

@[export: 'glBlitFramebuffer']
pub fn mv_gl_blit_framebuffer(sx0 i32, sy0 i32, sx1 i32, sy1 i32, dx0 i32, dy0 i32, dx1 i32, dy1 i32, mask u32, filter u32) {
	_ = sx0
	_ = sy0
	_ = sx1
	_ = sy1
	_ = dx0
	_ = dy0
	_ = dx1
	_ = dy1
	_ = mask
	_ = filter
}

@[export: 'glBindBufferBase']
pub fn mv_gl_bind_buffer_base(target u32, index u32, buffer u32) {
	_ = target
	_ = index
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	ctx.bound_uniform_buf = buffer
}

@[export: 'glBlendEquationSeparate']
pub fn mv_gl_blend_equation_separate(mode_rgb u32, mode_alpha u32) {
	_ = mode_rgb
	_ = mode_alpha
}

@[export: 'glColorMaski']
pub fn mv_gl_color_maski(buf u32, r u8, g u8, b u8, a u8) {
	if buf == 0 {
		mv_gl_color_mask(r, g, b, a)
	}
}

@[export: 'glStencilFuncSeparate']
pub fn mv_gl_stencil_func_separate(face u32, func u32, ref i32, mask u32) {
	_ = face
	mv_gl_stencil_func(func, ref, mask)
}

@[export: 'glStencilOpSeparate']
pub fn mv_gl_stencil_op_separate(face u32, sfail u32, dpfail u32, dppass u32) {
	_ = face
	mv_gl_stencil_op(sfail, dpfail, dppass)
}

@[export: 'glCompressedTexImage2D']
pub fn mv_gl_compressed_tex_image_2d(target u32, level i32, internalformat u32, width i32, height i32, border i32, image_size i32, data voidptr) {
	_ = target
	_ = level
	_ = internalformat
	_ = width
	_ = height
	_ = border
	_ = image_size
	_ = data
	set_gl_error(gl_invalid_enum)
}

@[export: 'glCompressedTexImage3D']
pub fn mv_gl_compressed_tex_image_3d(target u32, level i32, internalformat u32, width i32, height i32, depth i32, border i32, image_size i32, data voidptr) {
	_ = target
	_ = level
	_ = internalformat
	_ = width
	_ = height
	_ = depth
	_ = border
	_ = image_size
	_ = data
	set_gl_error(gl_invalid_enum)
}

// Keep unused gen9 import satisfied cleanly when sampler helpers expand later.
const gl3_gen9_clamp_marker = gen9.cull_none

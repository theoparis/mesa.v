module gl

import drm
import intel.gen9

#flag -ldl
#include <dlfcn.h>

fn C.dlsym(handle voidptr, symbol &char) voidptr

const egl_success = u32(0x3000)
const egl_not_initialized = u32(0x3001)
const egl_bad_alloc = u32(0x3003)
const egl_bad_attribute = u32(0x3004)
const egl_bad_context = u32(0x3006)
const egl_bad_current_surface = u32(0x3007)
const egl_bad_display = u32(0x3008)
const egl_bad_match = u32(0x3009)
const egl_bad_parameter = u32(0x300c)
const egl_bad_surface = u32(0x300d)

const egl_none = i32(0x3038)
const egl_false = u32(0)
const egl_true = u32(1)

const egl_alpha_size = i32(0x3021)
const egl_blue_size = i32(0x3022)
const egl_green_size = i32(0x3023)
const egl_red_size = i32(0x3024)
const egl_depth_size = i32(0x3025)
const egl_stencil_size = i32(0x3026)
const egl_config_caveat = i32(0x3027)
const egl_config_id = i32(0x3028)
const egl_native_renderable = i32(0x302d)
const egl_native_visual_id = i32(0x302e)
const egl_native_visual_type = i32(0x302f)
const egl_surface_type = i32(0x3033)
const egl_buffer_size = i32(0x3020)
const egl_renderable_type = i32(0x3040)
const egl_conformant = i32(0x3042)
const egl_context_client_version = i32(0x3098)
const egl_context_major_version = i32(0x3098)
const egl_context_minor_version = i32(0x30fb)
const egl_width = i32(0x3057)
const egl_height = i32(0x3056)

const egl_pbuffer_bit = i32(0x0001)
const egl_pixmap_bit = i32(0x0002)
const egl_window_bit = i32(0x0004)
const egl_opengl_bit = i32(0x0008)

const egl_opengl_api = u32(0x30a2)
const egl_vendor = i32(0x3053)
const egl_version = i32(0x3054)
const egl_extensions = i32(0x3055)
const egl_client_apis = i32(0x308d)
const egl_draw = i32(0x3059)
const egl_read = i32(0x305a)

const egl_platform_gbm_mesa = u32(0x31d7)
const egl_platform_surfaceless_mesa = u32(0x31dd)
const egl_bad_native_window = u32(0x300b)

// page-readable probe for foreign native-display pointers: the kernel checks
// address validity during the pipe write and returns EFAULT instead of
// faulting, so dereferencing KmsNativeHandle magic stays crash-free
fn native_ptr_readable(ptr voidptr) bool {
	if ptr == unsafe { nil } {
		return false
	}
	mut fds := [2]i32{}
	if C.pipe(&fds[0]) != 0 {
		return false
	}
	defer {
		C.close(fds[0])
		C.close(fds[1])
	}
	return C.write(fds[1], ptr, 1) == 1
}

fn resolve_kms_handle(ptr voidptr) ?&drm.KmsDisplay {
	if ptr == unsafe { nil } || !native_ptr_readable(ptr) {
		return none
	}
	h := unsafe { &drm.KmsNativeHandle(ptr) }
	if h.magic != drm.kms_native_magic || h.kms == unsafe { nil } {
		return none
	}
	return h.kms
}

@[export: 'eglGetDisplay']
pub fn mv_egl_get_display(display_id voidptr) voidptr {
	d := get_default_display()
	if !g_display.initialized {
		// a caller may hand us a KmsNativeHandle produced by drm.open_kms_display
		// (mvcon); gbm/X display pointers fail the magic check harmlessly and
		// fall back to the default render node (mesa-v is single-GPU)
		if kms := resolve_kms_handle(display_id) {
			g_display.kms = kms
		}
	}
	return d
}

@[export: 'eglGetPlatformDisplay']
pub fn mv_egl_get_platform_display(platform u32, native_display voidptr, attrib_list &i64) voidptr {
	_ = attrib_list
	if platform != 0 && platform != egl_platform_surfaceless_mesa && platform != egl_platform_gbm_mesa {
		set_egl_error(egl_bad_parameter)
		return unsafe { nil }
	}
	return mv_egl_get_display(native_display)
}

// glamor resolves the display through eglGetPlatformDisplayEXT; gbm devices
// share the Device identity (the gbm device is created from the same DRM fd).
@[export: 'eglGetPlatformDisplayEXT']
pub fn mv_egl_get_platform_display_ext(platform u32, native_display voidptr, attrib_list &i32) voidptr {
	_ = attrib_list
	if platform != 0 && platform != egl_platform_surfaceless_mesa && platform != egl_platform_gbm_mesa {
		set_egl_error(egl_bad_parameter)
		return unsafe { nil }
	}
	return mv_egl_get_display(native_display)
}

fn get_default_display() voidptr {
	if g_display == unsafe { nil } {
		g_display = &Display{}
		g_config = &Config{}
	}
	return voidptr(g_display)
}

@[export: 'eglInitialize']
pub fn mv_egl_initialize(dpy voidptr, major &i32, minor &i32) u32 {
	if dpy == unsafe { nil } || dpy != voidptr(g_display) {
		set_egl_error(egl_bad_display)
		return egl_false
	}
	mut disp := g_display
	if !disp.initialized {
		if disp.kms != unsafe { nil } {
			mgr := drm.new_bufmgr(disp.kms.fd) or {
				set_egl_error(egl_not_initialized)
				return egl_false
			}
			disp.fd = disp.kms.fd
			disp.owns_fd = false
			disp.mgr = mgr
			disp.mgr_valid = true
			disp.initialized = true
		} else {
			fd := drm.open_default_render_node() or {
				set_egl_error(egl_not_initialized)
				return egl_false
			}
			mgr := drm.new_bufmgr(fd) or {
				drm.close_fd(fd)
				set_egl_error(egl_not_initialized)
				return egl_false
			}
			disp.fd = fd
			disp.owns_fd = true
			disp.mgr = mgr
			disp.mgr_valid = true
			disp.initialized = true
		}
	}
	if major != unsafe { nil } {
		unsafe {
			*major = 1
		}
	}
	if minor != unsafe { nil } {
		unsafe {
			*minor = 4
		}
	}
	return egl_true
}

@[export: 'eglTerminate']
pub fn mv_egl_terminate(dpy voidptr) u32 {
	if dpy == unsafe { nil } || dpy != voidptr(g_display) {
		set_egl_error(egl_bad_display)
		return egl_false
	}
	if g_current_display == g_display {
		g_current_display = &Display(unsafe { nil })
		g_current_context = &Context(unsafe { nil })
		g_draw_surface = &Surface(unsafe { nil })
		g_read_surface = &Surface(unsafe { nil })
	}
	mut disp := g_display
	if disp.mgr_valid {
		gen9.flush_render_batch() or {}
		gen9.invalidate_shader_cache()
		disp.mgr.destroy()
		disp.mgr_valid = false
	}
	if disp.owns_fd && disp.fd > 0 {
		drm.close_fd(disp.fd)
	}
	disp.fd = 0
	disp.owns_fd = false
	disp.kms = unsafe { nil }
	disp.initialized = false
	return egl_true
}

@[export: 'eglBindAPI']
pub fn mv_egl_bind_api(api u32) u32 {
	if api != egl_opengl_api {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	g_client_api = api
	return egl_true
}

@[export: 'eglQueryAPI']
pub fn mv_egl_query_api() u32 {
	return g_client_api
}

fn display_ready(dpy voidptr) bool {
	if dpy == unsafe { nil } || dpy != voidptr(g_display) {
		set_egl_error(egl_bad_display)
		return false
	}
	if !g_display.initialized {
		set_egl_error(egl_not_initialized)
		return false
	}
	return true
}

const egl_extensions_client = c'EGL_EXT_platform_base EGL_MESA_platform_gbm EGL_EXT_platform_gbm'
const egl_extensions_display = c'EGL_KHR_surfaceless_context EGL_KHR_no_config_context EGL_EXT_platform_base EGL_MESA_platform_gbm EGL_EXT_platform_gbm EGL_KHR_image_base EGL_KHR_image EGL_EXT_image_dma_buf_import EGL_MESA_image_dma_buf_export'

@[export: 'eglQueryString']
pub fn mv_egl_query_string(dpy voidptr, name i32) &char {
	// EGL 1.5: querying EGL_EXTENSIONS with EGL_NO_DISPLAY returns the client
	// extension list (what glamor probes before creating a display)
	if dpy == unsafe { nil } && name == egl_extensions {
		return egl_extensions_client
	}
	if !display_ready(dpy) {
		return unsafe { &char(nil) }
	}
	return match name {
		egl_vendor { c'mesa-v' }
		egl_version { c'1.4 mesa-v' }
		egl_extensions { egl_extensions_display }
		egl_client_apis { c'OpenGL' }
		else {
			set_egl_error(egl_bad_parameter)
			unsafe { &char(nil) }
		}
	}
}

fn config_matches(attrib_list &i32) !bool {
	if attrib_list == unsafe { nil } {
		return true
	}
	mut i := 0
	for {
		attr := unsafe { attrib_list[i] }
		if attr == egl_none {
			break
		}
		val := unsafe { attrib_list[i + 1] }
		match attr {
			egl_red_size, egl_green_size, egl_blue_size, egl_alpha_size {
				if val > 8 || val < 0 {
					return false
				}
			}
			egl_buffer_size {
				if val > 32 || val < 0 {
					return false
				}
			}
			egl_depth_size, egl_stencil_size {
				if val > 0 {
					return false
				}
			}
			egl_surface_type {
				if val != 0 && (val & (egl_pbuffer_bit | egl_window_bit)) == 0 {
					return false
				}
			}
			egl_renderable_type {
				if val != 0 && (val & egl_opengl_bit) == 0 {
					return false
				}
			}
			egl_config_caveat {
				if val != 0 {
					return false
				}
			}
			egl_conformant, egl_native_visual_type, egl_native_visual_id, egl_native_renderable {
				// No constraints beyond the single pbuffer config.
			}
			else {
				return error('unknown EGL attribute ${attr}')
			}
		}
		i += 2
	}
	return true
}

@[export: 'eglChooseConfig']
pub fn mv_egl_choose_config(dpy voidptr, attrib_list &i32, configs &voidptr, config_size i32, num_config &i32) u32 {
	if !display_ready(dpy) {
		return egl_false
	}
	if num_config == unsafe { nil } {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	matches := config_matches(attrib_list) or {
		set_egl_error(egl_bad_attribute)
		return egl_false
	}
	count := if matches { i32(1) } else { i32(0) }
	if configs != unsafe { nil } && config_size > 0 && matches {
		unsafe {
			configs[0] = voidptr(g_config)
		}
	}
	unsafe {
		*num_config = count
	}
	return egl_true
}

@[export: 'eglGetConfigs']
pub fn mv_egl_get_configs(dpy voidptr, configs &voidptr, config_size i32, num_config &i32) u32 {
	if !display_ready(dpy) {
		return egl_false
	}
	if num_config == unsafe { nil } {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	if configs != unsafe { nil } && config_size > 0 {
		unsafe {
			configs[0] = voidptr(g_config)
		}
	}
	unsafe {
		*num_config = 1
	}
	return egl_true
}

@[export: 'eglCreateContext']
pub fn mv_egl_create_context(dpy voidptr, config voidptr, share_context voidptr, attrib_list &i32) voidptr {
	if !display_ready(dpy) {
		return unsafe { nil }
	}
	if config != unsafe { nil } && config != voidptr(g_config) {
		set_egl_error(egl_bad_match)
		return unsafe { nil }
	}
	if g_client_api != egl_opengl_api {
		set_egl_error(egl_bad_match)
		return unsafe { nil }
	}
	if share_context != unsafe { nil } {
		set_egl_error(egl_bad_context)
		return unsafe { nil }
	}
	if attrib_list != unsafe { nil } {
		mut i := 0
		for {
			attr := unsafe { attrib_list[i] }
			if attr == egl_none {
				break
			}
			val := unsafe { attrib_list[i + 1] }
			match attr {
				egl_context_client_version, egl_context_major_version {
					if val != 1 {
						set_egl_error(egl_bad_match)
						return unsafe { nil }
					}
				}
				egl_context_minor_version {
					if val != 0 {
						set_egl_error(egl_bad_match)
						return unsafe { nil }
					}
				}
				else {
					set_egl_error(egl_bad_attribute)
					return unsafe { nil }
				}
			}
			i += 2
		}
	}
	mut ctx := new_gl_context()
	return voidptr(ctx)
}

@[export: 'eglDestroyContext']
pub fn mv_egl_destroy_context(dpy voidptr, ctx voidptr) u32 {
	if !display_ready(dpy) {
		return egl_false
	}
	if ctx == unsafe { nil } {
		set_egl_error(egl_bad_context)
		return egl_false
	}
	if voidptr(g_current_context) == ctx {
		g_current_context = &Context(unsafe { nil })
		g_draw_surface = &Surface(unsafe { nil })
		g_read_surface = &Surface(unsafe { nil })
	}
	return egl_true
}

@[export: 'eglCreatePbufferSurface']
pub fn mv_egl_create_pbuffer_surface(dpy voidptr, config voidptr, attrib_list &i32) voidptr {
	if !display_ready(dpy) {
		return unsafe { nil }
	}
	if config != voidptr(g_config) {
		set_egl_error(egl_bad_match)
		return unsafe { nil }
	}
	mut width := i32(0)
	mut height := i32(0)
	if attrib_list != unsafe { nil } {
		mut i := 0
		for {
			attr := unsafe { attrib_list[i] }
			if attr == egl_none {
				break
			}
			val := unsafe { attrib_list[i + 1] }
			match attr {
				egl_width {
					width = val
				}
				egl_height {
					height = val
				}
				else {
					set_egl_error(egl_bad_attribute)
					return unsafe { nil }
				}
			}
			i += 2
		}
	}
	if width <= 0 || height <= 0 || width > 8192 || height > 8192 {
		set_egl_error(egl_bad_parameter)
		return unsafe { nil }
	}
	pitch := ((u32(width) * 4 + 63) / 64) * 64
	size := u64(pitch) * u64(height)
	buffer := g_display.mgr.alloc('egl pbuffer', size, 4096) or {
		set_egl_error(egl_bad_alloc)
		return unsafe { nil }
	}
	surface := &Surface{
		display: g_display
		width:   int(width)
		height:  int(height)
		pitch:   pitch
		buffer:  buffer
	}
	return voidptr(surface)
}

@[export: 'eglCreateWindowSurface']
pub fn mv_egl_create_window_surface(dpy voidptr, config voidptr, win voidptr, attrib_list &i32) voidptr {
	_ = attrib_list
	if !display_ready(dpy) {
		return unsafe { nil }
	}
	if config != voidptr(g_config) {
		set_egl_error(egl_bad_match)
		return unsafe { nil }
	}
	kms := resolve_kms_handle(win) or { g_display.kms }
	if kms == unsafe { nil } || kms.width <= 0 || kms.height <= 0 {
		set_egl_error(egl_bad_native_window)
		return unsafe { nil }
	}
	pitch := ((u32(kms.width) * 4 + 63) / 64) * 64
	size := u64(pitch) * u64(kms.height)
	bo0 := g_display.mgr.alloc('egl window 0', size, 4096) or {
		set_egl_error(egl_bad_alloc)
		return unsafe { nil }
	}
	bo1 := g_display.mgr.alloc('egl window 1', size, 4096) or {
		bo0.unref()
		set_egl_error(egl_bad_alloc)
		return unsafe { nil }
	}
	fb0 := kms.add_fb2(&bo0, u32(kms.width), u32(kms.height), pitch) or {
		bo0.unref()
		bo1.unref()
		set_egl_error(egl_bad_alloc)
		return unsafe { nil }
	}
	fb1 := kms.add_fb2(&bo1, u32(kms.width), u32(kms.height), pitch) or {
		kms.rm_fb(fb0)
		bo0.unref()
		bo1.unref()
		set_egl_error(egl_bad_alloc)
		return unsafe { nil }
	}
	surface := &Surface{
		display:   g_display
		width:     kms.width
		height:    kms.height
		pitch:     pitch
		is_bgra:   true
		is_window: true
		buffers:   [bo0, bo1]!
		fb_ids:    [fb0, fb1]!
		back_idx:  0
		kms:       kms
	}
	return voidptr(surface)
}

fn current_surface(s voidptr) bool {
	return s != unsafe { nil } && (s == voidptr(g_draw_surface) || s == voidptr(g_read_surface))
}

@[export: 'eglDestroySurface']
pub fn mv_egl_destroy_surface(dpy voidptr, surface voidptr) u32 {
	if !display_ready(dpy) {
		return egl_false
	}
	if surface == unsafe { nil } {
		set_egl_error(egl_bad_surface)
		return egl_false
	}
	if current_surface(surface) {
		set_egl_error(egl_bad_current_surface)
		return egl_false
	}
	mut s := &Surface(surface)
	if s.is_window {
		if s.kms != unsafe { nil } {
			s.kms.restore_crtc()
		}
		for i in 0 .. 2 {
			s.buffers[i].wait(gl_wait_timeout_ns) or {}
			if s.kms != unsafe { nil } && s.fb_ids[i] != 0 {
				s.kms.rm_fb(s.fb_ids[i])
				s.fb_ids[i] = 0
			}
			s.buffers[i].unref()
		}
		return egl_true
	}
	wait_surface(s) or {}
	s.buffer.unref()
	return egl_true
}

@[export: 'eglMakeCurrent']
pub fn mv_egl_make_current(dpy voidptr, draw voidptr, read voidptr, ctx voidptr) u32 {
	if !display_ready(dpy) {
		return egl_false
	}
	if ctx == unsafe { nil } {
		if draw != unsafe { nil } || read != unsafe { nil } {
			set_egl_error(egl_bad_match)
			return egl_false
		}
		g_current_display = &Display(unsafe { nil })
		g_current_context = &Context(unsafe { nil })
		g_draw_surface = &Surface(unsafe { nil })
		g_read_surface = &Surface(unsafe { nil })
		return egl_true
	}
	if draw == unsafe { nil } && read == unsafe { nil } {
		// EGL_KHR_surfaceless_context: bind the context without surfaces
		g_current_display = g_display
		g_current_context = &Context(ctx)
		g_draw_surface = &Surface(unsafe { nil })
		g_read_surface = &Surface(unsafe { nil })
		return egl_true
	}
	if draw == unsafe { nil } || read == unsafe { nil } {
		set_egl_error(egl_bad_surface)
		return egl_false
	}
	draw_s := &Surface(draw)
	read_s := &Surface(read)
	if draw_s.display != g_display || read_s.display != g_display {
		set_egl_error(egl_bad_surface)
		return egl_false
	}
	mut c := &Context(ctx)
	if c.viewport[2] == 0 || c.viewport[3] == 0 {
		c.viewport = [0, 0, draw_s.width, draw_s.height]!
	}
	if c.scissor[2] == 0 || c.scissor[3] == 0 {
		c.scissor = [0, 0, draw_s.width, draw_s.height]!
	}
	g_current_display = g_display
	g_current_context = c
	g_draw_surface = draw_s
	g_read_surface = read_s
	return egl_true
}

@[export: 'eglGetCurrentContext']
pub fn mv_egl_get_current_context() voidptr {
	return voidptr(g_current_context)
}

@[export: 'eglGetCurrentDisplay']
pub fn mv_egl_get_current_display() voidptr {
	return voidptr(g_current_display)
}

@[export: 'eglGetCurrentSurface']
pub fn mv_egl_get_current_surface(which i32) voidptr {
	if which == egl_draw {
		return voidptr(g_draw_surface)
	}
	if which == egl_read {
		return voidptr(g_read_surface)
	}
	set_egl_error(egl_bad_parameter)
	return unsafe { nil }
}

@[export: 'eglQuerySurface']
pub fn mv_egl_query_surface(dpy voidptr, surface voidptr, attribute i32, value &i32) u32 {
	if !display_ready(dpy) {
		return egl_false
	}
	if surface == unsafe { nil } || value == unsafe { nil } {
		set_egl_error(egl_bad_surface)
		return egl_false
	}
	s := &Surface(surface)
	unsafe {
		*value = match attribute {
			egl_width { i32(s.width) }
			egl_height { i32(s.height) }
			egl_config_id { i32(1) }
			else { i32(0) }
		}
	}
	if attribute != egl_width && attribute != egl_height && attribute != egl_config_id {
		set_egl_error(egl_bad_attribute)
		return egl_false
	}
	return egl_true
}

@[export: 'eglSwapBuffers']
pub fn mv_egl_swap_buffers(dpy voidptr, surface voidptr) u32 {
	if !display_ready(dpy) {
		return egl_false
	}
	if surface == unsafe { nil } {
		set_egl_error(egl_bad_surface)
		return egl_false
	}
	gen9.flush_render_batch() or {}
	mut s := &Surface(surface)
	if s.is_window && s.kms != unsafe { nil } {
		idx := s.back_idx
		s.buffers[idx].wait(gl_wait_timeout_ns) or {
			set_egl_error(egl_bad_surface)
			return egl_false
		}
		s.kms.present(s.fb_ids[idx]) or {
			set_egl_error(egl_bad_surface)
			return egl_false
		}
		s.back_idx = 1 - idx
	}
	return egl_true
}

@[export: 'eglGetError']
pub fn mv_egl_get_error() u32 {
	err := g_egl_error
	g_egl_error = egl_success
	return err
}



const egl_context_client_type = i32(0x3097)

// libepoxy identifies the client API through eglQueryContext(
// EGL_CONTEXT_CLIENT_TYPE); without it epoxy aborts on GL 2.0+ dispatch.
@[export: 'eglQueryContext']
pub fn mv_egl_query_context(dpy voidptr, ctx voidptr, attribute i32, value &i32) u32 {
	if !display_ready(dpy) || ctx == unsafe { nil } || value == unsafe { nil } {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	match attribute {
		egl_context_client_type {
			unsafe { value[0] = i32(egl_opengl_api) }
			return egl_true
		}
		i32(egl_context_client_version) {
			unsafe { value[0] = 1 }
			return egl_true
		}
		egl_config_id {
			unsafe { value[0] = 1 }
			return egl_true
		}
		else {
			set_egl_error(egl_bad_attribute)
			return egl_false
		}
	}
}

@[export: 'eglGetProcAddress']
pub fn mv_egl_get_proc_address(name &char) voidptr {
	if name == unsafe { nil } {
		return unsafe { nil }
	}
	ptr := C.dlsym(unsafe { nil }, name)
	if ptr != unsafe { nil } {
		return ptr
	}
	// unknown entry point: return a harmless stub instead of NULL so callers
	// such as libepoxy do not abort; the stub ignores its arguments and
	// returns 0 (EGL_FALSE / EGL_NO_* / NULL handle)
	return C.dlsym(unsafe { nil }, c'mv_egl_generic_stub')
}

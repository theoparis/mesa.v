module gl

import drm
import intel.gen9
import time

#flag -ldl
#include <dlfcn.h>
#include "@VMODROOT/gl/x11_present.h"
#flag @VMODROOT/gl/x11_present.c
#include "@VMODROOT/gl/trace_gl.h"
#flag @VMODROOT/gl/trace_gl.c

fn C.dlsym(handle voidptr, symbol &char) voidptr
fn C.mv_x11_default_visual_id(x_dpy voidptr) i32
fn C.mv_x11_win_create(x_dpy voidptr, win usize, out_w &i32, out_h &i32) voidptr
fn C.mv_x11_win_query_size(handle voidptr, out_w &i32, out_h &i32)
fn C.mv_x11_win_present(handle voidptr, bgra_pixels voidptr, w i32, h i32, pitch u32) i32
fn C.mv_x11_win_destroy(handle voidptr)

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
const egl_opengl_es2_bit = i32(0x0004)
const egl_opengl_es3_bit = i32(0x0040)
const egl_opengl_es_api = u32(0x30a0)

const egl_opengl_api = u32(0x30a2)
const egl_vendor = i32(0x3053)
const egl_version = i32(0x3054)
const egl_extensions = i32(0x3055)
const egl_client_apis = i32(0x308d)
const egl_draw = i32(0x3059)
const egl_read = i32(0x305a)

const egl_platform_gbm_mesa = u32(0x31d7)
const egl_platform_surfaceless_mesa = u32(0x31dd)
const egl_platform_x11_ext = u32(0x31d5)
const egl_bad_native_window = u32(0x300b)
const egl_sample_buffers = i32(0x3032)
const egl_samples = i32(0x3031)
const egl_transparent_type = i32(0x3034)
const egl_max_pbuffer_width = i32(0x302c)
const egl_max_pbuffer_height = i32(0x302a)
const egl_max_pbuffer_pixels = i32(0x302b)
const egl_min_swap_interval = i32(0x303b)
const egl_max_swap_interval = i32(0x303c)
const egl_bind_to_texture_rgb = i32(0x3039)
const egl_bind_to_texture_rgba = i32(0x303a)
const egl_level = i32(0x3029)
const egl_context_opengl_profile_mask = i32(0x30fd)
const egl_context_flags_khr = i32(0x30fc)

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
		if kms := resolve_kms_handle(display_id) {
			g_display.kms = kms
			g_display.x11_display = unsafe { nil }
		} else if display_id != unsafe { nil } {
			// Remember potential X11 Display* for eglGetConfigAttrib(EGL_NATIVE_VISUAL_ID)
			// and eglCreateWindowSurface (validated lazily via XGetGeometry/XDefaultVisual).
			g_display.x11_display = display_id
		}
	}
	return d
}

@[export: 'eglGetPlatformDisplay']
pub fn mv_egl_get_platform_display(platform u32, native_display voidptr, attrib_list &i64) voidptr {
	_ = attrib_list
	if platform != 0 && platform != egl_platform_surfaceless_mesa && platform != egl_platform_gbm_mesa && platform != egl_platform_x11_ext {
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
	if platform != 0 && platform != egl_platform_surfaceless_mesa && platform != egl_platform_gbm_mesa && platform != egl_platform_x11_ext {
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
	disp.init_count++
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
	if g_display.init_count > 1 {
		// Another user (glamor on a surviving screen, GLX) still owns the
		// display; keep the bufmgr and every live EGLImage/texture/FBO valid.
		g_display.init_count--
		return egl_true
	}
	g_display.init_count = 0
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
	// The same Gen9 GL supports ES2/ES3-style API requests; the ES-specific
	// differences are reported through eglQueryString(EGL_CLIENT_APIS) and
	// eglQueryContext.
	if api != egl_opengl_api && api != egl_opengl_es_api {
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

const egl_extensions_client = c'EGL_EXT_platform_base EGL_MESA_platform_gbm EGL_EXT_platform_gbm EGL_KHR_platform_gbm EGL_KHR_platform_x11 EGL_EXT_platform_x11 EGL_MESA_platform_surfaceless'
const egl_extensions_display = c'EGL_KHR_create_context EGL_KHR_surfaceless_context EGL_KHR_no_config_context EGL_EXT_platform_base EGL_MESA_platform_gbm EGL_EXT_platform_gbm EGL_KHR_platform_x11 EGL_EXT_platform_x11 EGL_KHR_image_base EGL_KHR_image EGL_EXT_image_dma_buf_import EGL_EXT_image_dma_buf_import_modifiers EGL_MESA_image_dma_buf_export'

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
		egl_client_apis { c'OpenGL OpenGL_ES' }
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
			egl_depth_size {
				if val > 24 || val < 0 {
					return false
				}
			}
			egl_stencil_size {
				if val > 8 || val < 0 {
					return false
				}
			}
			egl_sample_buffers, egl_samples {
				if val > 1 {
					return false
				}
			}
			egl_surface_type {
				if val != 0 && (val & (egl_pbuffer_bit | egl_window_bit)) == 0 {
					return false
				}
			}
			egl_renderable_type {
				if val != 0 && (val & (egl_opengl_bit | egl_opengl_es2_bit | egl_opengl_es3_bit)) == 0 {
					return false
				}
			}
			egl_config_caveat {
				if val != 0 && val != egl_none {
					return false
				}
			}
			egl_conformant, egl_native_visual_type, egl_native_visual_id, egl_native_renderable,
			egl_level, egl_transparent_type, egl_bind_to_texture_rgb, egl_bind_to_texture_rgba {
				// Satisfied by our single RGBA8+D24S8 config.
			}
			else {
				// Ignore unknown attributes gracefully rather than rejecting standard EGL queries.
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

@[export: 'eglGetConfigAttrib']
pub fn mv_egl_get_config_attrib(dpy voidptr, config voidptr, attribute i32, value &i32) u32 {
	if !display_ready(dpy) {
		return egl_false
	}
	if config != voidptr(g_config) {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	if value == unsafe { nil } {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	mut v := i32(0)
	match attribute {
		egl_config_id { v = 1 }
		egl_buffer_size { v = 32 }
		egl_red_size, egl_green_size, egl_blue_size, egl_alpha_size { v = 8 }
		egl_depth_size { v = 24 }
		egl_stencil_size { v = 8 }
		egl_sample_buffers, egl_samples { v = 0 }
		egl_surface_type { v = egl_pbuffer_bit | egl_window_bit }
		egl_renderable_type, egl_conformant {
			v = egl_opengl_bit | egl_opengl_es2_bit | egl_opengl_es3_bit
		}
		egl_config_caveat, egl_transparent_type { v = egl_none }
		egl_native_renderable { v = i32(egl_true) }
		egl_native_visual_type { v = 4 } // TrueColor
		egl_native_visual_id {
			vid := C.mv_x11_default_visual_id(g_display.x11_display)
			v = if vid != 0 { vid } else { i32(0x21) }
		}
		egl_max_pbuffer_width, egl_max_pbuffer_height { v = 4096 }
		egl_max_pbuffer_pixels { v = 4096 * 4096 }
		egl_min_swap_interval { v = 0 }
		egl_max_swap_interval { v = 1 }
		egl_bind_to_texture_rgb, egl_bind_to_texture_rgba { v = i32(egl_true) }
		egl_level { v = 0 }
		else {
			set_egl_error(egl_bad_attribute)
			return egl_false
		}
	}
	unsafe {
		*value = v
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
	if g_client_api != egl_opengl_api && g_client_api != egl_opengl_es_api {
		set_egl_error(egl_bad_match)
		return unsafe { nil }
	}
	if share_context != unsafe { nil } {
		set_egl_error(egl_bad_context)
		return unsafe { nil }
	}
	mut major := i32(1)
	mut minor := i32(0)
	mut profile := i32(1)
	mut flags := i32(0)
	if attrib_list != unsafe { nil } {
		mut i := 0
		for {
			attr := unsafe { attrib_list[i] }
			if attr == egl_none {
				break
			}
			val := unsafe { attrib_list[i + 1] }
			match attr {
				egl_context_major_version {
					major = val
					if val < 1 || val > 4 {
						set_egl_error(egl_bad_match)
						return unsafe { nil }
					}
				}
				egl_context_minor_version {
					minor = val
					if val < 0 || val > 6 {
						set_egl_error(egl_bad_match)
						return unsafe { nil }
					}
				}
				egl_context_opengl_profile_mask { profile = val }
				egl_context_flags_khr { flags = val }
				else {
					set_egl_error(egl_bad_attribute)
					return unsafe { nil }
				}
			}
			i += 2
		}
	}
	if flags & ~i32(7) != 0 {
		set_egl_error(egl_bad_attribute)
		return unsafe { nil }
	}
	// Robust access is not supported. Forward compatibility starts at GL 3.0.
	if flags & 4 != 0 || (flags & 2 != 0 && major < 3) {
		set_egl_error(egl_bad_match)
		return unsafe { nil }
	}
	if major < 3 || (major == 3 && minor < 2) {
		profile = 2
	} else if profile != 1 && profile != 2 {
		set_egl_error(egl_bad_match)
		return unsafe { nil }
	}
	mut ctx := new_gl_context()
	ctx.gl_profile_mask = profile
	// EGL and GL assign opposite bit positions to debug and forward-compatible.
	ctx.gl_context_flags = ((flags & 1) << 1) | ((flags & 2) >> 1)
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
	if kms != unsafe { nil } && kms.width > 0 && kms.height > 0 {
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
	// X11 Window surface: probe geometry via lazy libX11.
	if g_display.x11_display != unsafe { nil } && win != unsafe { nil } {
		mut xw := i32(0)
		mut xh := i32(0)
		x11_win := C.mv_x11_win_create(g_display.x11_display, usize(win), &xw, &xh)
		if x11_win != unsafe { nil } && xw > 0 && xh > 0 {
			pitch := ((u32(xw) * 4 + 63) / 64) * 64
			size := u64(pitch) * u64(xh)
			bo := g_display.mgr.alloc('egl x11 window', size, 4096) or {
				C.mv_x11_win_destroy(x11_win)
				set_egl_error(egl_bad_alloc)
				return unsafe { nil }
			}
			surface := &Surface{
				display: g_display
				width:   int(xw)
				height:  int(xh)
				pitch:   pitch
				is_bgra: true
				buffer:  bo
				x11_win: x11_win
			}
			return voidptr(surface)
		}
	}
	set_egl_error(egl_bad_native_window)
	return unsafe { nil }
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
	if s.has_depth {
		s.depth_bo.wait(gl_wait_timeout_ns) or {}
		s.depth_bo.unref()
		s.has_depth = false
	}
	if s.x11_win != unsafe { nil } {
		C.mv_x11_win_destroy(s.x11_win)
		s.x11_win = unsafe { nil }
	}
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
	mut s := &Surface(surface)
	if s.x11_win != unsafe { nil } && (attribute == egl_width || attribute == egl_height) {
		mut nw := i32(s.width)
		mut nh := i32(s.height)
		C.mv_x11_win_query_size(s.x11_win, &nw, &nh)
		if nw > 0 && nh > 0 && (int(nw) != s.width || int(nh) != s.height) {
			wait_surface(s) or {}
			s.buffer.unref()
			pitch := ((u32(nw) * 4 + 63) / 64) * 64
			if bo := g_display.mgr.alloc('egl x11 window', u64(pitch) * u64(nh), 4096) {
				s.buffer = bo
				s.width = int(nw)
				s.height = int(nh)
				s.pitch = pitch
			}
			if s.has_depth {
				s.depth_bo.wait(gl_wait_timeout_ns) or {}
				s.depth_bo.unref()
				s.has_depth = false
			}
		}
	}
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

@[export: 'eglSwapInterval']
pub fn mv_egl_swap_interval(dpy voidptr, interval i32) u32 {
	if !display_ready(dpy) {
		return egl_false
	}
	if interval < 0 {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	g_display.swap_interval = int(interval)
	return egl_true
}

fn vblank_wait(fd int) {
	if drm.wait_vblank(fd) != 0 {
		time.sleep(8 * time.millisecond)
	}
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
	wait_for_vblank := g_display.swap_interval > 0 && g_display.fd >= 0
	if wait_for_vblank && g_display.kms != unsafe { nil } {
		vblank_wait(g_display.fd)
	}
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
	} else if s.x11_win != unsafe { nil } {
		// Resize backing BO if window was resized since last frame.
		mut nw := i32(s.width)
		mut nh := i32(s.height)
		C.mv_x11_win_query_size(s.x11_win, &nw, &nh)
		s.buffer.wait(gl_wait_timeout_ns) or {
			set_egl_error(egl_bad_surface)
			return egl_false
		}
		if mapped := s.buffer.map(false) {
			C.mv_x11_win_present(s.x11_win, mapped, i32(s.width), i32(s.height), s.pitch)
			s.buffer.unmap() or {}
		}
		if nw > 0 && nh > 0 && (int(nw) != s.width || int(nh) != s.height) {
			s.buffer.unref()
			pitch := ((u32(nw) * 4 + 63) / 64) * 64
			if bo := g_display.mgr.alloc('egl x11 window', u64(pitch) * u64(nh), 4096) {
				s.buffer = bo
				s.width = int(nw)
				s.height = int(nh)
				s.pitch = pitch
			}
			if s.has_depth {
				s.depth_bo.wait(gl_wait_timeout_ns) or {}
				s.depth_bo.unref()
				s.has_depth = false
			}
		}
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

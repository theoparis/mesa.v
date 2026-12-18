module gl

import drm
import intel.gen9

// EGLImageKHR (EGL_KHR_image_base, EGL_EXT_image_dma_buf_import,
// EGL_MESA_image_dma_buf_export) + GL_OES_EGL_image
// (glEGLImageTargetTexture2DOES).

const egl_image_magic = u64(0x6d65736176696d67) // 'mesavimg'

const egl_native_pixmap_khr = u32(0x30b0)
const gl_renderbuffer = u32(0x8d41)
const egl_gl_texture_2d_khr = u32(0x30b1)
const egl_linux_dma_buf_ext = u32(0x3270)

// Mirror of gbm.Bo prefix so EGL_NATIVE_PIXMAP_KHR can import a gbm_bo*
// directly without creating a circular link dependency on libgbm.
const gbm_bo_magic = u64(0x6d65736176303032) // 'mesav002'

struct GbmBoMirror {
	device   voidptr
	surface  voidptr
	handle   u32
	width    u32
	height   u32
	stride   u32
	format   u32
	size     u64
	ibbo     voidptr
	imported bool
	magic    u64
}

struct CPrimeHandleToFdGl {
	handle u32
	flags  u32
mut:
	fd i32
}

struct GbmDeviceMirror {
	fd    int
	magic u64
}

const gbm_device_magic = u64(0x6d65736176303031) // 'mesav001'
const drm_ioctl_prime_handle_to_fd = u64(0xc00c642d)
const drm_cloexec_flag = u32(0x80000)

fn C.drmIoctl(fd int, request u64, arg voidptr) int

const egl_linux_drm_fourcc_ext = i32(0x3271)
const egl_dma_buf_plane0_fd_ext = i32(0x3272)
const egl_dma_buf_plane0_offset_ext = i32(0x3273)
const egl_dma_buf_plane0_pitch_ext = i32(0x3274)
const egl_dma_buf_plane0_modifier_lo_ext = i32(0x3443)
const egl_dma_buf_plane0_modifier_hi_ext = i32(0x3444)

// DRM fourcc values used by glamor / GBM
const drm_fourcc_xrgb8888 = u32(0x34325258) // 'XR24'
const drm_fourcc_argb8888 = u32(0x34325241) // 'AR24'
const drm_fourcc_xbgr8888 = u32(0x34324258) // 'XB24'
const drm_fourcc_abgr8888 = u32(0x34324241) // 'AB24'
const drm_fourcc_r8 = u32(0x20203852) // 'R8  '
const drm_fourcc_rgbx8888 = u32(0x34325852) // 'RX24'
const drm_fourcc_bgrx8888 = u32(0x34325842) // 'BX24'
const drm_fourcc_rgba8888 = u32(0x34324152) // 'RA24'
const drm_fourcc_bgra8888 = u32(0x34324142) // 'BA24'

// Formats a single-plane, linear EGLImage can store and sample. Keep this in
// sync with fourcc_to_hw.
const egl_dma_buf_formats = [i32(drm_fourcc_argb8888), drm_fourcc_xrgb8888, drm_fourcc_abgr8888,
	drm_fourcc_xbgr8888, drm_fourcc_rgba8888, drm_fourcc_rgbx8888, drm_fourcc_bgra8888,
	drm_fourcc_bgrx8888, drm_fourcc_r8]

@[heap]
struct EglImage {
mut:
	magic     u64
	display   &Display
	width     int
	height    int
	pitch     u32
	bpp       u32
	fourcc    u32
	hw_format u32
	hw_scs    u32
	is_bgra   bool
	bo        drm.Buffer
}

// Keep live EGLImages GC-rooted while C callers hold opaque EGLImageKHR handles.
__global g_egl_images = []&EglImage{}

fn fourcc_to_hw(fourcc u32) ?(u32, u32, u32, bool) {
	return match fourcc {
		drm_fourcc_argb8888, drm_fourcc_xrgb8888 {
			u32(4), gen9.surface_format_bgra8, gen9.scs_rgba, true
		}
		drm_fourcc_abgr8888, drm_fourcc_xbgr8888 {
			u32(4), gen9.surface_format_rgba8, gen9.scs_rgba, false
		}
		drm_fourcc_rgba8888, drm_fourcc_rgbx8888 {
			u32(4), gen9.surface_format_rgba8, gen9.scs_rgba, false
		}
		drm_fourcc_bgra8888, drm_fourcc_bgrx8888 {
			u32(4), gen9.surface_format_bgra8, gen9.scs_rgba, true
		}
		drm_fourcc_r8 {
			u32(1), gen9.surface_format_r8, gen9.scs_red_only, false
		}
		else {
			none
		}
	}
}

fn hw_to_fourcc(hw_format u32) u32 {
	return match hw_format {
		gen9.surface_format_bgra8 { drm_fourcc_argb8888 }
		gen9.surface_format_r8 { drm_fourcc_r8 }
		else { drm_fourcc_abgr8888 }
	}
}

fn valid_egl_image(img voidptr) ?&EglImage {
	if img == unsafe { nil } {
		return none
	}
	e := unsafe { &EglImage(img) }
	if e.magic != egl_image_magic {
		return none
	}
	return e
}

fn create_egl_image_common(dpy voidptr, ctx voidptr, target u32, buffer voidptr, attrs []i64) voidptr {
	if !display_ready(dpy) {
		return unsafe { nil }
	}
	if target == egl_native_pixmap_khr {
		if buffer == unsafe { nil } || !native_ptr_readable(buffer) {
			set_egl_error(egl_bad_parameter)
			return unsafe { nil }
		}
		gbo := unsafe { &GbmBoMirror(buffer) }
		if gbo.magic != gbm_bo_magic || gbo.device == unsafe { nil } || gbo.width == 0 || gbo.height == 0 {
			set_egl_error(egl_bad_parameter)
			return unsafe { nil }
		}
		gdev := unsafe { &GbmDeviceMirror(gbo.device) }
		if gdev.magic != gbm_device_magic {
			set_egl_error(egl_bad_parameter)
			return unsafe { nil }
		}
		bpp, hw_fmt, hw_scs, is_bgra := fourcc_to_hw(gbo.format) or {
			set_egl_error(egl_bad_match)
			return unsafe { nil }
		}
		mut prime := CPrimeHandleToFdGl{
			handle: gbo.handle
			flags:  drm_cloexec_flag
			fd:     -1
		}
		if C.drmIoctl(gdev.fd, drm_ioctl_prime_handle_to_fd, &prime) != 0 || prime.fd < 0 {
			set_egl_error(egl_bad_alloc)
			return unsafe { nil }
		}
		defer {
			C.close(prime.fd)
		}
		bo := g_display.mgr.import_prime_fd(int(prime.fd), gbo.size) or {
			set_egl_error(egl_bad_alloc)
			return unsafe { nil }
		}
		img := &EglImage{
			magic:     egl_image_magic
			display:   g_display
			width:     int(gbo.width)
			height:    int(gbo.height)
			pitch:     gbo.stride
			bpp:       bpp
			fourcc:    gbo.format
			hw_format: hw_fmt
			hw_scs:    hw_scs
			is_bgra:   is_bgra
			bo:        bo
		}
		g_egl_images << img
		return voidptr(img)
	}
	if target == egl_gl_texture_2d_khr {
		if ctx == unsafe { nil } {
			set_egl_error(egl_bad_context)
			return unsafe { nil }
		}
		c := unsafe { &Context(ctx) }
		tex_id := u32(usize(buffer))
		t := c.textures[tex_id] or {
			set_egl_error(egl_bad_parameter)
			return unsafe { nil }
		}
		if !t.has_bo {
			set_egl_error(egl_bad_parameter)
			return unsafe { nil }
		}
		t.bo.ref()
		img := &EglImage{
			magic:     egl_image_magic
			display:   g_display
			width:     t.width
			height:    t.height
			pitch:     t.pitch
			bpp:       t.bpp
			fourcc:    hw_to_fourcc(t.hw_format)
			hw_format: t.hw_format
			hw_scs:    t.hw_scs
			is_bgra:   t.hw_format == gen9.surface_format_bgra8
			bo:        t.bo
		}
		g_egl_images << img
		return voidptr(img)
	}
	if target == egl_linux_dma_buf_ext {
		mut width := i32(0)
		mut height := i32(0)
		mut fourcc := u32(0)
		mut fd := i32(-1)
		mut offset := i32(0)
		mut pitch := i32(0)
		mut mod_lo := u32(0)
		mut mod_hi := u32(0)
		mut has_mod := false
		mut i := 0
		for i + 1 < attrs.len {
			k := i32(attrs[i])
			if k == egl_none {
				break
			}
			v := attrs[i + 1]
			match k {
				egl_width { width = i32(v) }
				egl_height { height = i32(v) }
				egl_linux_drm_fourcc_ext { fourcc = u32(v) }
				egl_dma_buf_plane0_fd_ext { fd = i32(v) }
				egl_dma_buf_plane0_offset_ext { offset = i32(v) }
				egl_dma_buf_plane0_pitch_ext { pitch = i32(v) }
				egl_dma_buf_plane0_modifier_lo_ext {
					mod_lo = u32(v)
					has_mod = true
				}
				egl_dma_buf_plane0_modifier_hi_ext {
					mod_hi = u32(v)
					has_mod = true
				}
				else {}
			}
			i += 2
		}
		if width <= 0 || height <= 0 || fd < 0 || pitch <= 0 || offset != 0 {
			set_egl_error(egl_bad_parameter)
			return unsafe { nil }
		}
		if has_mod {
			modifier := (u64(mod_hi) << 32) | u64(mod_lo)
			// Accept LINEAR (0) and INVALID (0x00ffffffffffffff) only.
			if modifier != 0 && modifier != u64(0x00ffffffffffffff) {
				set_egl_error(egl_bad_match)
				return unsafe { nil }
			}
		}
		bpp, hw_fmt, hw_scs, is_bgra := fourcc_to_hw(fourcc) or {
			set_egl_error(egl_bad_match)
			return unsafe { nil }
		}
		size := u64(pitch) * u64(height)
		bo := g_display.mgr.import_prime_fd(int(fd), size) or {
			set_egl_error(egl_bad_alloc)
			return unsafe { nil }
		}
		img := &EglImage{
			magic:     egl_image_magic
			display:   g_display
			width:     int(width)
			height:    int(height)
			pitch:     u32(pitch)
			bpp:       bpp
			fourcc:    fourcc
			hw_format: hw_fmt
			hw_scs:    hw_scs
			is_bgra:   is_bgra
			bo:        bo
		}
		g_egl_images << img
		return voidptr(img)
	}
	set_egl_error(egl_bad_parameter)
	return unsafe { nil }
}

@[export: 'eglCreateImageKHR']
pub fn mv_egl_create_image_khr(dpy voidptr, ctx voidptr, target u32, buffer voidptr, attrib_list &i32) voidptr {
	mut attrs := []i64{}
	if attrib_list != unsafe { nil } {
		mut i := 0
		for i < 128 {
			k := unsafe { attrib_list[i] }
			attrs << i64(k)
			if k == egl_none {
				break
			}
			attrs << i64(unsafe { attrib_list[i + 1] })
			i += 2
		}
	}
	return create_egl_image_common(dpy, ctx, target, buffer, attrs)
}

@[export: 'eglCreateImage']
pub fn mv_egl_create_image(dpy voidptr, ctx voidptr, target u32, buffer voidptr, attrib_list &i64) voidptr {
	mut attrs := []i64{}
	if attrib_list != unsafe { nil } {
		mut i := 0
		for i < 128 {
			k := unsafe { attrib_list[i] }
			attrs << k
			if i32(k) == egl_none {
				break
			}
			attrs << unsafe { attrib_list[i + 1] }
			i += 2
		}
	}
	return create_egl_image_common(dpy, ctx, target, buffer, attrs)
}

@[export: 'eglDestroyImageKHR']
pub fn mv_egl_destroy_image_khr(dpy voidptr, image voidptr) u32 {
	if !display_ready(dpy) {
		return egl_false
	}
	mut img := valid_egl_image(image) or {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	img.bo.unref()
	img.magic = 0
	g_egl_images = g_egl_images.filter(it != img)
	return egl_true
}

@[export: 'eglDestroyImage']
pub fn mv_egl_destroy_image(dpy voidptr, image voidptr) u32 {
	return mv_egl_destroy_image_khr(dpy, image)
}

// EGL_EXT_image_dma_buf_import_modifiers
@[export: 'eglQueryDmaBufFormatsEXT']
pub fn mv_egl_query_dma_buf_formats_ext(dpy voidptr, max_formats i32, formats &i32, num_formats &i32) u32 {
	if !display_ready(dpy) || num_formats == unsafe { nil } {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	if max_formats < 0 || (max_formats > 0 && formats == unsafe { nil }) {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	n := if max_formats < egl_dma_buf_formats.len { max_formats } else { egl_dma_buf_formats.len }
	for i in 0 .. n {
		unsafe { formats[i] = egl_dma_buf_formats[i] }
	}
	unsafe { *num_formats = i32(egl_dma_buf_formats.len) }
	return egl_true
}

// All supported formats are backed by plain, single-plane allocations, so the
// only modifiers are LINEAR and the driver-chosen IMPLICIT one. Both are
// renderable, so external_only stays false.
@[export: 'eglQueryDmaBufModifiersEXT']
pub fn mv_egl_query_dma_buf_modifiers_ext(dpy voidptr, format i32, max_modifiers i32, modifiers &u64, external_only &u32, num_modifiers &i32) u32 {
	if !display_ready(dpy) || num_modifiers == unsafe { nil } {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	no_modifiers := modifiers == unsafe { nil }
	no_external := external_only == unsafe { nil }
	if max_modifiers < 0 || (max_modifiers > 0 && (no_modifiers || no_external)) {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	if format !in egl_dma_buf_formats {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	all := [u64(0), u64(0x00ffffffffffffff)]
	n := if max_modifiers < all.len { max_modifiers } else { all.len }
	for i in 0 .. n {
		unsafe {
			modifiers[i] = all[i]
			external_only[i] = 0
		}
	}
	unsafe { *num_modifiers = i32(all.len) }
	return egl_true
}

// EGL_MESA_image_dma_buf_export
@[export: 'eglExportDMABUFImageQueryMESA']
pub fn mv_egl_export_dmabuf_image_query_mesa(dpy voidptr, image voidptr, fourcc &i32, num_planes &i32, modifiers &u64) u32 {
	if !display_ready(dpy) {
		return egl_false
	}
	img := valid_egl_image(image) or {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	if fourcc != unsafe { nil } {
		unsafe {
			*fourcc = i32(img.fourcc)
		}
	}
	if num_planes != unsafe { nil } {
		unsafe {
			*num_planes = 1
		}
	}
	if modifiers != unsafe { nil } {
		unsafe {
			*modifiers = 0 // DRM_FORMAT_MOD_LINEAR
		}
	}
	return egl_true
}

@[export: 'eglExportDMABUFImageMESA']
pub fn mv_egl_export_dmabuf_image_mesa(dpy voidptr, image voidptr, fds &i32, strides &i32, offsets &i32) u32 {
	if !display_ready(dpy) {
		return egl_false
	}
	img := valid_egl_image(image) or {
		set_egl_error(egl_bad_parameter)
		return egl_false
	}
	fd := img.bo.export_prime_fd() or {
		set_egl_error(egl_bad_alloc)
		return egl_false
	}
	if fds != unsafe { nil } {
		unsafe {
			*fds = i32(fd)
		}
	}
	if strides != unsafe { nil } {
		unsafe {
			*strides = i32(img.pitch)
		}
	}
	if offsets != unsafe { nil } {
		unsafe {
			*offsets = 0
		}
	}
	return egl_true
}

// GL_OES_EGL_image: bind an EGLImage's GEM BO directly to the currently bound
// GL_TEXTURE_2D object with zero copy.
// GL_OES_EGL_image: bind an EGLImage's GEM BO to the currently bound
// GL_RENDERBUFFER, so wlroots-style DMA-BUF renderbuffers render into it.
@[export: 'glEGLImageTargetRenderbufferStorageOES']
pub fn mv_gl_egl_image_target_renderbuffer_storage_oes(target u32, image voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != gl_renderbuffer {
		set_gl_error(gl_invalid_enum)
		return
	}
	if ctx.bound_rbo == 0 {
		set_gl_error(gl_invalid_operation)
		return
	}
	img := valid_egl_image(image) or {
		set_gl_error(gl_invalid_value)
		return
	}
	mut rbo := ctx.rbos[ctx.bound_rbo] or {
		set_gl_error(gl_invalid_operation)
		return
	}
	if rbo.has_bo {
		rbo.bo.wait(gl_wait_timeout_ns) or {}
		rbo.bo.unref()
	}
	img.bo.ref()
	rbo.width = img.width
	rbo.height = img.height
	rbo.pitch = img.pitch
	rbo.hw_format = img.hw_format
	rbo.hw_scs = img.hw_scs
	rbo.is_bgra = img.is_bgra
	rbo.bpp = img.bpp
	rbo.bo = img.bo
	rbo.has_bo = true
}

@[export: 'glEGLImageTargetTexture2DOES']
pub fn mv_gl_egl_image_target_texture_2d_oes(target u32, image voidptr) {
	mut ctx := current_gl_context()
	if ctx == unsafe { nil } {
		return
	}
	if target != gl_texture_2d {
		set_gl_error(gl_invalid_enum)
		return
	}
	if ctx.bound_texture_2d == 0 {
		set_gl_error(gl_invalid_operation)
		return
	}
	img := valid_egl_image(image) or {
		set_gl_error(gl_invalid_value)
		return
	}
	mut t := ensure_texture(mut ctx, ctx.bound_texture_2d)
	if t.has_bo {
		t.bo.wait(gl_wait_timeout_ns) or {}
		t.bo.unref()
		t.has_bo = false
	}
	img.bo.ref()
	t.width = img.width
	t.height = img.height
	t.pitch = img.pitch
	t.bpp = img.bpp
	t.hw_format = img.hw_format
	t.hw_scs = img.hw_scs
	t.bo = img.bo
	t.has_bo = true
}

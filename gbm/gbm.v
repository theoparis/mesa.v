// GBM (Generic Buffer Manager) for mesa-v.
//
// Implements the libgbm C ABI on top of i915 GEM buffers allocated through
// libdrm_intel (the same transport the rest of mesa-v uses), so it works on
// render nodes where DRM mode-setting ioctls (dumb buffers) are denied.
// Buffers are linear; explicit modifiers other than LINEAR/INVALID are
// rejected so callers fall back to plain gbm_bo_create.
module gbm

#flag -ldrm_intel
#flag -ldrm
#pkgconfig libdrm
#include <intel_bufmgr.h>
#include <xf86drm.h>
#include <drm.h>
#include <drm_mode.h>
#include <i915_drm.h>
#include <string.h>
#include <stdlib.h>
#include <sys/mman.h>

fn C.drmIoctl(fd int, request u64, arg voidptr) int
fn C.mmap(addr voidptr, length u64, prot int, flags int, fd int, offset i64) voidptr
fn C.munmap(addr voidptr, length u64) int
fn C.memcpy(dst voidptr, src voidptr, n u64) voidptr
fn C.free(ptr voidptr)
fn C.drmCloseBufferHandle(fd int, handle u32) int

fn C.drm_intel_bufmgr_gem_init(fd int, batch_size int) voidptr
fn C.drm_intel_bufmgr_gem_enable_reuse(bufmgr voidptr)
fn C.drm_intel_bufmgr_destroy(bufmgr voidptr)
fn C.drm_intel_bo_alloc(bufmgr voidptr, name &char, size u64, alignment u32) voidptr
fn C.drm_intel_bo_unreference(bo voidptr)
fn C.drm_intel_bo_map(bo voidptr, write_enable int) int
fn C.drm_intel_bo_unmap(bo voidptr) int

// drm_intel_bo layout prefix (see drm.v BoHeader).
struct IntelBoHeader {
	size     u64
	align_   u64
	offset_  u64
	virt     voidptr
	bufmgr   voidptr
	handle   int
	offset64 u64
}

// drm_prime_handle / drm_prime_fd ioctl structs.
// struct drm_prime_handle: { handle, flags, fd } (fd is the out param)
struct CPrimeHandleToFd {
	handle u32
	flags  u32
mut:
	fd i32
}

// drm_i915_gem_mmap ioctl struct.
struct CGemMmap {
	handle u32
	pad    u32
mut:
	offset u64
	size   u64
	flags  u64
}

// gbm_import_fd_data / gbm_import_fd_modifier_data layouts.
struct ImportFdData {
	fd     i32
	width  u32
	height u32
	stride u32
	format u32
}

struct ImportFdModifierData {
	width    u32
	height   u32
	format   u32
	num_fds  u32
	fds      [4]i32
	strides  [4]i32
	offsets  [4]i32
	modifier u64
}

const device_magic = u64(0x6d65736176303031) // 'mesav001'
const bo_magic = u64(0x6d65736176303032) // 'mesav002'

const o_cloexec = u32(0x80000) // DRM_CLOEXEC
const mmap_prot_rw = 3 // PROT_READ|PROT_WRITE
const mmap_shared = 1 // MAP_SHARED

pub const mod_linear = u64(0) // DRM_FORMAT_MOD_LINEAR
pub const mod_invalid = u64(0x00ffffffffffffff) // DRM_FORMAT_MOD_INVALID

// GBM_BO_USE_*
pub const bo_use_scanout = u32(1 << 0)
pub const bo_use_cursor = u32(1 << 1)
pub const bo_use_rendering = u32(1 << 2)
pub const bo_use_write = u32(1 << 3)
pub const bo_use_linear = u32(1 << 4)
pub const bo_use_protected = u32(1 << 5)
pub const bo_use_front_rendering = u32(1 << 6)

// GBM_BO_TRANSFER_*
const transfer_read = u32(1 << 0)
const transfer_write = u32(1 << 1)

// GBM_BO_IMPORT_*
pub const import_wl_buffer = u32(0x5501)
pub const import_egl_image = u32(0x5502)
pub const import_fd = u32(0x5503)
pub const import_fd_modifier = u32(0x5504)

// DRM fourcc formats (GBM_FORMAT_* share these values).
const format_xrgb8888 = u32(0x34325258) // 'XR24'
const format_argb8888 = u32(0x34325241) // 'AR24'
const format_xbgr8888 = u32(0x34324258) // 'XB24'
const format_abgr8888 = u32(0x34324241) // 'AB24'
const format_rgbx8888 = u32(0x34325852) // 'RX24'
const format_bgrx8888 = u32(0x34325842) // 'BX24'
const format_rgba8888 = u32(0x34324152) // 'RA24'
const format_bgra8888 = u32(0x34324142) // 'BA24'
const format_rgb565 = u32(0x36314752) // 'RG16'
const format_bgr565 = u32(0x36314742) // 'BG16'
const format_r8 = u32(0x20203852) // 'R8  '
const format_xrgb2101010 = u32(0x30335258) // 'XR30'
const format_argb2101010 = u32(0x30335241) // 'AR30'
const format_xbgr2101010 = u32(0x30334258) // 'XB30'
const format_abgr2101010 = u32(0x30334241) // 'AB30'

@[heap]
struct Device {
mut:
	fd     int
	magic  u64
	bufmgr voidptr
}

@[heap]
struct Bo {
	// fully malloc-managed (C-facing lifetime); every field mutable
mut:
	device   &Device
	surface  voidptr // owning gbm_surface (V heap, GC-rooted), nil if none
	handle   u32
	width    u32
	height   u32
	stride   u32
	format   u32
	size     u64
	ibbo     voidptr // drm_intel_bo for created buffers, nil for imported
	imported bool
	magic    u64
	// one "anonymous" CPU map (map_data == NULL), as in Mesa
	map_ptr         voidptr
	map_size        u64
	user_data       voidptr
	user_destroy_fn voidptr
}

// Returned by value; layout is the 8-byte gbm_bo_handle union.
pub struct GbmBoHandle {
	ptr voidptr
}

struct MapInfo {
mut:
	ptr  voidptr
	size u64
}

fn new_device() &Device {
	mut d := unsafe { &Device(C.malloc(int(sizeof(Device)))) }
	d.fd = 0
	d.magic = 0
	d.bufmgr = unsafe { nil }
	return d
}

fn new_bo() &Bo {
	mut bo := unsafe { &Bo(C.malloc(int(sizeof(Bo)))) }
	bo.magic = 0
	bo.device = unsafe { nil }
	bo.handle = 0
	bo.width = 0
	bo.height = 0
	bo.stride = 0
	bo.format = 0
	bo.size = 0
	bo.ibbo = unsafe { nil }
	bo.imported = false
	bo.surface = unsafe { nil }
	bo.map_ptr = unsafe { nil }
	bo.map_size = 0
	bo.user_data = unsafe { nil }
	bo.user_destroy_fn = unsafe { nil }
	return bo
}

fn new_map_info() &MapInfo {
	mut info := unsafe { &MapInfo(C.malloc(int(sizeof(MapInfo)))) }
	info.ptr = unsafe { nil }
	info.size = 0
	return info
}

// gbm_surface state. V-heap allocated and kept alive through the registry
// below, because C callers hold only an opaque pointer.
const surface_magic = u64(0x6d65736176303033) // 'mesav003'

// Maximum number of simultaneously handed-out buffers per surface (matches
// Mesa's four-buffer swapchain budget).
const surface_max_buffers = 4

@[heap]
struct GbmSurface {
mut:
	magic    u64
	device   &Device
	width    u32
	height   u32
	format   u32
	flags    u32
	free_bos []&Bo
	locked   []&Bo
}

// Keeps every live surface reachable from GC roots; entries are removed in
// gbm_surface_destroy.
__global g_surfaces = []&GbmSurface{}

fn valid_surface(surf voidptr) ?&GbmSurface {
	if surf == unsafe { nil } {
		return none
	}
	s := unsafe { &GbmSurface(surf) }
	if s.magic != surface_magic {
		return none
	}
	return s
}

// Detach a bo from its surface queue (called from gbm_bo_destroy).
fn detach_from_surface(b voidptr) {
	mut bo := valid_bo(b) or { return }
	mut s := valid_surface(bo.surface) or {
		bo.surface = unsafe { nil }
		return
	}
	s.free_bos = s.free_bos.filter(it != bo)
	s.locked = s.locked.filter(it != bo)
	bo.surface = unsafe { nil }
}

fn valid_device(dev voidptr) ?&Device {
	if dev == unsafe { nil } {
		return none
	}
	d := unsafe { &Device(dev) }
	if d.magic != device_magic {
		return none
	}
	return d
}

fn valid_bo(bo voidptr) ?&Bo {
	if bo == unsafe { nil } {
		return none
	}
	b := unsafe { &Bo(bo) }
	if b.magic != bo_magic {
		return none
	}
	return b
}

// Bits per pixel (gbm_bo_get_bpp returns BITS per Mesa/libgbm semantics).
fn format_bpp(format u32) u32 {
	return match format {
		format_rgb565, format_bgr565 { u32(16) }
		format_r8 { u32(8) }
		else { u32(32) }
	}
}

// Bytes per pixel used for stride/size math.
fn format_cpp(format u32) u32 {
	return match format {
		format_rgb565, format_bgr565 { u32(2) }
		format_r8 { u32(1) }
		else { u32(4) }
	}
}

fn format_supported(format u32) bool {
	return match format {
		format_xrgb8888, format_argb8888, format_xbgr8888, format_abgr8888,
		format_rgbx8888, format_bgrx8888, format_rgba8888, format_bgra8888,
		format_rgb565, format_bgr565, format_r8, format_xrgb2101010,
		format_argb2101010, format_xbgr2101010, format_abgr2101010 {
			true
		}
		else { false }
	}
}

fn ioctl(fd int, request u64, arg voidptr) bool {
	return C.drmIoctl(fd, request, arg) == 0
}

@[unsafe]
fn alloc_gem(dev &Device, width u32, height u32, format u32) &Bo {
	bpp := format_cpp(format)
	stride := ((width * bpp + 63) / 64) * 64
	size := (u64(stride) * u64(height) + 4095) / 4096 * 4096
	ptr := C.drm_intel_bo_alloc(dev.bufmgr, c'mesa-v-gbm', size, 4096)
	if ptr == unsafe { nil } {
		return unsafe { nil }
	}
	handle := unsafe { (&IntelBoHeader(ptr)).handle }
	if handle <= 0 {
		C.drm_intel_bo_unreference(ptr)
		return unsafe { nil }
	}
	mut bo := new_bo()
	bo.magic = bo_magic
	bo.device = dev
	bo.handle = u32(handle)
	bo.width = width
	bo.height = height
	bo.stride = stride
	bo.format = format
	bo.size = size
	bo.ibbo = ptr
	bo.imported = false
	return bo
}

@[unsafe]
fn import_prime(dev &Device, fd int, width u32, height u32, stride u32, format u32) &Bo {
	// same uapi struct: fd is the input dma-buf fd, overwritten with the GEM handle
	mut arg := CPrimeHandleToFd{
		fd:    fd
		flags: o_cloexec
	}
	if !ioctl(dev.fd, u64(C.DRM_IOCTL_PRIME_FD_TO_HANDLE), voidptr(&arg)) {
		return unsafe { nil }
	}
	mut bo := new_bo()
	bo.magic = bo_magic
	bo.device = dev
	bo.handle = u32(arg.fd) // GEM handle returned in place of the input fd
	bo.width = width
	bo.height = height
	bo.stride = stride
	bo.format = format
	bo.size = (u64(stride) * u64(height) + 4095) / 4096 * 4096
	bo.imported = true
	return bo
}

// CPU map for buffers without a drm_intel_bo wrapper (prime imports).
fn gem_mmap(dev &Device, handle u32, size u64) voidptr {
	arg := CGemMmap{
		handle: handle
		size:   size
	}
	if !ioctl(dev.fd, u64(C.DRM_IOCTL_I915_GEM_MMAP), voidptr(&arg)) {
		return unsafe { nil }
	}
	ptr := C.mmap(unsafe { nil }, size, mmap_prot_rw, mmap_shared, dev.fd, i64(arg.offset))
	if ptr == voidptr(-1) {
		return unsafe { nil }
	}
	return ptr
}

fn close_handle(bo &Bo) {
	if bo.imported {
		C.drmCloseBufferHandle(bo.device.fd, bo.handle)
		return
	}
	C.drm_intel_bo_unreference(bo.ibbo)
}

fn export_fd(dev &Device, handle u32, plane u32) int {
	if plane != 0 {
		return -1
	}
	arg := CPrimeHandleToFd{
		handle: handle
		flags:  o_cloexec
	}
	if !ioctl(dev.fd, u64(C.DRM_IOCTL_PRIME_HANDLE_TO_FD), voidptr(&arg)) {
		return -1
	}
	return arg.fd
}

fn modifiers_ok(modifiers voidptr, count u32) bool {
	if count == 0 {
		return true
	}
	mods := unsafe { &u64(modifiers) }
	for i in 0 .. int(count) {
		m := unsafe { mods[i] }
		if m != mod_invalid && m != mod_linear {
			return false
		}
	}
	return true
}

@[export: 'gbm_create_device']
pub fn gbm_create_device(fd int) voidptr {
	if fd < 0 {
		return unsafe { nil }
	}
	bufmgr := C.drm_intel_bufmgr_gem_init(fd, 4096)
	if bufmgr == unsafe { nil } {
		return unsafe { nil }
	}
	C.drm_intel_bufmgr_gem_enable_reuse(bufmgr)
	mut d := new_device()
	d.magic = device_magic
	d.fd = fd
	d.bufmgr = bufmgr
	return voidptr(d)
}

@[export: 'gbm_device_destroy']
pub fn gbm_device_destroy(gbm_device voidptr) {
	mut d := valid_device(gbm_device) or { return }
	if d.bufmgr != unsafe { nil } {
		C.drm_intel_bufmgr_destroy(d.bufmgr)
		d.bufmgr = unsafe { nil }
	}
	d.magic = 0
	unsafe { C.free(voidptr(d)) }
}

@[export: 'gbm_device_get_fd']
pub fn gbm_device_get_fd(gbm_device voidptr) int {
	d := valid_device(gbm_device) or { return -1 }
	return d.fd
}

@[export: 'gbm_device_get_backend_name']
pub fn gbm_device_get_backend_name(gbm_device voidptr) &char {
	valid_device(gbm_device) or { return unsafe { &char(nil) } }
	return c'mesa.v'
}

@[export: 'gbm_device_is_format_supported']
pub fn gbm_device_is_format_supported(gbm_device voidptr, format u32, flags u32) int {
	valid_device(gbm_device) or { return 0 }
	if (flags & bo_use_protected) != 0 {
		return 0
	}
	return if format_supported(format) { 1 } else { 0 }
}

@[export: 'gbm_device_get_format_modifier_plane_count']
pub fn gbm_device_get_format_modifier_plane_count(gbm_device voidptr, format u32, modifier u64) int {
	valid_device(gbm_device) or { return -1 }
	if !format_supported(format) {
		return -1
	}
	return if modifier == mod_invalid || modifier == mod_linear { 1 } else { 0 }
}

@[export: 'gbm_bo_create']
pub fn gbm_bo_create(gbm_device voidptr, width u32, height u32, format u32, flags u32) voidptr {
	d := valid_device(gbm_device) or { return unsafe { nil } }
	if !format_supported(format) || width == 0 || height == 0 {
		return unsafe { nil }
	}
	bo := unsafe { alloc_gem(d, width, height, format) }
	if bo == unsafe { nil } {
		return unsafe { nil }
	}
	return voidptr(bo)
}

@[export: 'gbm_bo_create_with_modifiers']
pub fn gbm_bo_create_with_modifiers(gbm_device voidptr, width u32, height u32, format u32, modifiers voidptr, count u32) voidptr {
	return gbm_bo_create_with_modifiers2(gbm_device, width, height, format, modifiers, count, 0)
}

@[export: 'gbm_bo_create_with_modifiers2']
pub fn gbm_bo_create_with_modifiers2(gbm_device voidptr, width u32, height u32, format u32, modifiers voidptr, count u32, flags u32) voidptr {
	d := valid_device(gbm_device) or { return unsafe { nil } }
	if !modifiers_ok(modifiers, count) {
		// only LINEAR / INVALID are representable with linear GEM buffers
		return unsafe { nil }
	}
	return gbm_bo_create(d, width, height, format, flags)
}

@[export: 'gbm_bo_import']
pub fn gbm_bo_import(gbm_device voidptr, bo_type u32, buffer voidptr, flags u32) voidptr {
	d := valid_device(gbm_device) or { return unsafe { nil } }
	if buffer == unsafe { nil } {
		return unsafe { nil }
	}
	if bo_type == import_fd {
		data := unsafe { &ImportFdData(buffer) }
		return unsafe { voidptr(import_prime(d, data.fd, data.width, data.height, data.stride, data.format)) }
	}
	if bo_type == import_fd_modifier {
		data := unsafe { &ImportFdModifierData(buffer) }
		if data.num_fds == 0 || data.num_fds > 4 {
			return unsafe { nil }
		}
		return unsafe { voidptr(import_prime(d, data.fds[0], data.width, data.height, u32(data.strides[0]), data.format)) }
	}
	return unsafe { nil }
}

@[export: 'gbm_bo_destroy']
pub fn gbm_bo_destroy(gbm_bo voidptr) {
	mut bo := valid_bo(gbm_bo) or { return }
	if bo.surface != unsafe { nil } {
		detach_from_surface(gbm_bo)
	}
	if bo.map_ptr != unsafe { nil } {
		C.munmap(bo.map_ptr, bo.map_size)
		bo.map_ptr = unsafe { nil }
	}
	if bo.user_destroy_fn != unsafe { nil } {
		destroy_fn := unsafe { FnDestroyCB(bo.user_destroy_fn) }
		destroy_fn(gbm_bo, bo.user_data)
	}
	close_handle(bo)
	bo.magic = 0
	unsafe { C.free(voidptr(bo)) }
}

type FnDestroyCB = fn (voidptr, voidptr)

@[export: 'gbm_bo_set_user_data']
pub fn gbm_bo_set_user_data(gbm_bo voidptr, data voidptr, destroy_user_data voidptr) {
	mut bo := valid_bo(gbm_bo) or { return }
	bo.user_data = data
	bo.user_destroy_fn = destroy_user_data
}

@[export: 'gbm_bo_get_user_data']
pub fn gbm_bo_get_user_data(gbm_bo voidptr) voidptr {
	bo := valid_bo(gbm_bo) or { return unsafe { nil } }
	return bo.user_data
}

@[export: 'gbm_bo_get_device']
pub fn gbm_bo_get_device(gbm_bo voidptr) voidptr {
	bo := valid_bo(gbm_bo) or { return unsafe { nil } }
	return voidptr(bo.device)
}

@[export: 'gbm_bo_get_width']
pub fn gbm_bo_get_width(gbm_bo voidptr) u32 {
	bo := valid_bo(gbm_bo) or { return 0 }
	return bo.width
}

@[export: 'gbm_bo_get_height']
pub fn gbm_bo_get_height(gbm_bo voidptr) u32 {
	bo := valid_bo(gbm_bo) or { return 0 }
	return bo.height
}

@[export: 'gbm_bo_get_stride']
pub fn gbm_bo_get_stride(gbm_bo voidptr) u32 {
	bo := valid_bo(gbm_bo) or { return 0 }
	return bo.stride
}

@[export: 'gbm_bo_get_stride_for_plane']
pub fn gbm_bo_get_stride_for_plane(gbm_bo voidptr, plane int) u32 {
	bo := valid_bo(gbm_bo) or { return 0 }
	return if plane == 0 { bo.stride } else { 0 }
}

@[export: 'gbm_bo_get_format']
pub fn gbm_bo_get_format(gbm_bo voidptr) u32 {
	bo := valid_bo(gbm_bo) or { return 0 }
	return bo.format
}

@[export: 'gbm_bo_get_bpp']
pub fn gbm_bo_get_bpp(gbm_bo voidptr) u32 {
	bo := valid_bo(gbm_bo) or { return 0 }
	return format_bpp(bo.format)
}

@[export: 'gbm_bo_get_offset']
pub fn gbm_bo_get_offset(gbm_bo voidptr, plane int) u32 {
	valid_bo(gbm_bo) or { return 0 }
	return 0
}

@[export: 'gbm_bo_get_plane_count']
pub fn gbm_bo_get_plane_count(gbm_bo voidptr) int {
	valid_bo(gbm_bo) or { return 0 }
	return 1
}

@[export: 'gbm_bo_get_modifier']
pub fn gbm_bo_get_modifier(gbm_bo voidptr) u64 {
	valid_bo(gbm_bo) or { return mod_invalid }
	return mod_invalid
}

@[export: 'gbm_bo_get_handle']
pub fn gbm_bo_get_handle(gbm_bo voidptr) GbmBoHandle {
	bo := valid_bo(gbm_bo) or { return GbmBoHandle{ ptr: unsafe { nil } } }
	return GbmBoHandle{ ptr: voidptr(uint(bo.handle)) }
}

@[export: 'gbm_bo_get_handle_for_plane']
pub fn gbm_bo_get_handle_for_plane(gbm_bo voidptr, plane int) GbmBoHandle {
	bo := valid_bo(gbm_bo) or { return GbmBoHandle{ ptr: unsafe { nil } } }
	if plane != 0 {
		return GbmBoHandle{ ptr: unsafe { nil } }
	}
	return gbm_bo_get_handle(bo)
}

@[export: 'gbm_bo_get_fd']
pub fn gbm_bo_get_fd(gbm_bo voidptr) int {
	bo := valid_bo(gbm_bo) or { return -1 }
	return export_fd(bo.device, bo.handle, 0)
}

@[export: 'gbm_bo_get_fd_for_plane']
pub fn gbm_bo_get_fd_for_plane(gbm_bo voidptr, plane int) int {
	bo := valid_bo(gbm_bo) or { return -1 }
	return export_fd(bo.device, bo.handle, u32(plane))
}

@[export: 'gbm_bo_write']
pub fn gbm_bo_write(gbm_bo voidptr, buf voidptr, count u64) int {
	bo := valid_bo(gbm_bo) or { return -1 }
	if count > bo.size {
		return -1
	}
	if bo.ibbo != unsafe { nil } {
		if C.drm_intel_bo_map(bo.ibbo, 1) != 0 {
			return -1
		}
		virt := unsafe { (&IntelBoHeader(bo.ibbo)).virt }
		if virt == unsafe { nil } {
			return -1
		}
		C.memcpy(virt, buf, count)
		C.drm_intel_bo_unmap(bo.ibbo)
		return 0
	}
	ptr := gem_mmap(bo.device, bo.handle, count)
	if ptr == unsafe { nil } {
		return -1
	}
	C.memcpy(ptr, buf, count)
	C.munmap(ptr, count)
	return 0
}

fn map_ibbo(bo &Bo) voidptr {
	if C.drm_intel_bo_map(bo.ibbo, 1) != 0 {
		return unsafe { nil }
	}
	virt := unsafe { (&IntelBoHeader(bo.ibbo)).virt }
	if virt == unsafe { nil } {
		return unsafe { nil }
	}
	return virt
}

@[export: 'gbm_bo_map']
pub fn gbm_bo_map(gbm_bo voidptr, x u32, y u32, width u32, height u32, flags u32, stride &u32, map_data &voidptr) voidptr {
	mut bo := valid_bo(gbm_bo) or { return unsafe { nil } }
	// linear buffers: only a full-buffer CPU map is supported
	if x != 0 || y != 0 || width != bo.width || height != bo.height {
		return unsafe { nil }
	}
	// a NULL map_data means the caller wants the one anonymous map
	if unsafe { map_data == nil } || unsafe { *map_data == nil } {
		if bo.map_ptr != unsafe { nil } {
			return unsafe { nil }
		}
		if bo.ibbo != unsafe { nil } {
			bo.map_ptr = map_ibbo(bo)
			bo.map_size = 0 // GTT mapping: owned by libdrm_intel
		} else {
			bo.map_ptr = gem_mmap(bo.device, bo.handle, bo.size)
			bo.map_size = bo.size
		}
		if bo.map_ptr == unsafe { nil } {
			return unsafe { nil }
		}
		if voidptr(stride) != unsafe { nil } {
			C.memcpy(voidptr(stride), voidptr(&bo.stride), 4)
		}
		return bo.map_ptr
	}
	mut ptr := unsafe { nil }
	mut msize := u64(0)
	if bo.ibbo != unsafe { nil } {
		ptr = map_ibbo(bo)
		msize = 0
	} else {
		ptr = gem_mmap(bo.device, bo.handle, bo.size)
		msize = bo.size
	}
	if ptr == unsafe { nil } {
		return unsafe { nil }
	}
	mut info := new_map_info()
	info.ptr = ptr
	info.size = msize
	unsafe { *map_data = voidptr(info) }
	if voidptr(stride) != unsafe { nil } {
		C.memcpy(voidptr(stride), voidptr(&bo.stride), 4)
	}
	return ptr
}

@[export: 'gbm_surface_create']
pub fn gbm_surface_create(gbm_device voidptr, width u32, height u32, format u32, flags u32) voidptr {
	return gbm_surface_create_with_modifiers2(gbm_device, width, height, format, unsafe { nil }, 0, flags)
}

@[export: 'gbm_surface_create_with_modifiers']
pub fn gbm_surface_create_with_modifiers(gbm_device voidptr, width u32, height u32, format u32, modifiers voidptr, count u32) voidptr {
	return gbm_surface_create_with_modifiers2(gbm_device, width, height, format, modifiers, count, 0)
}

@[export: 'gbm_surface_create_with_modifiers2']
pub fn gbm_surface_create_with_modifiers2(gbm_device voidptr, width u32, height u32, format u32, modifiers voidptr, count u32, flags u32) voidptr {
	d := valid_device(gbm_device) or { return unsafe { nil } }
	if !format_supported(format) || width == 0 || height == 0 {
		return unsafe { nil }
	}
	if !modifiers_ok(modifiers, count) {
		return unsafe { nil }
	}
	mut s := &GbmSurface{
		magic:  surface_magic
		device: d
		width:  width
		height: height
		format: format
		flags:  flags
	}
	g_surfaces << s
	return voidptr(s)
}

@[unsafe]
fn alloc_surface_bo(s &GbmSurface) &Bo {
	mut bo := alloc_gem(s.device, s.width, s.height, s.format)
	if bo == unsafe { nil } {
		return unsafe { nil }
	}
	bo.surface = voidptr(s)
	return bo
}

@[export: 'gbm_surface_lock_front_buffer']
pub fn gbm_surface_lock_front_buffer(surface voidptr) voidptr {
	mut s := valid_surface(surface) or { return unsafe { nil } }
	// reuse a free buffer when available
	if s.free_bos.len > 0 {
		bo := s.free_bos[s.free_bos.len - 1]
		s.free_bos.delete(s.free_bos.len - 1)
		s.locked << bo
		return voidptr(bo)
	}
	// lazily grow the swapchain up to the buffer budget
	if s.free_bos.len + s.locked.len >= surface_max_buffers {
		return unsafe { nil }
	}
	bo := unsafe { alloc_surface_bo(s) }
	if bo == unsafe { nil } {
		return unsafe { nil }
	}
	s.locked << bo
	return voidptr(bo)
}

@[export: 'gbm_surface_release_buffer']
pub fn gbm_surface_release_buffer(surface voidptr, gbm_bo voidptr) {
	mut s := valid_surface(surface) or { return }
	bo := valid_bo(gbm_bo) or { return }
	if voidptr(bo.surface) != voidptr(s) {
		return
	}
	idx := s.locked.index(bo)
	if idx < 0 {
		return
	}
	s.locked.delete(idx)
	s.free_bos << bo
}

@[export: 'gbm_surface_has_free_buffers']
pub fn gbm_surface_has_free_buffers(surface voidptr) int {
	mut s := valid_surface(surface) or { return 0 }
	if s.free_bos.len > 0 {
		return 1
	}
	return if s.free_bos.len + s.locked.len < surface_max_buffers { 1 } else { 0 }
}

@[export: 'gbm_surface_destroy']
pub fn gbm_surface_destroy(surface voidptr) {
	mut s := valid_surface(surface) or { return }
	s.magic = 0
	for bo in s.free_bos {
		detach_from_surface(voidptr(bo))
		gbm_bo_destroy(voidptr(bo))
	}
	for bo in s.locked {
		detach_from_surface(voidptr(bo))
		gbm_bo_destroy(voidptr(bo))
	}
	s.free_bos = []
	s.locked = []
	idx := g_surfaces.index(s)
	if idx >= 0 {
		g_surfaces.delete(idx)
	}
}

@[export: 'gbm_bo_unmap']
pub fn gbm_bo_unmap(gbm_bo voidptr, map_data voidptr) {
	mut bo := valid_bo(gbm_bo) or { return }
	if map_data == unsafe { nil } {
		if bo.map_ptr != unsafe { nil } {
			if bo.ibbo != unsafe { nil } {
				C.drm_intel_bo_unmap(bo.ibbo)
			} else {
				C.munmap(bo.map_ptr, bo.map_size)
			}
			bo.map_ptr = unsafe { nil }
			bo.map_size = 0
		}
		return
	}
	info := unsafe { &MapInfo(map_data) }
	if info.size > 0 {
		C.munmap(info.ptr, info.size)
	} else {
		C.drm_intel_bo_unmap(bo.ibbo)
	}
	unsafe { C.free(voidptr(info)) }
}

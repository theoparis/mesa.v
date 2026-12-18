module drm

import os

#flag -ldrm_intel
#flag -ldrm
#pkgconfig libdrm
#include <intel_bufmgr.h>

// Until the raw i915 ABI is implemented in V, libdrm provides the GEM
// allocation and execbuffer transport. All command encoding and device logic
// lives in V.
fn C.open(path &char, flags int) int

// Mirrors drmVBlank in xf86drm.h (LP64: enum is int, long is i64).
struct CDrmWaitVblankRequest {
	typ      int
	sequence u32
	signal   u64
}

struct CDrmWaitVblankReply {
	typ       int
	sequence  u32
	tval_sec  i64
	tval_usec i64
}

union CDrmWaitVblankUnion {
	req CDrmWaitVblankRequest
	rep CDrmWaitVblankReply
}

struct CDrmWaitVblank {
	req CDrmWaitVblankUnion
}

fn C.drmWaitVBlank(fd int, vbl voidptr) int

pub const drm_vblank_seq = u32(1)

// wait_vblank blocks until the next vertical blank on the given DRM fd.
pub fn wait_vblank(fd int) int {
	mut vbl := CDrmWaitVblank{
		req: CDrmWaitVblankUnion{
			req: CDrmWaitVblankRequest{
				typ:      int(drm_vblank_seq)
				sequence: 1
			}
		}
	}
	return C.drmWaitVBlank(fd, voidptr(&vbl))
}

fn C.close(fd int) int
fn C.memcpy(dst voidptr, src voidptr, n u64) voidptr

struct BoHeader {
	size     u64
	align_   u64
	offset_  u64
	virt     voidptr
	bufmgr   voidptr
	handle   int
	offset64 u64
}

fn C.drm_intel_bufmgr_gem_init(fd int, batch_size int) voidptr
fn C.drm_intel_bufmgr_gem_enable_reuse(bufmgr voidptr)
fn C.drm_intel_bufmgr_destroy(bufmgr voidptr)
fn C.drm_intel_bo_alloc(bufmgr voidptr, name &char, size u64, alignment u32) voidptr
fn C.drm_intel_bo_alloc_tiled(bufmgr voidptr, name &char, x int, y int, cpp int, tiling_mode &u32, pitch &u64, flags u64) voidptr
fn C.drm_intel_bo_get_tiling(bo voidptr, tiling_mode &u32, swizzle_mode &u32) int
fn C.drm_intel_bo_gem_create_from_prime(bufmgr voidptr, prime_fd int, size int) voidptr
fn C.drm_intel_bo_gem_export_to_prime(bo voidptr, prime_fd &int) int
fn C.drm_intel_bo_reference(bo voidptr)
fn C.drm_intel_bo_unreference(bo voidptr)
fn C.drm_intel_bo_map(bo voidptr, write_enable int) int
fn C.drm_intel_bo_unmap(bo voidptr) int
fn C.drm_intel_bo_subdata(bo voidptr, offset u64, size u64, data voidptr) int
fn C.drm_intel_bo_emit_reloc(bo voidptr, offset u32, target_bo voidptr, target_offset u32, read_domains u32, write_domain u32) int
fn C.drm_intel_bo_mrb_exec(bo voidptr, used int, cliprects voidptr, num_cliprects int, dr4 int, flags u32) int
fn C.drm_intel_gem_bo_wait(bo voidptr, timeout_ns i64) int
fn C.drm_intel_bufmgr_gem_get_devid(bufmgr voidptr) int

const o_rdwr = 2
const o_cloexec = 0x80000

// GEM domains used in relocation entries.
pub const domain_cpu = u32(0x1)
pub const domain_render = u32(0x2)
pub const domain_sampler = u32(0x4)
pub const domain_command = u32(0x8)
pub const domain_instruction = u32(0x10)
pub const domain_vertex = u32(0x20)
pub const domain_gtt = u32(0x40)

// I915_EXEC_* ring selectors for execbuffer.
pub const exec_render = u32(1)
pub const exec_blt = u32(3)

pub fn open_render_node(path string) !int {
	fd := C.open(&char(path.str), o_rdwr | o_cloexec)
	if fd < 0 {
		return error('drm: cannot open `${path}` (errno ${int(C.errno)})')
	}
	return fd
}

pub fn open_default_render_node() !int {
	path := os.getenv_opt('MESA_V_DRM_DEVICE') or { '/dev/dri/renderD128' }
	return open_render_node(path)
}

pub fn close_fd(fd int) {
	C.close(fd)
}

pub struct Bufmgr {
pub mut:
	ptr voidptr
}

pub fn new_bufmgr(fd int) !Bufmgr {
	ptr := C.drm_intel_bufmgr_gem_init(fd, 4096)
	if ptr == unsafe { nil } {
		return error('drm: drm_intel_bufmgr_gem_init failed')
	}
	C.drm_intel_bufmgr_gem_enable_reuse(ptr)
	return Bufmgr{ ptr: ptr }
}

pub fn (m &Bufmgr) destroy() {
	C.drm_intel_bufmgr_destroy(m.ptr)
}

pub fn (m &Bufmgr) device_id() int {
	return C.drm_intel_bufmgr_gem_get_devid(m.ptr)
}

@[heap]
pub struct Buffer {
pub mut:
	ptr  voidptr
	size u64
}

pub const tiling_none = u32(0)
pub const tiling_x = u32(1)
pub const tiling_y = u32(2)

pub fn (m &Bufmgr) alloc(name string, size u64, alignment u32) !Buffer {
	ptr := C.drm_intel_bo_alloc(m.ptr, &char(name.str), size, alignment)
	if ptr == unsafe { nil } {
		return error('drm: cannot allocate ${size} byte buffer `${name}`')
	}
	return Buffer{ ptr: ptr, size: size }
}

pub fn (m &Bufmgr) alloc_tiled(name string, width int, height int, cpp int, tiling u32) !(Buffer, u32) {
	mut mode := tiling
	mut pitch := u64(0)
	ptr := C.drm_intel_bo_alloc_tiled(m.ptr, &char(name.str), width, height, cpp, &mode, &pitch, 0)
	if ptr == unsafe { nil } {
		return error('drm: cannot allocate tiled ${width}x${height} buffer `${name}`')
	}
	real_size := unsafe { (&BoHeader(ptr)).size }
	return Buffer{
		ptr:  ptr
		size: if real_size > 0 { real_size } else { pitch * u64(height) }
	}, u32(pitch)
}

pub fn (b &Buffer) handle() int {
	return unsafe { (&BoHeader(b.ptr)).handle }
}

pub fn (b &Buffer) offset64() u64 {
	return unsafe { (&BoHeader(b.ptr)).offset64 }
}

pub fn (b &Buffer) write(data voidptr, size u64) ! {
	rc := C.drm_intel_bo_subdata(b.ptr, 0, size, data)
	if rc != 0 {
		return error('drm: bo write failed (${rc})')
	}
}

pub fn (b &Buffer) read(dst voidptr, size u64) ! {
	if size > b.size {
		return error('drm: bo read of ${size} exceeds buffer size ${b.size}')
	}
	ptr := b.map(false)!
	C.memcpy(dst, ptr, size)
	b.unmap()!
}

pub fn (b &Buffer) map(write_enable bool) !voidptr {
	rc := C.drm_intel_bo_map(b.ptr, if write_enable { 1 } else { 0 })
	if rc != 0 {
		return error('drm: bo map failed (${rc})')
	}
	virt := unsafe { (&BoHeader(b.ptr)).virt }
	if virt == unsafe { nil } {
		return error('drm: bo map returned a null pointer')
	}
	return virt
}

pub fn (b &Buffer) unmap() ! {
	rc := C.drm_intel_bo_unmap(b.ptr)
	if rc != 0 {
		return error('drm: bo unmap failed (${rc})')
	}
}

pub fn (b &Buffer) wait(timeout_ns i64) ! {
	rc := C.drm_intel_gem_bo_wait(b.ptr, timeout_ns)
	if rc != 0 {
		return error('drm: bo wait failed (${rc})')
	}
}

pub fn (b &Buffer) emit_reloc(offset u32, target &Buffer, target_offset u32, read_domains u32, write_domain u32) ! {
	rc := C.drm_intel_bo_emit_reloc(b.ptr, offset, target.ptr, target_offset, read_domains, write_domain)
	if rc != 0 {
		return error('drm: emit relocation failed (${rc})')
	}
}

pub fn (b &Buffer) exec(used int, ring u32) ! {
	rc := C.drm_intel_bo_mrb_exec(b.ptr, used, unsafe { nil }, 0, 0, ring)
	if rc != 0 {
		return error('drm: execbuffer on ring ${ring} failed (${rc})')
	}
}

pub fn (m &Bufmgr) import_prime_fd(prime_fd int, size u64) !Buffer {
	ptr := C.drm_intel_bo_gem_create_from_prime(m.ptr, prime_fd, int(size))
	if ptr == unsafe { nil } {
		return error('drm: prime fd import failed (fd=${prime_fd}, size=${size})')
	}
	real_size := unsafe { (&BoHeader(ptr)).size }
	return Buffer{
		ptr:  ptr
		size: if real_size > 0 { real_size } else { size }
	}
}

pub fn (b &Buffer) export_prime_fd() !int {
	mut fd := -1
	rc := C.drm_intel_bo_gem_export_to_prime(b.ptr, &fd)
	if rc != 0 || fd < 0 {
		return error('drm: prime fd export failed (${rc})')
	}
	return fd
}

pub fn (b &Buffer) ref() {
	C.drm_intel_bo_reference(b.ptr)
}

pub fn (b &Buffer) unref() {
	C.drm_intel_bo_unreference(b.ptr)
}

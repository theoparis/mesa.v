module drm

import os

#pkgconfig libdrm
#include <poll.h>
#include <xf86drm.h>
#include <xf86drmMode.h>
#include <drm_fourcc.h>

pub const kms_native_magic = u64(0x4d564b4d53445059)

const drm_mode_connected = 1
const drm_mode_connector_edp = u32(14)
const drm_format_xrgb8888 = u32(0x34325258)
const drm_mode_page_flip_event = u32(0x01)
const poll_in = i16(0x0001)

struct C.pollfd {
pub mut:
	fd      i32
	events  i16
	revents i16
}

@[typedef]
struct C.drmModeRes {
	count_fbs        i32
	fbs              &u32
	count_crtcs      i32
	crtcs            &u32
	count_connectors i32
	connectors       &u32
	count_encoders   i32
	encoders         &u32
	min_width        u32
	max_width        u32
	min_height       u32
	max_height       u32
}

@[typedef]
struct C.drmModeModeInfo {
	clock       u32
	hdisplay    u16
	hsync_start u16
	hsync_end   u16
	htotal      u16
	hskew       u16
	vdisplay    u16
	vsync_start u16
	vsync_end   u16
	vtotal      u16
	vscan       u16
	vrefresh    u32
	flags       u32
	typ         u32
	name        [32]u8
}

@[typedef]
struct C.drmModeCrtc {
	crtc_id    u32
	buffer_id  u32
	x          u32
	y          u32
	width      u32
	height     u32
	mode_valid i32
	mode       C.drmModeModeInfo
	gamma_size i32
}

@[typedef]
struct C.drmModeEncoder {
	encoder_id      u32
	encoder_type    u32
	crtc_id         u32
	possible_crtcs  u32
	possible_clones u32
}

@[typedef]
struct C.drmModeConnector {
	connector_id      u32
	encoder_id        u32
	connector_type    u32
	connector_type_id u32
	connection        i32
	mmWidth           u32
	mmHeight          u32
	subpixel          i32
	count_modes       i32
	modes             &C.drmModeModeInfo
	count_props       i32
	props             &u32
	prop_values       &u64
	count_encoders    i32
	encoders          &u32
}

@[typedef]
struct C.drmEventContext {
mut:
	version           i32
	page_flip_handler voidptr
}

fn C.poll(fds &C.pollfd, nfds u64, timeout i32) i32
fn C.drmIsKMS(fd i32) i32
fn C.drmIsMaster(fd i32) i32
fn C.drmSetMaster(fd i32) i32
fn C.drmDropMaster(fd i32) i32
fn C.drmModeGetResources(fd i32) &C.drmModeRes
fn C.drmModeFreeResources(ptr &C.drmModeRes)
fn C.drmModeGetConnectorCurrent(fd i32, connector_id u32) &C.drmModeConnector
fn C.drmModeFreeConnector(ptr &C.drmModeConnector)
fn C.drmModeGetEncoder(fd i32, encoder_id u32) &C.drmModeEncoder
fn C.drmModeFreeEncoder(ptr &C.drmModeEncoder)
fn C.drmModeGetCrtc(fd i32, crtc_id u32) &C.drmModeCrtc
fn C.drmModeFreeCrtc(ptr &C.drmModeCrtc)
fn C.drmModeSetCrtc(fd i32, crtc_id u32, buffer_id u32, x u32, y u32, connectors &u32, count i32, mode &C.drmModeModeInfo) i32
fn C.drmModeAddFB2(fd i32, width u32, height u32, pixel_format u32, bo_handles &u32, pitches &u32, offsets &u32, buf_id &u32, flags u32) i32
fn C.drmModeRmFB(fd i32, buffer_id u32) i32
fn C.drmModeDirtyFB(fd i32, buffer_id u32, clips voidptr, num_clips u32) i32
fn C.drmModePageFlip(fd i32, crtc_id u32, fb_id u32, flags u32, user_data voidptr) i32
fn C.drmHandleEvent(fd i32, evctx &C.drmEventContext) i32
fn C.drmModeGetConnectorTypeName(connector_type u32) &char

@[heap]
pub struct KmsNativeHandle {
pub:
	magic u64         = kms_native_magic
	kms   &KmsDisplay = unsafe { nil }
}

@[heap]
pub struct KmsDisplay {
pub mut:
	fd              i32 = -1
	acquired_master bool
	crtc_id         u32
	orig_fb_id      u32
	orig_x          u32
	orig_y          u32
	mode            C.drmModeModeInfo
	connectors      []u32
	conn_name       string
	width           int
	height          int
	modeset_done    bool
}

pub fn (k &KmsDisplay) native_handle() KmsNativeHandle {
	return KmsNativeHandle{
		magic: kms_native_magic
		kms:   k
	}
}

fn kms_connector_label(conn &C.drmModeConnector) string {
	name_ptr := C.drmModeGetConnectorTypeName(conn.connector_type)
	base := if name_ptr != unsafe { nil } {
		unsafe { cstring_to_vstring(name_ptr) }
	} else {
		'Unknown'
	}
	return '${base}-${conn.connector_type_id}'
}

fn kms_find_crtc_index(res &C.drmModeRes, crtc_id u32) int {
	for i in 0 .. res.count_crtcs {
		if unsafe { res.crtcs[i] } == crtc_id {
			return i
		}
	}
	return -1
}

pub fn open_kms_display(dev_path string) !&KmsDisplay {
	path := if dev_path.len > 0 {
		dev_path
	} else {
		os.getenv_opt('MESA_V_KMS_DEVICE') or { '/dev/dri/card0' }
	}
	fd := C.open(&char(path.str), o_rdwr | o_cloexec)
	if fd < 0 {
		return error('kms: cannot open `${path}` (errno ${int(C.errno)})')
	}
	if C.drmIsKMS(fd) == 0 {
		C.close(fd)
		return error('kms: `${path}` does not support KMS')
	}
	mut acquired_master := false
	if C.drmIsMaster(fd) == 0 {
		if C.drmSetMaster(fd) != 0 || C.drmIsMaster(fd) == 0 {
			C.close(fd)
			return error('kms: cannot acquire DRM master on `${path}` (errno ${int(C.errno)})')
		}
		acquired_master = true
	}

	res := C.drmModeGetResources(fd)
	if res == unsafe { nil } {
		if acquired_master {
			C.drmDropMaster(fd)
		}
		C.close(fd)
		return error('kms: drmModeGetResources failed (errno ${int(C.errno)})')
	}
	defer {
		C.drmModeFreeResources(res)
	}
	if res.count_connectors <= 0 || res.count_crtcs <= 0 {
		if acquired_master {
			C.drmDropMaster(fd)
		}
		C.close(fd)
		return error('kms: device exposes no connectors or CRTCs')
	}

	mut chosen_conn_id := u32(0)
	mut chosen_crtc_id := u32(0)
	mut chosen_label := ''
	mut chosen_is_edp := false
	for i in 0 .. res.count_connectors {
		conn_id := unsafe { res.connectors[i] }
		conn := C.drmModeGetConnectorCurrent(fd, conn_id)
		if conn == unsafe { nil } {
			continue
		}
		if conn.connection == drm_mode_connected && conn.encoder_id != 0 {
			enc := C.drmModeGetEncoder(fd, conn.encoder_id)
			if enc != unsafe { nil } {
				if enc.crtc_id != 0 {
					crtc := C.drmModeGetCrtc(fd, enc.crtc_id)
					if crtc != unsafe { nil } {
						if crtc.mode_valid != 0 && crtc.mode.hdisplay > 0 && crtc.mode.vdisplay > 0 {
							is_edp := conn.connector_type == drm_mode_connector_edp
							if chosen_crtc_id == 0 || (is_edp && !chosen_is_edp) {
								chosen_conn_id = conn_id
								chosen_crtc_id = enc.crtc_id
								chosen_label = kms_connector_label(conn)
								chosen_is_edp = is_edp
							}
						}
						C.drmModeFreeCrtc(crtc)
					}
				}
				C.drmModeFreeEncoder(enc)
			}
		}
		C.drmModeFreeConnector(conn)
		if chosen_is_edp {
			break
		}
	}

	if chosen_crtc_id == 0 || chosen_conn_id == 0 {
		if acquired_master {
			C.drmDropMaster(fd)
		}
		C.close(fd)
		return error('kms: no connected active connector/CRTC found')
	}
	crtc_idx := kms_find_crtc_index(res, chosen_crtc_id)
	if crtc_idx < 0 || crtc_idx >= 32 {
		if acquired_master {
			C.drmDropMaster(fd)
		}
		C.close(fd)
		return error('kms: active CRTC ${chosen_crtc_id} invalid')
	}
	orig_crtc := C.drmModeGetCrtc(fd, chosen_crtc_id)
	if orig_crtc == unsafe { nil } {
		if acquired_master {
			C.drmDropMaster(fd)
		}
		C.close(fd)
		return error('kms: drmModeGetCrtc(${chosen_crtc_id}) failed')
	}
	defer {
		C.drmModeFreeCrtc(orig_crtc)
	}
	if orig_crtc.mode_valid == 0 || orig_crtc.mode.hdisplay == 0 || orig_crtc.mode.vdisplay == 0 || orig_crtc.buffer_id == 0 {
		if acquired_master {
			C.drmDropMaster(fd)
		}
		C.close(fd)
		return error('kms: CRTC ${chosen_crtc_id} (${chosen_label}) has no valid active mode/fb')
	}

	mut attached := []u32{}
	for i in 0 .. res.count_connectors {
		cid := unsafe { res.connectors[i] }
		c := C.drmModeGetConnectorCurrent(fd, cid)
		if c == unsafe { nil } {
			continue
		}
		if c.encoder_id != 0 {
			e := C.drmModeGetEncoder(fd, c.encoder_id)
			if e != unsafe { nil } {
				if e.crtc_id == chosen_crtc_id && c.connection == drm_mode_connected && (e.possible_crtcs & (u32(1) << u32(crtc_idx))) != 0 {
					attached << cid
				}
				C.drmModeFreeEncoder(e)
			}
		}
		C.drmModeFreeConnector(c)
	}
	if attached.len == 0 {
		if acquired_master {
			C.drmDropMaster(fd)
		}
		C.close(fd)
		return error('kms: no connectors attached to CRTC ${chosen_crtc_id}')
	}

	return &KmsDisplay{
		fd:              fd
		acquired_master: acquired_master
		crtc_id:         chosen_crtc_id
		orig_fb_id:      orig_crtc.buffer_id
		orig_x:          orig_crtc.x
		orig_y:          orig_crtc.y
		mode:            orig_crtc.mode
		connectors:      attached
		conn_name:       chosen_label
		width:           int(orig_crtc.mode.hdisplay)
		height:          int(orig_crtc.mode.vdisplay)
	}
}

pub fn (k &KmsDisplay) add_fb2(bo &Buffer, width u32, height u32, pitch u32) !u32 {
	if k.fd < 0 {
		return error('kms: display closed')
	}
	handles := [u32(bo.handle()), u32(0), u32(0), u32(0)]
	pitches := [pitch, u32(0), u32(0), u32(0)]
	offsets := [u32(0), u32(0), u32(0), u32(0)]
	mut fb_id := u32(0)
	if C.drmModeAddFB2(k.fd, width, height, drm_format_xrgb8888, handles.data, pitches.data, offsets.data, &fb_id, 0) != 0 || fb_id == 0 {
		return error('kms: drmModeAddFB2(${width}x${height}, pitch=${pitch}) failed (errno ${int(C.errno)})')
	}
	return fb_id
}

pub fn (k &KmsDisplay) rm_fb(fb_id u32) {
	if k.fd >= 0 && fb_id != 0 {
		C.drmModeRmFB(k.fd, fb_id)
	}
}

fn page_flip_cb(_fd i32, _seq u32, _sec u32, _usec u32, user_data voidptr) {
	if user_data != unsafe { nil } {
		unsafe {
			*(&bool(user_data)) = true
		}
	}
}

pub fn (mut k KmsDisplay) present(fb_id u32) ! {
	if k.fd < 0 || fb_id == 0 {
		return error('kms: invalid display or fb_id')
	}
	if !k.modeset_done {
		mut mode_copy := k.mode
		if C.drmModeSetCrtc(k.fd, k.crtc_id, fb_id, 0, 0, k.connectors.data, i32(k.connectors.len), &mode_copy) != 0 {
			return error('kms: drmModeSetCrtc failed (errno ${int(C.errno)})')
		}
		C.drmModeDirtyFB(k.fd, fb_id, unsafe { nil }, 0)
		k.modeset_done = true
		return
	}
	mut flip_done := false
	if C.drmModePageFlip(k.fd, k.crtc_id, fb_id, drm_mode_page_flip_event, voidptr(&flip_done)) == 0 {
		evctx := C.drmEventContext{
			version:           2
			page_flip_handler: voidptr(page_flip_cb)
		}
		mut pfd := C.pollfd{
			fd:     k.fd
			events: poll_in
		}
		for _ in 0 .. 20 {
			if flip_done {
				break
			}
			rc := C.poll(&pfd, 1, 100)
			if rc > 0 && (pfd.revents & poll_in) != 0 {
				C.drmHandleEvent(k.fd, &evctx)
			} else if rc == 0 {
				break
			} else if rc < 0 && int(C.errno) != C.EINTR {
				break
			}
		}
		return
	}
	// Fallback to SetCrtc if PageFlip is not supported or busy.
	mut mode_copy := k.mode
	if C.drmModeSetCrtc(k.fd, k.crtc_id, fb_id, 0, 0, k.connectors.data, i32(k.connectors.len), &mode_copy) != 0 {
		return error('kms: drmModeSetCrtc fallback failed (errno ${int(C.errno)})')
	}
	C.drmModeDirtyFB(k.fd, fb_id, unsafe { nil }, 0)
}

pub fn (mut k KmsDisplay) restore_crtc() {
	if k.modeset_done && k.fd >= 0 {
		mut orig_mode := k.mode
		C.drmModeSetCrtc(k.fd, k.crtc_id, k.orig_fb_id, k.orig_x, k.orig_y, k.connectors.data, i32(k.connectors.len), &orig_mode)
		k.modeset_done = false
	}
}

pub fn (mut k KmsDisplay) restore_and_close() {
	k.restore_crtc()
	if k.acquired_master && k.fd >= 0 {
		C.drmDropMaster(k.fd)
		k.acquired_master = false
	}
	if k.fd >= 0 {
		C.close(k.fd)
		k.fd = -1
	}
}

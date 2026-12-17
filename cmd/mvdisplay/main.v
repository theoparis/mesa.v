module main

import os

#pkgconfig libdrm
#include <fcntl.h>
#include <unistd.h>
#include <signal.h>
#include <time.h>
#include <sys/mman.h>
#include <xf86drm.h>
#include <xf86drmMode.h>
#include <drm_fourcc.h>

const max_duration_secs = 300
const max_ppm_dim = 16384
const drm_cap_dumb_buffer = u64(0x1)
const drm_mode_connected = 1
const drm_mode_connector_edp = u32(14)
const drm_format_xrgb8888 = u32(0x34325258)
const clock_monotonic = i32(1)

struct C.timespec {
mut:
	tv_sec  i64
	tv_nsec i64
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

fn C.mmap(addr voidptr, length uint, prot i32, flags i32, fd i32, offset i64) voidptr
fn C.munmap(addr voidptr, length uint) i32
fn C.clock_gettime(clk_id i32, tp &C.timespec) i32
fn C.sigtimedwait(set &C.sigset_t, info voidptr, timeout &C.timespec) i32

fn C.drmIsKMS(fd i32) i32
fn C.drmIsMaster(fd i32) i32
fn C.drmSetMaster(fd i32) i32
fn C.drmDropMaster(fd i32) i32
fn C.drmGetCap(fd i32, capability u64, value &u64) i32
fn C.drmModeGetResources(fd i32) &C.drmModeRes
fn C.drmModeFreeResources(ptr &C.drmModeRes)
fn C.drmModeGetConnectorCurrent(fd i32, connector_id u32) &C.drmModeConnector
fn C.drmModeFreeConnector(ptr &C.drmModeConnector)
fn C.drmModeGetEncoder(fd i32, encoder_id u32) &C.drmModeEncoder
fn C.drmModeFreeEncoder(ptr &C.drmModeEncoder)
fn C.drmModeGetCrtc(fd i32, crtc_id u32) &C.drmModeCrtc
fn C.drmModeFreeCrtc(ptr &C.drmModeCrtc)
fn C.drmModeSetCrtc(fd i32, crtc_id u32, buffer_id u32, x u32, y u32, connectors &u32, count i32, mode &C.drmModeModeInfo) i32
fn C.drmModeCreateDumbBuffer(fd i32, width u32, height u32, bpp u32, flags u32, handle &u32, pitch &u32, size &u64) i32
fn C.drmModeDestroyDumbBuffer(fd i32, handle u32) i32
fn C.drmModeMapDumbBuffer(fd i32, handle u32, offset &u64) i32
fn C.drmModeAddFB2(fd i32, width u32, height u32, pixel_format u32, bo_handles &u32, pitches &u32, offsets &u32, buf_id &u32, flags u32) i32
fn C.drmModeRmFB(fd i32, buffer_id u32) i32
fn C.drmModeDirtyFB(fd i32, buffer_id u32, clips voidptr, num_clips u32) i32
fn C.drmModeGetConnectorTypeName(connector_type u32) &char

struct PpmImage {
	width  int
	height int
	rgb    []u8
	offset int
}

struct KmsSavedState {
	crtc_id     u32
	fb_id       u32
	x           u32
	y           u32
	mode        C.drmModeModeInfo
	connectors  []u32
	conn_name   string
}

fn noop_signal_handler(_sig int) {
}

fn parse_duration_ns(raw string) !i64 {
	if raw.len == 0 {
		return error('duration cannot be empty')
	}
	mut seen_dot := false
	mut int_part := i64(0)
	mut frac_ns := i64(0)
	mut frac_scale := i64(100_000_000)
	mut int_digits := 0
	mut frac_digits := 0
	for ch in raw {
		if ch == `.` {
			if seen_dot {
				return error('invalid duration `${raw}`')
			}
			seen_dot = true
			continue
		}
		if ch < `0` || ch > `9` {
			return error('invalid duration `${raw}`')
		}
		d := i64(ch - `0`)
		if !seen_dot {
			int_digits++
			if int_part > max_duration_secs {
				return error('duration `${raw}` exceeds maximum ${max_duration_secs}s')
			}
			int_part = int_part * 10 + d
		} else {
			frac_digits++
			if frac_scale >= 1 {
				frac_ns += d * frac_scale
				frac_scale /= 10
			}
		}
	}
	if int_digits == 0 || (seen_dot && frac_digits == 0) {
		return error('invalid duration `${raw}`')
	}
	if int_part > max_duration_secs || (int_part == max_duration_secs && frac_ns > 0) {
		return error('duration `${raw}` exceeds maximum ${max_duration_secs}s')
	}
	total_ns := int_part * 1_000_000_000 + frac_ns
	if total_ns <= 0 {
		return error('duration must be greater than 0')
	}
	return total_ns
}

fn is_ppm_ws(b u8) bool {
	return b == ` ` || b == `\t` || b == `\r` || b == `\n` || b == `\v` || b == `\f`
}

fn skip_ws_and_comments(data []u8, start int) int {
	mut i := start
	for i < data.len {
		if is_ppm_ws(data[i]) {
			i++
			continue
		}
		if data[i] == `#` {
			for i < data.len && data[i] != `\n` && data[i] != `\r` {
				i++
			}
			continue
		}
		break
	}
	return i
}

fn read_ppm_uint(data []u8, start int, max_allowed int) !(int, int) {
	mut i := skip_ws_and_comments(data, start)
	if i >= data.len || data[i] < `0` || data[i] > `9` {
		return error('invalid P6 PPM header: expected integer')
	}
	mut val := i64(0)
	for i < data.len && data[i] >= `0` && data[i] <= `9` {
		val = val * 10 + i64(data[i] - `0`)
		if val > max_allowed {
			return error('P6 PPM header value exceeds limit (${max_allowed})')
		}
		i++
	}
	if val <= 0 {
		return error('P6 PPM header value must be positive')
	}
	return int(val), i
}

fn load_ppm(path string) !PpmImage {
	data := os.read_bytes(path) or {
		return error('cannot read PPM file `${path}`: ${err}')
	}
	if data.len < 3 || data[0] != `P` || data[1] != `6` || !is_ppm_ws(data[2]) {
		return error('`${path}` is not a valid P6 PPM file')
	}
	mut pos := 3
	width, pos1 := read_ppm_uint(data, pos, max_ppm_dim)!
	height, pos2 := read_ppm_uint(data, pos1, max_ppm_dim)!
	maxval, pos3 := read_ppm_uint(data, pos2, 65535)!
	if pos3 >= data.len || !is_ppm_ws(data[pos3]) {
		return error('invalid P6 PPM header: missing whitespace after maxval')
	}
	pos = pos3 + 1
	sample_bytes := if maxval > 255 { 2 } else { 1 }
	expected := u64(width) * u64(height) * u64(3) * u64(sample_bytes)
	remaining := u64(data.len - pos)
	if remaining != expected {
		return error('P6 PPM pixel data length mismatch: expected ${expected} bytes, got ${remaining}')
	}
	if maxval == 255 {
		return PpmImage{
			width:  width
			height: height
			rgb:    data
			offset: pos
		}
	}
	px_count := width * height * 3
	mut rgb := []u8{len: px_count}
	if sample_bytes == 1 {
		for idx in 0 .. px_count {
			rgb[idx] = u8((u32(data[pos + idx]) * 255 + u32(maxval / 2)) / u32(maxval))
		}
	} else {
		for idx in 0 .. px_count {
			s := (u32(data[pos + idx * 2]) << 8) | u32(data[pos + idx * 2 + 1])
			rgb[idx] = u8((s * 255 + u32(maxval / 2)) / u32(maxval))
		}
	}
	return PpmImage{
		width:  width
		height: height
		rgb:    rgb
		offset: 0
	}
}

fn connector_label(conn &C.drmModeConnector) string {
	name_ptr := C.drmModeGetConnectorTypeName(conn.connector_type)
	base := if name_ptr != unsafe { nil } {
		unsafe { cstring_to_vstring(name_ptr) }
	} else {
		'Unknown'
	}
	return '${base}-${conn.connector_type_id}'
}

fn find_crtc_index(res &C.drmModeRes, crtc_id u32) int {
	for i in 0 .. res.count_crtcs {
		if unsafe { res.crtcs[i] } == crtc_id {
			return i
		}
	}
	return -1
}

fn select_active_kms_state(fd i32) !KmsSavedState {
	res := C.drmModeGetResources(fd)
	if res == unsafe { nil } {
		return error('drmModeGetResources failed (errno ${int(C.errno)})')
	}
	defer {
		C.drmModeFreeResources(res)
	}
	if res.count_connectors <= 0 || res.count_crtcs <= 0 {
		return error('DRM device exposes no connectors or CRTCs')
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
								chosen_label = connector_label(conn)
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
		return error('no connected active connector/CRTC found')
	}

	crtc_idx := find_crtc_index(res, chosen_crtc_id)
	if crtc_idx < 0 || crtc_idx >= 32 {
		return error('active CRTC ${chosen_crtc_id} not valid in DRM resources')
	}

	orig_crtc := C.drmModeGetCrtc(fd, chosen_crtc_id)
	if orig_crtc == unsafe { nil } {
		return error('drmModeGetCrtc(${chosen_crtc_id}) failed')
	}
	defer {
		C.drmModeFreeCrtc(orig_crtc)
	}

	if orig_crtc.mode_valid == 0 || orig_crtc.mode.hdisplay == 0 || orig_crtc.mode.vdisplay == 0 {
		return error('CRTC ${chosen_crtc_id} (${chosen_label}) has no valid active mode')
	}
	if orig_crtc.buffer_id == 0 {
		return error('CRTC ${chosen_crtc_id} (${chosen_label}) has fb_id=0; refusing unsafe configuration that cannot be restored with active mode')
	}

	fb_w := u32(orig_crtc.mode.hdisplay)
	fb_h := u32(orig_crtc.mode.vdisplay)
	if fb_w < res.min_width || fb_w > res.max_width || fb_h < res.min_height || fb_h > res.max_height {
		return error('CRTC mode ${fb_w}x${fb_h} outside device framebuffer bounds (${res.min_width}..${res.max_width} x ${res.min_height}..${res.max_height})')
	}

	mut attached := []u32{}
	for i in 0 .. res.count_connectors {
		cid := unsafe { res.connectors[i] }
		c := C.drmModeGetConnectorCurrent(fd, cid)
		if c == unsafe { nil } {
			return error('drmModeGetConnectorCurrent(${cid}) failed while validating CRTC attachments')
		}
		if c.encoder_id != 0 {
			e := C.drmModeGetEncoder(fd, c.encoder_id)
			if e == unsafe { nil } {
				C.drmModeFreeConnector(c)
				return error('drmModeGetEncoder(${c.encoder_id}) failed while validating CRTC attachments')
			}
			if e.crtc_id == chosen_crtc_id {
				if c.connection != drm_mode_connected {
					label := connector_label(c)
					C.drmModeFreeEncoder(e)
					C.drmModeFreeConnector(c)
					return error('connector ${cid} (${label}) attached to CRTC ${chosen_crtc_id} is not connected')
				}
				if (e.possible_crtcs & (u32(1) << u32(crtc_idx))) == 0 {
					C.drmModeFreeEncoder(e)
					C.drmModeFreeConnector(c)
					return error('encoder ${e.encoder_id} cannot drive CRTC ${chosen_crtc_id}')
				}
				attached << cid
			}
			C.drmModeFreeEncoder(e)
		}
		C.drmModeFreeConnector(c)
	}

	if attached.len == 0 {
		return error('no connectors attached to CRTC ${chosen_crtc_id}')
	}

	return KmsSavedState{
		crtc_id:    chosen_crtc_id
		fb_id:      orig_crtc.buffer_id
		x:          orig_crtc.x
		y:          orig_crtc.y
		mode:       orig_crtc.mode
		connectors: attached
		conn_name:  chosen_label
	}
}

// Map the complete image to the complete scanout, independently scaling X and Y.
fn draw_scaled(dst voidptr, pitch u32, fb_w u32, fb_h u32, img &PpmImage) {
	src_w := u32(img.width)
	src_h := u32(img.height)
	dst_w := fb_w
	dst_h := fb_h

	src := img.rgb
	src_off := img.offset
	if src_w == dst_w && src_h == dst_h {
		for dy in 0 .. int(dst_h) {
			mut row := unsafe { &u32(voidptr(&u8(dst) + u64(dy) * u64(pitch))) }
			src_row := src_off + dy * int(src_w) * 3
			for dx in 0 .. int(dst_w) {
				p := src_row + dx * 3
				unsafe {
					row[dx] = (u32(src[p]) << 16) | (u32(src[p + 1]) << 8) | u32(src[p + 2])
				}
			}
		}
		return
	}

	max_x_fp := i64(src_w - 1) * 65536
	max_y_fp := i64(src_h - 1) * 65536
	mut x0_arr := []int{len: int(dst_w)}
	mut x1_arr := []int{len: int(dst_w)}
	mut wx_arr := []i64{len: int(dst_w)}
	for dx in 0 .. int(dst_w) {
		mut fx := ((i64(dx) * 2 + 1) * i64(src_w) * 65536) / (2 * i64(dst_w)) - 32768
		if fx < 0 {
			fx = 0
		} else if fx > max_x_fp {
			fx = max_x_fp
		}
		x0 := int(fx >> 16)
		x0_arr[dx] = x0
		x1_arr[dx] = if x0 + 1 < int(src_w) { x0 + 1 } else { x0 }
		wx_arr[dx] = fx & 0xffff
	}

	src_stride := int(src_w) * 3
	for dy in 0 .. int(dst_h) {
		mut fy := ((i64(dy) * 2 + 1) * i64(src_h) * 65536) / (2 * i64(dst_h)) - 32768
		if fy < 0 {
			fy = 0
		} else if fy > max_y_fp {
			fy = max_y_fp
		}
		y0 := int(fy >> 16)
		y1 := if y0 + 1 < int(src_h) { y0 + 1 } else { y0 }
		wy := fy & 0xffff
		inv_wy := 65536 - wy

		row0 := src_off + y0 * src_stride
		row1 := src_off + y1 * src_stride
		mut dst_row := unsafe { &u32(voidptr(&u8(dst) + u64(dy) * u64(pitch))) }

		for dx in 0 .. int(dst_w) {
			x0 := x0_arr[dx] * 3
			x1 := x1_arr[dx] * 3
			wx := wx_arr[dx]
			inv_wx := 65536 - wx

			p00 := row0 + x0
			p10 := row0 + x1
			p01 := row1 + x0
			p11 := row1 + x1

			r_top := i64(src[p00]) * inv_wx + i64(src[p10]) * wx
			r_bot := i64(src[p01]) * inv_wx + i64(src[p11]) * wx
			r := u32(((r_top * inv_wy + r_bot * wy) + (i64(1) << 31)) >> 32)

			g_top := i64(src[p00 + 1]) * inv_wx + i64(src[p10 + 1]) * wx
			g_bot := i64(src[p01 + 1]) * inv_wx + i64(src[p11 + 1]) * wx
			g := u32(((g_top * inv_wy + g_bot * wy) + (i64(1) << 31)) >> 32)

			b_top := i64(src[p00 + 2]) * inv_wx + i64(src[p10 + 2]) * wx
			b_bot := i64(src[p01 + 2]) * inv_wx + i64(src[p11 + 2]) * wx
			b := u32(((b_top * inv_wy + b_bot * wy) + (i64(1) << 31)) >> 32)

			unsafe {
				dst_row[dx] = (r << 16) | (g << 8) | b
			}
		}
	}
}

fn run() !int {
	if os.args.len != 3 {
		return error('usage: mvdisplay <ppm-file> <duration-seconds>')
	}
	ppm_path := os.args[1]
	if ppm_path.len == 0 {
		return error('PPM file path cannot be empty')
	}
	duration_ns := parse_duration_ns(os.args[2])!
	img := load_ppm(ppm_path)!

	env_dev := os.getenv('MESA_V_KMS_DEVICE')
	dev_path := if env_dev.len > 0 { env_dev } else { '/dev/dri/card0' }

	fd := C.open(&char(dev_path.str), C.O_RDWR | C.O_CLOEXEC)
	if fd < 0 {
		return error('cannot open `${dev_path}` (errno ${int(C.errno)})')
	}
	defer {
		C.close(fd)
	}

	if C.drmIsKMS(fd) == 0 {
		return error('`${dev_path}` does not support KMS')
	}

	mut acquired_master := false
	if C.drmIsMaster(fd) == 0 {
		if C.drmSetMaster(fd) != 0 || C.drmIsMaster(fd) == 0 {
			return error('cannot acquire DRM master on `${dev_path}` (errno ${int(C.errno)})')
		}
		acquired_master = true
	}
	defer {
		if acquired_master {
			C.drmDropMaster(fd)
		}
	}

	mut dumb_cap := u64(0)
	if C.drmGetCap(fd, drm_cap_dumb_buffer, &dumb_cap) != 0 || dumb_cap == 0 {
		return error('`${dev_path}` does not support DRM dumb buffers')
	}

	saved := select_active_kms_state(fd)!
	fb_w := u32(saved.mode.hdisplay)
	fb_h := u32(saved.mode.vdisplay)

	mut dumb_handle := u32(0)
	mut dumb_pitch := u32(0)
	mut dumb_size := u64(0)
	if C.drmModeCreateDumbBuffer(fd, fb_w, fb_h, 32, 0, &dumb_handle, &dumb_pitch, &dumb_size) != 0 {
		return error('drmModeCreateDumbBuffer(${fb_w}x${fb_h}) failed (errno ${int(C.errno)})')
	}
	if dumb_handle == 0 || dumb_pitch % 4 != 0 || dumb_pitch < fb_w * 4 || dumb_size < u64(dumb_pitch) * u64(fb_h) {
		C.drmModeDestroyDumbBuffer(fd, dumb_handle)
		return error('drmModeCreateDumbBuffer returned invalid geometry (handle=${dumb_handle}, pitch=${dumb_pitch}, size=${dumb_size})')
	}
	defer {
		C.drmModeDestroyDumbBuffer(fd, dumb_handle)
	}

	handles := [dumb_handle, u32(0), u32(0), u32(0)]
	pitches := [dumb_pitch, u32(0), u32(0), u32(0)]
	offsets := [u32(0), u32(0), u32(0), u32(0)]
	mut dumb_fb_id := u32(0)
	if C.drmModeAddFB2(fd, fb_w, fb_h, drm_format_xrgb8888, handles.data, pitches.data, offsets.data, &dumb_fb_id, 0) != 0 {
		return error('drmModeAddFB2(XRGB8888, ${fb_w}x${fb_h}) failed (errno ${int(C.errno)})')
	}
	if dumb_fb_id == 0 {
		return error('drmModeAddFB2 returned fb_id=0')
	}
	mut keep_fb_until_restore := true
	defer {
		if !keep_fb_until_restore {
			C.drmModeRmFB(fd, dumb_fb_id)
		}
	}

	mut map_offset := u64(0)
	if C.drmModeMapDumbBuffer(fd, dumb_handle, &map_offset) != 0 {
		keep_fb_until_restore = false
		return error('drmModeMapDumbBuffer failed (errno ${int(C.errno)})')
	}
	map_ptr := C.mmap(unsafe { nil }, uint(dumb_size), C.PROT_READ | C.PROT_WRITE, C.MAP_SHARED, fd, i64(map_offset))
	if map_ptr == voidptr(-1) || map_ptr == unsafe { nil } {
		keep_fb_until_restore = false
		return error('mmap of dumb buffer failed (errno ${int(C.errno)})')
	}
	draw_scaled(map_ptr, dumb_pitch, fb_w, fb_h, &img)
	C.munmap(map_ptr, uint(dumb_size))

	// Install handlers and block SIGINT/SIGTERM before modifying display state so
	// signals cannot leave the CRTC unrestored.
	mut sig_mask := C.sigset_t{}
	mut old_mask := C.sigset_t{}
	C.sigemptyset(&sig_mask)
	if C.sigaddset(&sig_mask, C.SIGINT) != 0 || C.sigaddset(&sig_mask, C.SIGTERM) != 0 {
		keep_fb_until_restore = false
		return error('failed to construct signal mask')
	}

	mut sa := C.sigaction{
		sa_handler: noop_signal_handler
		sa_flags:   0
	}
	C.sigemptyset(unsafe { &C.sigset_t(voidptr(&sa.sa_mask)) })
	mut old_int_sa := C.sigaction{}
	mut old_term_sa := C.sigaction{}
	if C.sigaction(C.SIGINT, voidptr(&sa), voidptr(&old_int_sa)) != 0 {
		keep_fb_until_restore = false
		return error('sigaction(SIGINT) failed (errno ${int(C.errno)})')
	}
	defer {
		C.sigaction(C.SIGINT, voidptr(&old_int_sa), unsafe { nil })
	}
	if C.sigaction(C.SIGTERM, voidptr(&sa), voidptr(&old_term_sa)) != 0 {
		keep_fb_until_restore = false
		return error('sigaction(SIGTERM) failed (errno ${int(C.errno)})')
	}
	defer {
		C.sigaction(C.SIGTERM, voidptr(&old_term_sa), unsafe { nil })
	}

	if C.sigprocmask(C.SIG_BLOCK, &sig_mask, &old_mask) != 0 {
		keep_fb_until_restore = false
		return error('sigprocmask(SIG_BLOCK) failed (errno ${int(C.errno)})')
	}
	defer {
		C.sigprocmask(C.SIG_SETMASK, &old_mask, unsafe { nil })
	}

	zero_ts := C.timespec{
		tv_sec:  0
		tv_nsec: 0
	}
	pre_sig := C.sigtimedwait(&sig_mask, unsafe { nil }, &zero_ts)
	if pre_sig > 0 {
		keep_fb_until_restore = false
		return 128 + int(pre_sig)
	}

	mut mode_copy := saved.mode
	set_rc := C.drmModeSetCrtc(fd, saved.crtc_id, dumb_fb_id, 0, 0, saved.connectors.data, i32(saved.connectors.len), &mode_copy)
	if set_rc != 0 {
		keep_fb_until_restore = false
		return error('drmModeSetCrtc failed for dumb FB ${dumb_fb_id} on CRTC ${saved.crtc_id} (${set_rc}, errno ${int(C.errno)})')
	}
	C.drmModeDirtyFB(fd, dumb_fb_id, unsafe { nil }, 0)

	mut interrupted_sig := i32(0)
	mut now_ts := C.timespec{}
	if C.clock_gettime(clock_monotonic, &now_ts) == 0 {
		mut deadline_sec := now_ts.tv_sec + duration_ns / 1_000_000_000
		mut deadline_nsec := now_ts.tv_nsec + duration_ns % 1_000_000_000
		if deadline_nsec >= 1_000_000_000 {
			deadline_sec++
			deadline_nsec -= 1_000_000_000
		}
		for {
			if C.clock_gettime(clock_monotonic, &now_ts) != 0 {
				break
			}
			mut rem_sec := deadline_sec - now_ts.tv_sec
			mut rem_nsec := deadline_nsec - now_ts.tv_nsec
			if rem_nsec < 0 {
				rem_sec--
				rem_nsec += 1_000_000_000
			}
			if rem_sec < 0 || (rem_sec == 0 && rem_nsec <= 0) {
				break
			}
			rem_ts := C.timespec{
				tv_sec:  rem_sec
				tv_nsec: rem_nsec
			}
			sig := C.sigtimedwait(&sig_mask, unsafe { nil }, &rem_ts)
			if sig > 0 {
				interrupted_sig = sig
				break
			}
			if int(C.errno) == C.EAGAIN {
				break
			}
			if int(C.errno) == C.EINTR {
				continue
			}
			break
		}
	}

	mut orig_mode := saved.mode
	restore_rc := C.drmModeSetCrtc(fd, saved.crtc_id, saved.fb_id, saved.x, saved.y, saved.connectors.data, i32(saved.connectors.len), &orig_mode)
	if restore_rc != 0 {
		return error('CRITICAL: failed to restore CRTC ${saved.crtc_id} (${saved.conn_name}) to original fb_id=${saved.fb_id} (rc=${restore_rc}, errno ${int(C.errno)})')
	}
	keep_fb_until_restore = false

	println('mvdisplay: displayed ${ppm_path} (${img.width}x${img.height}) on ${saved.conn_name} CRTC ${saved.crtc_id} (${fb_w}x${fb_h}), restored fb_id=${saved.fb_id}')
	if interrupted_sig > 0 {
		return 128 + int(interrupted_sig)
	}
	return 0
}

fn main() {
	code := run() or {
		eprintln('mvdisplay: ${err}')
		exit(1)
	}
	if code != 0 {
		exit(code)
	}
}

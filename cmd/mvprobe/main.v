module main

import drm
import intel.gen9

const expected_store = u32(0xc0ffee42)
const clear_color = u32(0x44332211)

fn hex32(v u32) string {
	s := v.hex()
	return '0x' + '0'.repeat(if s.len < 8 { 8 - s.len } else { 0 }) + s
}

fn run() ! {
	node := '/dev/dri/renderD128'
	fd := drm.open_render_node(node)!
	defer {
		drm.close_fd(fd)
	}

	mgr := drm.new_bufmgr(fd)!
	defer {
		mgr.destroy()
	}
	devid := mgr.device_id()
	println('opened ${node}, device id ${hex32(u32(devid))}')

	run_noop(mgr)!
	run_mi_store(mgr)!
	run_blt_clear(mgr)!
}

fn run_noop(mgr &drm.Bufmgr) ! {
	mut batch := gen9.new_batch(mgr)!
	defer {
		batch.release()
	}
	batch.finish()
	batch.submit()!
	println('mi_noop batch: PASS')
}

fn run_mi_store(mgr &drm.Bufmgr) ! {
	target := mgr.alloc('mi store target', 4096, 4096)!
	defer {
		target.unref()
	}

	mut batch := gen9.new_batch(mgr)!
	defer {
		batch.release()
	}
	batch.emit_store_dword_imm(target, 0, expected_store)
	batch.finish()
	batch.submit()!
	target.wait(-1)!

	mut actual := u32(0)
	target.read(voidptr(&actual), 4)!
	if actual != expected_store {
		return error('mi_store_dword_imm: expected ${hex32(expected_store)}, got ${hex32(actual)}')
	}
	println('mi_store_dword_imm: PASS (${hex32(actual)})')
}

fn run_blt_clear(mgr &drm.Bufmgr) ! {
	width := u32(64)
	height := u32(64)
	pitch := width * 4
	size := u64(pitch) * u64(height)
	surface := mgr.alloc('blt target', size, 4096)!
	defer {
		surface.unref()
	}

	// Poison the surface from the CPU so a no-op GPU batch cannot pass.
	poison := []u32{len: int(width * height), init: 0xdeadbeef}
	surface.write(poison.data, size)!

	mut batch := gen9.new_batch(mgr)!
	defer {
		batch.release()
	}
	batch.ring = drm.exec_blt
	batch.emit_xy_color_blt(surface, 0, 0, 0, width, height, pitch, clear_color)
	batch.finish()
	batch.submit()!
	surface.wait(-1)!

	mut pixels := []u32{len: int(width * height)}
	surface.read(pixels.data, size)!
	for i, pixel in pixels {
		if pixel != clear_color {
			return error('xy_color_blt: pixel ${i} expected ${hex32(clear_color)}, got ${hex32(pixel)}')
		}
	}
	println('xy_color_blt: PASS (${width}x${height} ${hex32(clear_color)}, ${size} bytes)')
}

fn main() {
	run() or {
		eprintln('mvprobe: ${err}')
		exit(1)
	}
}

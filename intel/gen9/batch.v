module gen9

import drm

const batch_capacity = u64(8192)

// Intel Gen9 MI instruction headers (bits 28:23 opcode, low bits flags/length).
const mi_store_dword_imm_gen4 = u32(0x10000002)
const mi_batch_buffer_end = u32(0x05000000)

// XY_COLOR_BLT for Gen8+ (7 dwords).
pub const xy_color_blt_cmd = u32((2 << 29) | (0x50 << 22))
pub const blt_write_rgba = u32(3 << 20)
pub const blt_depth_32 = u32(3 << 24)
pub const blt_rop_color_copy = u32(0xf0 << 16)

pub struct Reloc {
pub mut:
	offset        u32
	target        &drm.Buffer
	target_offset u32
	read_domain   u32
	write_domain  u32
}

pub struct Batch {
pub mut:
	buffer drm.Buffer
	words  []u32
	relocs []Reloc
	ring   u32
}

pub fn new_batch(mgr &drm.Bufmgr) !Batch {
	buf := mgr.alloc('mesa-v batch', batch_capacity, 64)!
	return Batch{
		buffer: buf
		ring:   drm.exec_render
	}
}

// emit_address reserves a 64-bit address field and records a relocation to
// target. delta is added to the target address (use 1 for Modify Enable bits in
// STATE_BASE_ADDRESS).
pub fn (mut b Batch) emit_address(target &drm.Buffer, delta u32, read_domain u32, write_domain u32) {
	reloc_offset := u32(b.words.len * 4)
	addr := target.offset64() + u64(delta)
	b.emit(u32(addr & 0xffffffff))
	b.emit(u32(addr >> 32))
	b.relocs << Reloc{
		offset:        reloc_offset
		target:        target
		target_offset: delta
		read_domain:   read_domain
		write_domain:  write_domain
	}
}

// emit_store_dword_imm writes `value` into target at `offset` from the GPU.
// The target address is supplied by an execbuffer relocation.
pub fn (mut b Batch) emit_store_dword_imm(target &drm.Buffer, offset u32, value u32) {
	b.emit(mi_store_dword_imm_gen4)
	reloc_offset := u32(b.words.len * 4)
	addr := target.offset64() + u64(offset)
	b.emit(u32(addr & 0xffffffff))
	b.emit(u32(addr >> 32))
	b.emit(value)
	b.relocs << Reloc{
		offset:        reloc_offset
		target:        target
		target_offset: offset
		read_domain:   drm.domain_render
		write_domain:  drm.domain_render
	}
}

// emit_xy_color_blt fills a rectangle of a linear 32-bit surface. The surface
// address is supplied by an execbuffer relocation and must be submitted on the
// BLT ring.
pub fn (mut b Batch) emit_xy_color_blt(target &drm.Buffer, offset u32, x u32, y u32, width u32, height u32, pitch u32, color u32) {
	if width == 0 || height == 0 {
		return
	}
	b.emit(xy_color_blt_cmd | blt_write_rgba | u32(7 - 2))
	b.emit(blt_depth_32 | blt_rop_color_copy | pitch)
	b.emit((y << 16) | x)
	b.emit(((y + height) << 16) | (x + width))
	reloc_offset := u32(b.words.len * 4)
	addr := target.offset64() + u64(offset)
	b.emit(u32(addr & 0xffffffff))
	b.emit(u32(addr >> 32))
	b.emit(color)
	b.relocs << Reloc{
		offset:        reloc_offset
		target:        target
		target_offset: offset
		read_domain:   drm.domain_render
		write_domain:  drm.domain_render
	}
}

pub fn (b &Batch) ring_name() string {
	return match b.ring {
		drm.exec_blt { 'blt' }
		drm.exec_render { 'render' }
		else { 'ring ${b.ring}' }
	}
}

pub fn (b &Batch) bytes_used() u64 {
	return u64(b.words.len) * 4
}

pub fn (mut b Batch) emit(word u32) {
	b.words << word
}

pub fn (mut b Batch) finish() {
	b.emit(mi_batch_buffer_end)
	// i915 requires batch_start_offset and batch_len to be 8-byte aligned.
	if b.words.len % 2 != 0 {
		b.emit(0) // MI_NOOP
	}
}

pub fn (b &Batch) submit() ! {
	if b.words.len == 0 {
		return error('gen9: empty batch')
	}
	used := b.bytes_used()
	if used > b.buffer.size {
		return error('gen9: batch overflow (${used} > ${b.buffer.size})')
	}
	b.buffer.write(b.words.data, used)!
	for r in b.relocs {
		b.buffer.emit_reloc(r.offset, r.target, r.target_offset, r.read_domain, r.write_domain)!
	}
	b.buffer.exec(int(used), b.ring)!
}

pub fn (b &Batch) release() {
	b.buffer.unref()
}

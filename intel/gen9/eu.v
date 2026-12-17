module gen9

import math

// Gen9 (Skylake) EU native instruction encoding (128 bits, Align1).
// Field positions match Mesa's gfx8/gfx9 brw_inst layout and the kernels are
// the same shape as the hardware-tested Gen9 kernels used by Nyx.

const eu_exec_simd8 = u32(3)

const eu_rf_arf = u32(0)
const eu_rf_grf = u32(1)
const eu_rf_imm = u32(3)

const eu_ty_ud = u32(0)
const eu_ty_f = u32(7)

const eu_hstride_1 = u32(1)
const eu_width_8 = u32(3)
const eu_vstride_8 = u32(4)

const eu_op_mov = u32(1)
const eu_op_mul = u32(65)
const eu_op_send = u32(49)
const eu_op_pln = u32(90)

const eu_sfid_sampler = u32(2)
const eu_sfid_render_cache = u32(5)
const eu_sfid_urb = u32(6)

const eu_rt_msg_type = u32(12)
const eu_rt_mode_simd8_lo = u32(4)
const eu_urb_op_simd8_write = u32(7)

fn eu_set_bits(mut inst [4]u32, hi u32, lo u32, val u32) {
	dw := int(lo / 32)
	width := hi - lo + 1
	shift := lo % 32
	mask := if width >= 32 { u32(0xffffffff) } else { (u32(1) << width) - 1 }
	inst[dw] = (inst[dw] & ~(mask << shift)) | ((val & mask) << shift)
}

fn eu_base(opcode u32, exec u32) [4]u32 {
	mut inst := [4]u32{}
	eu_set_bits(mut inst, 6, 0, opcode)
	eu_set_bits(mut inst, 23, 21, exec)
	return inst
}

fn eu_set_dst(mut inst [4]u32, file u32, ty u32, regnum u32, subreg u32, hstride u32) {
	eu_set_bits(mut inst, 36, 35, file)
	eu_set_bits(mut inst, 40, 37, ty)
	eu_set_bits(mut inst, 52, 48, subreg)
	eu_set_bits(mut inst, 60, 53, regnum)
	eu_set_bits(mut inst, 62, 61, hstride)
}

fn eu_set_src0_grf(mut inst [4]u32, ty u32, regnum u32, subreg u32, vs u32, width u32, hs u32) {
	eu_set_bits(mut inst, 42, 41, eu_rf_grf)
	eu_set_bits(mut inst, 46, 43, ty)
	eu_set_bits(mut inst, 68, 64, subreg)
	eu_set_bits(mut inst, 76, 69, regnum)
	eu_set_bits(mut inst, 81, 80, hs)
	eu_set_bits(mut inst, 84, 82, width)
	eu_set_bits(mut inst, 88, 85, vs)
}

fn eu_set_src1_grf(mut inst [4]u32, ty u32, regnum u32, subreg u32, vs u32, width u32, hs u32) {
	eu_set_bits(mut inst, 90, 89, eu_rf_grf)
	eu_set_bits(mut inst, 94, 91, ty)
	eu_set_bits(mut inst, 100, 96, subreg)
	eu_set_bits(mut inst, 108, 101, regnum)
	eu_set_bits(mut inst, 113, 112, hs)
	eu_set_bits(mut inst, 116, 114, width)
	eu_set_bits(mut inst, 120, 117, vs)
}

fn eu_set_src0_imm(mut inst [4]u32, ty u32, imm u32) {
	eu_set_bits(mut inst, 42, 41, eu_rf_imm)
	eu_set_bits(mut inst, 46, 43, ty)
	inst[3] = imm
}

fn eu_mov_grf(ty u32, dst u32, src u32) [4]u32 {
	mut inst := eu_base(eu_op_mov, eu_exec_simd8)
	eu_set_dst(mut inst, eu_rf_grf, ty, dst, 0, eu_hstride_1)
	eu_set_src0_grf(mut inst, ty, src, 0, eu_vstride_8, eu_width_8, eu_hstride_1)
	return inst
}

fn eu_mov_imm_f(dst u32, imm f32) [4]u32 {
	mut inst := eu_base(eu_op_mov, eu_exec_simd8)
	eu_set_dst(mut inst, eu_rf_grf, eu_ty_f, dst, 0, eu_hstride_1)
	eu_set_src0_imm(mut inst, eu_ty_f, math.f32_bits(imm))
	return inst
}

fn eu_mul_grf(dst u32, src0 u32, src1 u32) [4]u32 {
	mut inst := eu_base(eu_op_mul, eu_exec_simd8)
	eu_set_dst(mut inst, eu_rf_grf, eu_ty_f, dst, 0, eu_hstride_1)
	eu_set_src0_grf(mut inst, eu_ty_f, src0, 0, eu_vstride_8, eu_width_8, eu_hstride_1)
	eu_set_src1_grf(mut inst, eu_ty_f, src1, 0, eu_vstride_8, eu_width_8, eu_hstride_1)
	return inst
}

// Plane interpolation: dst = setup.r + setup.g * bary_u + setup.b * bary_v.
// setup is a replicated 4-tuple at .0 or .4; bary is the SIMD8 pair at g2/g3.
fn eu_pln(exec u32, dst u32, setup_reg u32, setup_subreg u32, bary_reg u32) [4]u32 {
	mut inst := eu_base(eu_op_pln, exec)
	eu_set_dst(mut inst, eu_rf_grf, eu_ty_f, dst, 0, eu_hstride_1)
	eu_set_src0_grf(mut inst, eu_ty_f, setup_reg, setup_subreg, 0, 0, 0)
	eu_set_src1_grf(mut inst, eu_ty_f, bary_reg, 0, eu_vstride_8, eu_width_8, eu_hstride_1)
	return inst
}

fn eu_send_grf(sfid u32, dst_grf u32, src_grf u32, desc u32) [4]u32 {
	mut inst := eu_base(eu_op_send, eu_exec_simd8)
	eu_set_bits(mut inst, 27, 24, sfid)
	eu_set_dst(mut inst, eu_rf_grf, eu_ty_ud, dst_grf, 0, eu_hstride_1)
	eu_set_src0_grf(mut inst, eu_ty_ud, src_grf, 0, eu_vstride_8, eu_width_8, eu_hstride_1)
	eu_set_bits(mut inst, 90, 89, eu_rf_imm)
	inst[3] = desc
	return inst
}

fn eu_send_eot(sfid u32, base_grf u32, desc u32) [4]u32 {
	mut inst := eu_base(eu_op_send, eu_exec_simd8)
	eu_set_bits(mut inst, 27, 24, sfid)
	eu_set_dst(mut inst, eu_rf_arf, eu_ty_ud, 0, 0, eu_hstride_1)
	eu_set_src0_grf(mut inst, eu_ty_ud, base_grf, 0, eu_vstride_8, eu_width_8, eu_hstride_1)
	// Immediate descriptor lives in src1 file + DW3.
	eu_set_bits(mut inst, 90, 89, eu_rf_imm)
	inst[3] = desc
	return inst
}

fn eu_urb_write_desc(mlen u32, offset u32, eot bool) u32 {
	return (if eot { u32(1) << 31 } else { u32(0) }) | (mlen << 25) | (u32(1) << 19) | (offset << 4) | eu_urb_op_simd8_write
}

fn eu_sampler_sample_desc(bti u32, sampler u32, mlen u32, rlen u32) u32 {
	// Gen9 Sampler SIMD8 'sample' (msg_type=0, simd_mode=1 (SIMD8), header_present=0).
	return (mlen << 25) | (rlen << 20) | (u32(1) << 17) | ((sampler & 0xf) << 8) | (bti & 0xff)
}

fn eu_rt_write_desc(mlen u32, bti u32) u32 {
	return (u32(1) << 31) | (mlen << 25) | (eu_rt_msg_type << 14) | (u32(1) << 12) | (eu_rt_mode_simd8_lo << 8) | (bti & 0xff)
}

fn eu_append(mut kernel []u32, inst [4]u32) {
	kernel << inst[0]
	kernel << inst[1]
	kernel << inst[2]
	kernel << inst[3]
}

// Pass-through vertex shader used by the 3D pipeline. It reads the VF
// deinterleaved payload (position g2-g5, colour g6-g9, texcoord g10-g13),
// writes the VUE header + position with one URB message and the colour +
// texcoord with a second (max 8 data phases per URB write), then ends the thread.
pub fn build_vs_kernel() []u32 {
	mut k := []u32{}
	// URB return handles from R1.
	eu_append(mut k, eu_mov_grf(eu_ty_ud, 14, 1))
	// VUE header (DW0-DW3) zeroed.
	eu_append(mut k, eu_mov_imm_f(15, 0.0))
	eu_append(mut k, eu_mov_imm_f(16, 0.0))
	eu_append(mut k, eu_mov_imm_f(17, 0.0))
	eu_append(mut k, eu_mov_imm_f(18, 0.0))
	// Clip-space position (DW4-DW7).
	eu_append(mut k, eu_mov_grf(eu_ty_f, 19, 2))
	eu_append(mut k, eu_mov_grf(eu_ty_f, 20, 3))
	eu_append(mut k, eu_mov_grf(eu_ty_f, 21, 4))
	eu_append(mut k, eu_mov_grf(eu_ty_f, 22, 5))
	// Header + position: mlen 9 (1 header + 8 data GRFs), offset 0, not EOT.
	eu_append(mut k, eu_send_eot(eu_sfid_urb, 14, eu_urb_write_desc(9, 0, false)))
	// Second write: handles again then colour (DW8-DW11) + texcoord (DW12-DW15), offset 2 (DW8), mlen 9, EOT.
	eu_append(mut k, eu_mov_grf(eu_ty_ud, 23, 1))
	eu_append(mut k, eu_mov_grf(eu_ty_f, 24, 6))
	eu_append(mut k, eu_mov_grf(eu_ty_f, 25, 7))
	eu_append(mut k, eu_mov_grf(eu_ty_f, 26, 8))
	eu_append(mut k, eu_mov_grf(eu_ty_f, 27, 9))
	eu_append(mut k, eu_mov_grf(eu_ty_f, 28, 10))
	eu_append(mut k, eu_mov_grf(eu_ty_f, 29, 11))
	eu_append(mut k, eu_mov_grf(eu_ty_f, 30, 12))
	eu_append(mut k, eu_mov_grf(eu_ty_f, 31, 13))
	eu_append(mut k, eu_send_eot(eu_sfid_urb, 23, eu_urb_write_desc(9, 2, true)))
	return k
}

// Interpolated-colour SIMD8 pixel shader. With BIM_PERSPECTIVE_PIXEL the PS
// payload is g0/g1 header, g2/g3 barycentrics, and attribute-0 plane setup at
// g4/g5. Each RGBA channel is interpolated with PLN.
pub fn build_ps_attr_kernel() []u32 {
	mut k := []u32{}
	eu_append(mut k, eu_pln(eu_exec_simd8, 10, 4, 0, 2)) // R <- g4.0
	eu_append(mut k, eu_pln(eu_exec_simd8, 11, 4, 16, 2)) // G <- g4.4
	eu_append(mut k, eu_pln(eu_exec_simd8, 12, 5, 0, 2)) // B <- g5.0
	eu_append(mut k, eu_pln(eu_exec_simd8, 13, 5, 16, 2)) // A <- g5.4
	eu_append(mut k, eu_send_eot(eu_sfid_render_cache, 10, eu_rt_write_desc(4, 0)))
	return k
}

// Textured + vertex-colour modulated SIMD8 pixel shader.
// PS payload: g0/g1 header, g2/g3 barycentrics, attr-0 (RGBA) at g4/g5,
// attr-1 (UV) at g6/g7. Samples BTI 1 with sampler 0 and outputs v_color * tex.
pub fn build_ps_tex_kernel() []u32 {
	mut k := []u32{}
	// Interpolate UV into g8/g9.
	eu_append(mut k, eu_pln(eu_exec_simd8, 8, 6, 0, 2)) // U <- g6.0
	eu_append(mut k, eu_pln(eu_exec_simd8, 9, 6, 16, 2)) // V <- g6.4
	// Sample texture (BTI 1, sampler 0, mlen=2 (u,v), rlen=4 (rgba)) -> g14..g17.
	eu_append(mut k, eu_send_grf(eu_sfid_sampler, 14, 8, eu_sampler_sample_desc(1, 0, 2, 4)))
	// Interpolate vertex RGBA into g10..g13.
	eu_append(mut k, eu_pln(eu_exec_simd8, 10, 4, 0, 2)) // R <- g4.0
	eu_append(mut k, eu_pln(eu_exec_simd8, 11, 4, 16, 2)) // G <- g4.4
	eu_append(mut k, eu_pln(eu_exec_simd8, 12, 5, 0, 2)) // B <- g5.0
	eu_append(mut k, eu_pln(eu_exec_simd8, 13, 5, 16, 2)) // A <- g5.4
	// Modulate vertex color by sampled texel.
	eu_append(mut k, eu_mul_grf(10, 10, 14))
	eu_append(mut k, eu_mul_grf(11, 11, 15))
	eu_append(mut k, eu_mul_grf(12, 12, 16))
	eu_append(mut k, eu_mul_grf(13, 13, 17))
	eu_append(mut k, eu_send_eot(eu_sfid_render_cache, 10, eu_rt_write_desc(4, 0)))
	return k
}

// Dual-textured (source * mask) SIMD8 pixel shader for XRender composite.
// PS payload: g0/g1 header, g2/g3 barycentrics, attr-0 (RGBA) at g4/g5,
// attr-1 (src_u, src_v, mask_u, mask_v) at g6/g7.
// Samples BTI 1 with sampler 0 (source) and BTI 2 with sampler 1 (mask),
// outputting v_color * source * mask.a (premultiplied composite).
pub fn build_ps_src_mask_kernel() []u32 {
	mut k := []u32{}
	// Interpolate source UV (attr-1 .xy) into g8/g9.
	eu_append(mut k, eu_pln(eu_exec_simd8, 8, 6, 0, 2)) // src_u <- g6.0
	eu_append(mut k, eu_pln(eu_exec_simd8, 9, 6, 16, 2)) // src_v <- g6.4
	// Sample source (BTI 1, sampler 0) -> g14..g17.
	eu_append(mut k, eu_send_grf(eu_sfid_sampler, 14, 8, eu_sampler_sample_desc(1, 0, 2, 4)))
	// Interpolate mask UV (attr-1 .zw) into g18/g19.
	eu_append(mut k, eu_pln(eu_exec_simd8, 18, 7, 0, 2)) // mask_u <- g7.0
	eu_append(mut k, eu_pln(eu_exec_simd8, 19, 7, 16, 2)) // mask_v <- g7.4
	// Sample mask (BTI 2, sampler 1) -> g20..g23 (mask.a in g23).
	eu_append(mut k, eu_send_grf(eu_sfid_sampler, 20, 18, eu_sampler_sample_desc(2, 1, 2, 4)))
	// Interpolate vertex RGBA into g10..g13.
	eu_append(mut k, eu_pln(eu_exec_simd8, 10, 4, 0, 2))
	eu_append(mut k, eu_pln(eu_exec_simd8, 11, 4, 16, 2))
	eu_append(mut k, eu_pln(eu_exec_simd8, 12, 5, 0, 2))
	eu_append(mut k, eu_pln(eu_exec_simd8, 13, 5, 16, 2))
	// Modulate: v_color * source * mask.a.
	eu_append(mut k, eu_mul_grf(10, 10, 14))
	eu_append(mut k, eu_mul_grf(11, 11, 15))
	eu_append(mut k, eu_mul_grf(12, 12, 16))
	eu_append(mut k, eu_mul_grf(13, 13, 17))
	eu_append(mut k, eu_mul_grf(10, 10, 23))
	eu_append(mut k, eu_mul_grf(11, 11, 23))
	eu_append(mut k, eu_mul_grf(12, 12, 23))
	eu_append(mut k, eu_mul_grf(13, 13, 23))
	eu_append(mut k, eu_send_eot(eu_sfid_render_cache, 10, eu_rt_write_desc(4, 0)))
	return k
}

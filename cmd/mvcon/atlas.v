module main

import math
import os
import text.shape

const gl_texture_2d = u32(0x0de1)
const gl_unpack_alignment = u32(0x0cf5)
const gl_alpha = u32(0x1906)
const gl_unsigned_byte = u32(0x1401)
const gl_texture_mag_filter = u32(0x2800)
const gl_texture_min_filter = u32(0x2801)
const gl_texture_wrap_s = u32(0x2802)
const gl_texture_wrap_t = u32(0x2803)
const gl_linear = i32(0x2601)
const gl_clamp_to_edge = i32(0x812f)

fn C.glPixelStorei(pname u32, param i32)
fn C.glGenTextures(n i32, textures &u32)
fn C.glDeleteTextures(n i32, textures &u32)
fn C.glBindTexture(target u32, texture u32)
fn C.glTexParameteri(target u32, pname u32, param i32)
fn C.glTexImage2D(target u32, level i32, internal_format i32, width i32, height i32, border i32, format u32, typ u32, data voidptr)
fn C.glTexSubImage2D(target u32, level i32, xoffset i32, yoffset i32, width i32, height i32, format u32, typ u32, data voidptr)

pub struct GlyphEntry {
pub:
	u0     f32
	v0     f32
	u1     f32
	v1     f32
	left   int
	top    int
	width  int
	height int
	valid  bool
}

@[heap]
pub struct GlyphAtlas {
pub mut:
	regular   &shape.Font
	bold      &shape.Font = unsafe { nil }
	fallbacks []&shape.Font
	em_px     f64
	cell_w    int
	cell_h    int
	baseline  int
	tex_id    u32
	atlas_w   int
	atlas_h   int
	pen_x     int
	pen_y     int
	row_h     int
	cache     map[u64]GlyphEntry
}

pub fn find_default_fonts() (string, string, []string) {
	reg_candidates := [
		'/usr/share/fonts/dejavu/DejaVuSansMono.ttf',
		'/usr/share/fonts/TTF/DejaVuSansMono.ttf',
		'/usr/share/fonts/urw-fonts/NimbusMonoPS-Regular.ttf',
		'/usr/share/fonts/dejavu/DejaVuSans.ttf',
	]
	bold_candidates := [
		'/usr/share/fonts/dejavu/DejaVuSansMono-Bold.ttf',
		'/usr/share/fonts/TTF/DejaVuSansMono-Bold.ttf',
		'/usr/share/fonts/urw-fonts/NimbusMonoPS-Bold.ttf',
	]
	fallback_candidates := [
		'/usr/share/fonts/dejavu/DejaVuSans.ttf',
		'/usr/share/fonts/unifont/unifont.otf',
	]
	mut reg := ''
	for p in reg_candidates {
		if os.is_file(p) {
			reg = p
			break
		}
	}
	mut bold := ''
	for p in bold_candidates {
		if os.is_file(p) {
			bold = p
			break
		}
	}
	mut fb := []string{}
	for p in fallback_candidates {
		if p != reg && os.is_file(p) {
			fb << p
		}
	}
	return reg, bold, fb
}

pub fn new_glyph_atlas(regular_path string, bold_path string, fallback_paths []string, em_px f64) !&GlyphAtlas {
	if regular_path == '' {
		return error('atlas: no font file found')
	}
	reg := shape.load_font_file(regular_path)!
	mut bold_font := &shape.Font(unsafe { nil })
	if bold_path != '' && os.is_file(bold_path) {
		if bf := shape.load_font_file(bold_path) {
			bold_font = bf
		}
	}
	mut fbs := []&shape.Font{}
	for fp in fallback_paths {
		if fp != '' && os.is_file(fp) {
			if ff := shape.load_font_file(fp) {
				fbs << ff
			}
		}
	}

	m_gid := reg.glyph_index(`M`)
	adv := reg.glyph_advance(m_gid, em_px)
	asc := reg.ascent(em_px)
	desc := reg.descent(em_px)
	lh := reg.line_height(em_px)
	cell_w := int(math.max(4.0, math.round(adv)))
	baseline := int(math.ceil(asc))
	cell_h := int(math.max(f64(baseline) + math.ceil(desc), math.ceil(lh)))
	dim := if em_px >= 24.0 { 2048 } else { 1024 }

	mut tex_id := u32(0)
	C.glGenTextures(1, &tex_id)
	C.glBindTexture(gl_texture_2d, tex_id)
	C.glTexParameteri(gl_texture_2d, gl_texture_min_filter, gl_linear)
	C.glTexParameteri(gl_texture_2d, gl_texture_mag_filter, gl_linear)
	C.glTexParameteri(gl_texture_2d, gl_texture_wrap_s, gl_clamp_to_edge)
	C.glTexParameteri(gl_texture_2d, gl_texture_wrap_t, gl_clamp_to_edge)
	C.glPixelStorei(gl_unpack_alignment, 1)
	C.glTexImage2D(gl_texture_2d, 0, i32(gl_alpha), dim, dim, 0, gl_alpha, gl_unsigned_byte, unsafe { nil })

	mut atlas := &GlyphAtlas{
		regular:   reg
		bold:      bold_font
		fallbacks: fbs
		em_px:     em_px
		cell_w:    cell_w
		cell_h:    cell_h
		baseline:  baseline
		tex_id:    tex_id
		atlas_w:   dim
		atlas_h:   dim
		pen_x:     2
		pen_y:     2
		row_h:     0
		cache:     map[u64]GlyphEntry{}
	}
	for cp := u32(0x20); cp <= u32(0x7e); cp++ {
		atlas.get_glyph(rune(cp), false)
		if bold_font != unsafe { nil } {
			atlas.get_glyph(rune(cp), true)
		}
	}
	return atlas
}

fn (a &GlyphAtlas) resolve_font(ch rune, bold bool) (&shape.Font, u16) {
	if bold && a.bold != unsafe { nil } && a.bold.has_glyph(ch) {
		return a.bold, a.bold.glyph_index(ch)
	}
	if a.regular.has_glyph(ch) {
		return a.regular, a.regular.glyph_index(ch)
	}
	for fb in a.fallbacks {
		if fb.has_glyph(ch) {
			return fb, fb.glyph_index(ch)
		}
	}
	return a.regular, a.regular.glyph_index(ch)
}

pub fn (mut a GlyphAtlas) get_glyph(ch rune, bold bool) GlyphEntry {
	key := (u64(u32(ch)) << 1) | u64(if bold { 1 } else { 0 })
	if key in a.cache {
		return a.cache[key] or { GlyphEntry{} }
	}
	f, gid := a.resolve_font(ch, bold)
	bm := f.rasterize(gid, a.em_px, 0, 0)
	if bm.is_empty() || bm.width <= 0 || bm.height <= 0 {
		entry := GlyphEntry{}
		a.cache[key] = entry
		return entry
	}
	pad := 2
	if a.pen_x + bm.width + pad > a.atlas_w {
		a.pen_x = pad
		a.pen_y += a.row_h + pad
		a.row_h = 0
	}
	if a.pen_y + bm.height + pad > a.atlas_h || a.pen_x + bm.width + pad > a.atlas_w {
		entry := GlyphEntry{}
		a.cache[key] = entry
		return entry
	}
	px := a.pen_x
	py := a.pen_y
	a.pen_x += bm.width + pad
	if bm.height > a.row_h {
		a.row_h = bm.height
	}
	C.glBindTexture(gl_texture_2d, a.tex_id)
	C.glPixelStorei(gl_unpack_alignment, 1)
	C.glTexSubImage2D(gl_texture_2d, 0, px, py, bm.width, bm.height, gl_alpha, gl_unsigned_byte, bm.coverage.data)
	entry := GlyphEntry{
		u0:     f32(px) / f32(a.atlas_w)
		v0:     f32(py) / f32(a.atlas_h)
		u1:     f32(px + bm.width) / f32(a.atlas_w)
		v1:     f32(py + bm.height) / f32(a.atlas_h)
		left:   bm.left
		top:    bm.top
		width:  bm.width
		height: bm.height
		valid:  true
	}
	a.cache[key] = entry
	return entry
}

pub fn (mut a GlyphAtlas) destroy() {
	if a.tex_id != 0 {
		mut id := a.tex_id
		C.glDeleteTextures(1, &id)
		a.tex_id = 0
	}
}

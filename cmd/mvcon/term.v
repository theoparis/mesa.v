module main

pub const attr_bold = u8(1 << 0)
pub const attr_dim = u8(1 << 1)
pub const attr_italic = u8(1 << 2)
pub const attr_underline = u8(1 << 3)
pub const attr_inverse = u8(1 << 4)

pub const default_bg = u32(0x111318)
pub const default_fg = u32(0xe6e9ef)
pub const default_cursor_bg = u32(0xd8dee9)
pub const default_cursor_fg = u32(0x111318)

pub struct Cell {
pub mut:
	ch    rune = ` `
	fg    u32  = default_fg
	bg    u32  = default_bg
	attrs u8
}

enum ParseState {
	ground
	esc
	esc_skip // intermediate byte like ESC ( B
	csi
	osc
	osc_esc
	dcs
	dcs_esc
}

const ansi16_palette = [
	u32(0x1e222a), // 0 black
	u32(0xe06c75), // 1 red
	u32(0x98c379), // 2 green
	u32(0xe5c07b), // 3 yellow
	u32(0x61afef), // 4 blue
	u32(0xc678dd), // 5 magenta
	u32(0x56b6c2), // 6 cyan
	u32(0xd0d5df), // 7 white
	u32(0x5c6370), // 8 bright black
	u32(0xf2777a), // 9 bright red
	u32(0xb5e890), // 10 bright green
	u32(0xffd479), // 11 bright yellow
	u32(0x79c0ff), // 12 bright blue
	u32(0xd896ff), // 13 bright magenta
	u32(0x76d9e6), // 14 bright cyan
	u32(0xffffff), // 15 bright white
]!

pub fn xterm_color(idx int) u32 {
	if idx < 0 {
		return default_fg
	}
	if idx < 16 {
		return ansi16_palette[idx]
	}
	if idx < 232 {
		c := idx - 16
		r_idx := c / 36
		g_idx := (c / 6) % 6
		b_idx := c % 6
		levels := [u32(0), 95, 135, 175, 215, 255]!
		return (levels[r_idx] << 16) | (levels[g_idx] << 8) | levels[b_idx]
	}
	if idx < 256 {
		v := u32(8 + (idx - 232) * 10)
		return (v << 16) | (v << 8) | v
	}
	return default_fg
}

pub struct Terminal {
pub mut:
	cols           int
	rows           int
	cells          []Cell
	alt_cells      []Cell
	in_alt         bool
	scrollback     [][]Cell
	scroll_offset  int
	max_scrollback int = 1000
	cur_x          int
	cur_y          int
	saved_x        int
	saved_y        int
	saved_fg       u32 = default_fg
	saved_bg       u32 = default_bg
	saved_attrs    u8
	saved_alt_x    int
	saved_alt_y    int
	cur_fg         u32 = default_fg
	cur_bg         u32 = default_bg
	cur_attrs      u8
	cursor_visible bool = true
	scroll_top     int
	scroll_bottom  int
	pending_wrap   bool
	autowrap       bool = true
	app_cursor     bool
	dirty          bool = true
	reply_buf      []u8
mut:
	state     ParseState = .ground
	csi_buf   []u8
	utf8_buf  [4]u8
	utf8_len  int
	utf8_need int
}

pub fn new_terminal(cols int, rows int) &Terminal {
	c := if cols > 0 { cols } else { 80 }
	r := if rows > 0 { rows } else { 24 }
	mut t := &Terminal{
		cols:          c
		rows:          r
		cells:         []Cell{len: c * r, init: Cell{}}
		alt_cells:     []Cell{len: c * r, init: Cell{}}
		scroll_top:    0
		scroll_bottom: r - 1
	}
	return t
}

fn (t &Terminal) blank_cell() Cell {
	return Cell{
		ch:    ` `
		fg:    t.cur_fg
		bg:    t.cur_bg
		attrs: 0
	}
}

pub fn (mut t Terminal) resize(new_cols int, new_rows int) {
	if new_cols <= 0 || new_rows <= 0 || (new_cols == t.cols && new_rows == t.rows) {
		return
	}
	mut next_cells := []Cell{len: new_cols * new_rows, init: Cell{}}
	copy_cols := if new_cols < t.cols { new_cols } else { t.cols }
	copy_rows := if new_rows < t.rows { new_rows } else { t.rows }
	for y in 0 .. copy_rows {
		for x in 0 .. copy_cols {
			next_cells[y * new_cols + x] = t.cells[y * t.cols + x]
		}
	}
	t.cells = next_cells
	t.alt_cells = []Cell{len: new_cols * new_rows, init: Cell{}}
	t.cols = new_cols
	t.rows = new_rows
	t.scroll_top = 0
	t.scroll_bottom = new_rows - 1
	if t.cur_x >= new_cols {
		t.cur_x = new_cols - 1
	}
	if t.cur_y >= new_rows {
		t.cur_y = new_rows - 1
	}
	t.pending_wrap = false
	t.dirty = true
}

pub fn (mut t Terminal) take_replies() []u8 {
	if t.reply_buf.len == 0 {
		return []u8{}
	}
	out := t.reply_buf.clone()
	t.reply_buf.clear()
	return out
}

pub fn (mut t Terminal) scroll_view(delta int) {
	if t.in_alt {
		return
	}
	t.scroll_offset += delta
	if t.scroll_offset < 0 {
		t.scroll_offset = 0
	}
	if t.scroll_offset > t.scrollback.len {
		t.scroll_offset = t.scrollback.len
	}
	t.dirty = true
}

pub fn (t &Terminal) visible_cell(x int, y int) Cell {
	if x < 0 || x >= t.cols || y < 0 || y >= t.rows {
		return Cell{}
	}
	if t.in_alt || t.scroll_offset == 0 {
		return t.cells[y * t.cols + x]
	}
	// History index: row 0 at bottom of scrollback is scrollback.len - 1.
	virtual_y := t.scrollback.len - t.scroll_offset + y
	if virtual_y < 0 {
		return Cell{}
	}
	if virtual_y < t.scrollback.len {
		row := t.scrollback[virtual_y]
		if x < row.len {
			return row[x]
		}
		return Cell{}
	}
	screen_y := virtual_y - t.scrollback.len
	if screen_y >= 0 && screen_y < t.rows {
		return t.cells[screen_y * t.cols + x]
	}
	return Cell{}
}

pub fn (t &Terminal) cursor_pos() (int, int, bool) {
	vis := t.cursor_visible && (t.in_alt || t.scroll_offset == 0)
	return t.cur_x, t.cur_y, vis
}

fn (mut t Terminal) clear_cells(start int, end int) {
	blank := t.blank_cell()
	mut i := start
	if i < 0 {
		i = 0
	}
	limit := if end > t.cells.len { t.cells.len } else { end }
	for i < limit {
		t.cells[i] = blank
		i++
	}
}

fn (mut t Terminal) scroll_up(top int, bottom int, count int) {
	if top < 0 || bottom >= t.rows || top > bottom || count <= 0 {
		return
	}
	region_rows := bottom - top + 1
	n := if count > region_rows { region_rows } else { count }
	// Record scrollback when scrolling the primary screen from top row 0.
	if !t.in_alt && top == 0 && bottom == t.rows - 1 {
		for r in 0 .. n {
			mut line := []Cell{len: t.cols}
			for x in 0 .. t.cols {
				line[x] = t.cells[r * t.cols + x]
			}
			t.scrollback << line
			if t.scrollback.len > t.max_scrollback {
				t.scrollback.delete(0)
			}
		}
	}
	for r := top; r <= bottom - n; r++ {
		dst := r * t.cols
		src := (r + n) * t.cols
		for x in 0 .. t.cols {
			t.cells[dst + x] = t.cells[src + x]
		}
	}
	t.clear_cells((bottom - n + 1) * t.cols, (bottom + 1) * t.cols)
}

fn (mut t Terminal) scroll_down(top int, bottom int, count int) {
	if top < 0 || bottom >= t.rows || top > bottom || count <= 0 {
		return
	}
	region_rows := bottom - top + 1
	n := if count > region_rows { region_rows } else { count }
	for r := bottom; r >= top + n; r-- {
		dst := r * t.cols
		src := (r - n) * t.cols
		for x in 0 .. t.cols {
			t.cells[dst + x] = t.cells[src + x]
		}
	}
	t.clear_cells(top * t.cols, (top + n) * t.cols)
}

fn (mut t Terminal) linefeed() {
	t.pending_wrap = false
	if t.cur_y == t.scroll_bottom {
		t.scroll_up(t.scroll_top, t.scroll_bottom, 1)
	} else if t.cur_y < t.rows - 1 {
		t.cur_y++
	}
}

fn (mut t Terminal) reverse_index() {
	t.pending_wrap = false
	if t.cur_y == t.scroll_top {
		t.scroll_down(t.scroll_top, t.scroll_bottom, 1)
	} else if t.cur_y > 0 {
		t.cur_y--
	}
}

fn (mut t Terminal) put_rune(ch rune) {
	if t.scroll_offset != 0 && !t.in_alt {
		t.scroll_offset = 0
	}
	if t.pending_wrap {
		if t.autowrap {
			t.cur_x = 0
			t.linefeed()
		} else {
			t.cur_x = t.cols - 1
		}
		t.pending_wrap = false
	}
	if t.cur_y >= 0 && t.cur_y < t.rows && t.cur_x >= 0 && t.cur_x < t.cols {
		t.cells[t.cur_y * t.cols + t.cur_x] = Cell{
			ch:    ch
			fg:    t.cur_fg
			bg:    t.cur_bg
			attrs: t.cur_attrs
		}
	}
	if t.cur_x + 1 >= t.cols {
		if t.autowrap {
			t.pending_wrap = true
		}
	} else {
		t.cur_x++
	}
}

fn (mut t Terminal) reset() {
	t.in_alt = false
	t.cur_fg = default_fg
	t.cur_bg = default_bg
	t.cur_attrs = 0
	t.cur_x = 0
	t.cur_y = 0
	t.saved_x = 0
	t.saved_y = 0
	t.saved_fg = default_fg
	t.saved_bg = default_bg
	t.saved_attrs = 0
	t.cursor_visible = true
	t.scroll_top = 0
	t.scroll_bottom = t.rows - 1
	t.pending_wrap = false
	t.autowrap = true
	t.app_cursor = false
	t.scroll_offset = 0
	t.clear_cells(0, t.cells.len)
}

fn (mut t Terminal) enter_alt_screen(save_cursor bool) {
	if save_cursor {
		t.saved_alt_x = t.cur_x
		t.saved_alt_y = t.cur_y
	}
	if !t.in_alt {
		t.alt_cells = t.cells.clone()
		t.in_alt = true
		t.scroll_offset = 0
	}
	t.clear_cells(0, t.cells.len)
	t.cur_x = 0
	t.cur_y = 0
	t.pending_wrap = false
}

fn (mut t Terminal) leave_alt_screen(restore_cursor bool) {
	if t.in_alt {
		if t.alt_cells.len == t.cells.len {
			t.cells = t.alt_cells.clone()
		} else {
			t.clear_cells(0, t.cells.len)
		}
		t.in_alt = false
		t.scroll_offset = 0
	}
	if restore_cursor {
		t.cur_x = t.saved_alt_x
		t.cur_y = t.saved_alt_y
		if t.cur_x >= t.cols {
			t.cur_x = t.cols - 1
		}
		if t.cur_y >= t.rows {
			t.cur_y = t.rows - 1
		}
	}
	t.pending_wrap = false
}

fn parse_csi_params(raw []u8) (bool, []int) {
	mut priv := false
	mut start := 0
	if raw.len > 0 && (raw[0] == `?` || raw[0] == `>` || raw[0] == `!`) {
		priv = raw[0] == `?`
		start = 1
	}
	if start >= raw.len {
		return priv, []int{}
	}
	mut params := []int{}
	mut cur := 0
	mut has_digit := false
	for i := start; i < raw.len; i++ {
		b := raw[i]
		if b >= `0` && b <= `9` {
			cur = cur * 10 + int(b - `0`)
			has_digit = true
		} else if b == `;` || b == `:` {
			params << if has_digit { cur } else { 0 }
			cur = 0
			has_digit = false
		}
	}
	if has_digit || params.len > 0 {
		params << if has_digit { cur } else { 0 }
	}
	return priv, params
}

fn csi_p(params []int, idx int, def int) int {
	if idx >= params.len || params[idx] <= 0 {
		return def
	}
	return params[idx]
}

fn (mut t Terminal) apply_sgr(params []int) {
	if params.len == 0 {
		t.cur_fg = default_fg
		t.cur_bg = default_bg
		t.cur_attrs = 0
		return
	}
	mut i := 0
	for i < params.len {
		p := params[i]
		match p {
			0 {
				t.cur_fg = default_fg
				t.cur_bg = default_bg
				t.cur_attrs = 0
			}
			1 {
				t.cur_attrs |= attr_bold
			}
			2 {
				t.cur_attrs |= attr_dim
			}
			3 {
				t.cur_attrs |= attr_italic
			}
			4 {
				t.cur_attrs |= attr_underline
			}
			7 {
				t.cur_attrs |= attr_inverse
			}
			22 {
				t.cur_attrs &= ~(attr_bold | attr_dim)
			}
			23 {
				t.cur_attrs &= ~attr_italic
			}
			24 {
				t.cur_attrs &= ~attr_underline
			}
			27 {
				t.cur_attrs &= ~attr_inverse
			}
			30...37 {
				t.cur_fg = xterm_color(p - 30)
			}
			38 {
				if i + 1 < params.len && params[i + 1] == 5 && i + 2 < params.len {
					t.cur_fg = xterm_color(params[i + 2])
					i += 2
				} else if i + 1 < params.len && params[i + 1] == 2 && i + 4 < params.len {
					r := u32(params[i + 2] & 0xff)
					g := u32(params[i + 3] & 0xff)
					b := u32(params[i + 4] & 0xff)
					t.cur_fg = (r << 16) | (g << 8) | b
					i += 4
				}
			}
			39 {
				t.cur_fg = default_fg
			}
			40...47 {
				t.cur_bg = xterm_color(p - 40)
			}
			48 {
				if i + 1 < params.len && params[i + 1] == 5 && i + 2 < params.len {
					t.cur_bg = xterm_color(params[i + 2])
					i += 2
				} else if i + 1 < params.len && params[i + 1] == 2 && i + 4 < params.len {
					r := u32(params[i + 2] & 0xff)
					g := u32(params[i + 3] & 0xff)
					b := u32(params[i + 4] & 0xff)
					t.cur_bg = (r << 16) | (g << 8) | b
					i += 4
				}
			}
			49 {
				t.cur_bg = default_bg
			}
			90...97 {
				t.cur_fg = xterm_color(8 + (p - 90))
			}
			100...107 {
				t.cur_bg = xterm_color(8 + (p - 100))
			}
			else {}
		}
		i++
	}
}

fn (mut t Terminal) dispatch_csi(final_byte u8) {
	priv, params := parse_csi_params(t.csi_buf)
	if priv {
		enable := final_byte == `h`
		if final_byte == `h` || final_byte == `l` {
			for p in params {
				match p {
					1 {
						t.app_cursor = enable
					}
					7 {
						t.autowrap = enable
					}
					25 {
						t.cursor_visible = enable
					}
					47, 1047 {
						if enable {
							t.enter_alt_screen(false)
						} else {
							t.leave_alt_screen(false)
						}
					}
					1049 {
						if enable {
							t.enter_alt_screen(true)
						} else {
							t.leave_alt_screen(true)
						}
					}
					else {}
				}
			}
		}
		return
	}

	match final_byte {
		`A` {
			t.pending_wrap = false
			n := csi_p(params, 0, 1)
			t.cur_y -= n
			if t.cur_y < t.scroll_top {
				t.cur_y = t.scroll_top
			}
		}
		`B` {
			t.pending_wrap = false
			n := csi_p(params, 0, 1)
			t.cur_y += n
			if t.cur_y > t.scroll_bottom {
				t.cur_y = t.scroll_bottom
			}
		}
		`C` {
			t.pending_wrap = false
			n := csi_p(params, 0, 1)
			t.cur_x += n
			if t.cur_x >= t.cols {
				t.cur_x = t.cols - 1
			}
		}
		`D` {
			t.pending_wrap = false
			n := csi_p(params, 0, 1)
			t.cur_x -= n
			if t.cur_x < 0 {
				t.cur_x = 0
			}
		}
		`E` {
			t.pending_wrap = false
			n := csi_p(params, 0, 1)
			t.cur_y += n
			if t.cur_y >= t.rows {
				t.cur_y = t.rows - 1
			}
			t.cur_x = 0
		}
		`F` {
			t.pending_wrap = false
			n := csi_p(params, 0, 1)
			t.cur_y -= n
			if t.cur_y < 0 {
				t.cur_y = 0
			}
			t.cur_x = 0
		}
		`G`, `\`` {
			t.pending_wrap = false
			col := csi_p(params, 0, 1) - 1
			t.cur_x = if col < 0 {
				0
			} else if col >= t.cols {
				t.cols - 1
			} else {
				col
			}
		}
		`d` {
			t.pending_wrap = false
			row := csi_p(params, 0, 1) - 1
			t.cur_y = if row < 0 {
				0
			} else if row >= t.rows {
				t.rows - 1
			} else {
				row
			}
		}
		`H`, `f` {
			t.pending_wrap = false
			row := csi_p(params, 0, 1) - 1
			col := csi_p(params, 1, 1) - 1
			t.cur_y = if row < 0 {
				0
			} else if row >= t.rows {
				t.rows - 1
			} else {
				row
			}
			t.cur_x = if col < 0 {
				0
			} else if col >= t.cols {
				t.cols - 1
			} else {
				col
			}
		}
		`J` {
			mode := if params.len > 0 { params[0] } else { 0 }
			pos := t.cur_y * t.cols + t.cur_x
			match mode {
				0 { t.clear_cells(pos, t.cells.len) }
				1 { t.clear_cells(0, pos + 1) }
				2 { t.clear_cells(0, t.cells.len) }
				3 {
					t.clear_cells(0, t.cells.len)
					t.scrollback.clear()
					t.scroll_offset = 0
				}
				else {}
			}
		}
		`K` {
			mode := if params.len > 0 { params[0] } else { 0 }
			row_start := t.cur_y * t.cols
			row_end := row_start + t.cols
			pos := row_start + t.cur_x
			match mode {
				0 { t.clear_cells(pos, row_end) }
				1 { t.clear_cells(row_start, pos + 1) }
				2 { t.clear_cells(row_start, row_end) }
				else {}
			}
		}
		`X` {
			n := csi_p(params, 0, 1)
			row_start := t.cur_y * t.cols
			mut end := row_start + t.cur_x + n
			if end > row_start + t.cols {
				end = row_start + t.cols
			}
			t.clear_cells(row_start + t.cur_x, end)
		}
		`L` {
			n := csi_p(params, 0, 1)
			if t.cur_y >= t.scroll_top && t.cur_y <= t.scroll_bottom {
				t.scroll_down(t.cur_y, t.scroll_bottom, n)
			}
		}
		`M` {
			n := csi_p(params, 0, 1)
			if t.cur_y >= t.scroll_top && t.cur_y <= t.scroll_bottom {
				t.scroll_up(t.cur_y, t.scroll_bottom, n)
			}
		}
		`@` {
			n := csi_p(params, 0, 1)
			row_start := t.cur_y * t.cols
			for x := t.cols - 1; x >= t.cur_x + n; x-- {
				t.cells[row_start + x] = t.cells[row_start + x - n]
			}
			mut end := t.cur_x + n
			if end > t.cols {
				end = t.cols
			}
			t.clear_cells(row_start + t.cur_x, row_start + end)
		}
		`P` {
			n := csi_p(params, 0, 1)
			row_start := t.cur_y * t.cols
			for x := t.cur_x; x < t.cols - n; x++ {
				t.cells[row_start + x] = t.cells[row_start + x + n]
			}
			mut clr_start := t.cols - n
			if clr_start < t.cur_x {
				clr_start = t.cur_x
			}
			t.clear_cells(row_start + clr_start, row_start + t.cols)
		}
		`S` {
			n := csi_p(params, 0, 1)
			t.scroll_up(t.scroll_top, t.scroll_bottom, n)
		}
		`T` {
			n := csi_p(params, 0, 1)
			t.scroll_down(t.scroll_top, t.scroll_bottom, n)
		}
		`r` {
			top := csi_p(params, 0, 1) - 1
			bottom := csi_p(params, 1, t.rows) - 1
			if top >= 0 && bottom < t.rows && top < bottom {
				t.scroll_top = top
				t.scroll_bottom = bottom
				t.cur_x = 0
				t.cur_y = 0
				t.pending_wrap = false
			}
		}
		`m` {
			t.apply_sgr(params)
		}
		`n` {
			code := if params.len > 0 { params[0] } else { 0 }
			if code == 6 {
				reply := '\x1b[${t.cur_y + 1};${t.cur_x + 1}R'
				t.reply_buf << reply.bytes()
			} else if code == 5 {
				t.reply_buf << '\x1b[0n'.bytes()
			}
		}
		`c` {
			if params.len == 0 || params[0] == 0 {
				t.reply_buf << '\x1b[?62;c'.bytes()
			}
		}
		`s` {
			t.saved_x = t.cur_x
			t.saved_y = t.cur_y
		}
		`u` {
			t.cur_x = t.saved_x
			t.cur_y = t.saved_y
			if t.cur_x >= t.cols {
				t.cur_x = t.cols - 1
			}
			if t.cur_y >= t.rows {
				t.cur_y = t.rows - 1
			}
		}
		else {}
	}
}

fn (mut t Terminal) handle_control(b u8) bool {
	match b {
		0x07 { // BEL
			return true
		}
		0x08 { // BS
			t.pending_wrap = false
			if t.cur_x > 0 {
				t.cur_x--
			}
			return true
		}
		0x09 { // TAB
			t.pending_wrap = false
			next := ((t.cur_x / 8) + 1) * 8
			t.cur_x = if next >= t.cols { t.cols - 1 } else { next }
			return true
		}
		0x0a, 0x0b, 0x0c { // LF, VT, FF
			t.linefeed()
			return true
		}
		0x0d { // CR
			t.pending_wrap = false
			t.cur_x = 0
			return true
		}
		0x1b { // ESC
			t.state = .esc
			return true
		}
		else {
			return b < 0x20
		}
	}
}

pub fn (mut t Terminal) feed(data []u8) {
	if data.len == 0 {
		return
	}
	for b in data {
		match t.state {
			.ground {
				if b < 0x20 {
					t.handle_control(b)
					continue
				}
				if b < 0x80 {
					t.utf8_len = 0
					t.utf8_need = 0
					t.put_rune(rune(b))
					continue
				}
				if (b & 0xc0) == 0x80 {
					// UTF-8 continuation byte.
					if t.utf8_need > 0 && t.utf8_len < 4 {
						t.utf8_buf[t.utf8_len] = b
						t.utf8_len++
						if t.utf8_len == t.utf8_need {
							r := decode_utf8(t.utf8_buf, t.utf8_len)
							t.utf8_len = 0
							t.utf8_need = 0
							t.put_rune(r)
						}
					}
					continue
				}
				// Leading UTF-8 byte.
				t.utf8_buf[0] = b
				t.utf8_len = 1
				if (b & 0xe0) == 0xc0 {
					t.utf8_need = 2
				} else if (b & 0xf0) == 0xe0 {
					t.utf8_need = 3
				} else if (b & 0xf8) == 0xf0 {
					t.utf8_need = 4
				} else {
					t.utf8_len = 0
					t.utf8_need = 0
					t.put_rune(`\ufffd`)
				}
			}
			.esc {
				match b {
					`[` {
						t.state = .csi
						t.csi_buf.clear()
					}
					`]` {
						t.state = .osc
					}
					`P`, `^`, `_` {
						t.state = .dcs
					}
					`(`, `)`, `*`, `+`, `#`, ` ` {
						t.state = .esc_skip
					}
					`M` {
						t.reverse_index()
						t.state = .ground
					}
					`D` {
						t.linefeed()
						t.state = .ground
					}
					`E` {
						t.cur_x = 0
						t.linefeed()
						t.state = .ground
					}
					`7` {
						t.saved_x = t.cur_x
						t.saved_y = t.cur_y
						t.saved_fg = t.cur_fg
						t.saved_bg = t.cur_bg
						t.saved_attrs = t.cur_attrs
						t.state = .ground
					}
					`8` {
						t.cur_x = t.saved_x
						t.cur_y = t.saved_y
						if t.cur_x >= t.cols {
							t.cur_x = t.cols - 1
						}
						if t.cur_y >= t.rows {
							t.cur_y = t.rows - 1
						}
						t.cur_fg = t.saved_fg
						t.cur_bg = t.saved_bg
						t.cur_attrs = t.saved_attrs
						t.pending_wrap = false
						t.state = .ground
					}
					`c` {
						t.reset()
						t.state = .ground
					}
					else {
						t.state = .ground
					}
				}
			}
			.esc_skip {
				t.state = .ground
			}
			.csi {
				if b == 0x1b {
					t.state = .esc
				} else if b < 0x20 {
					t.handle_control(b)
				} else if b >= 0x40 && b <= 0x7e {
					t.dispatch_csi(b)
					t.state = .ground
				} else {
					if t.csi_buf.len < 64 {
						t.csi_buf << b
					}
				}
			}
			.osc {
				if b == 0x07 {
					t.state = .ground
				} else if b == 0x1b {
					t.state = .osc_esc
				}
			}
			.osc_esc {
				if b == `\\` {
					t.state = .ground
				} else {
					t.state = .osc
				}
			}
			.dcs {
				if b == 0x1b {
					t.state = .dcs_esc
				}
			}
			.dcs_esc {
				if b == `\\` {
					t.state = .ground
				} else {
					t.state = .dcs
				}
			}
		}
	}
	t.dirty = true
}

fn decode_utf8(buf [4]u8, n int) rune {
	return match n {
		2 { rune(((u32(buf[0]) & 0x1f) << 6) | (u32(buf[1]) & 0x3f)) }
		3 {
			rune(((u32(buf[0]) & 0x0f) << 12) | ((u32(buf[1]) & 0x3f) << 6) | (u32(buf[2]) & 0x3f))
		}
		4 {
			rune(((u32(buf[0]) & 0x07) << 18) | ((u32(buf[1]) & 0x3f) << 12) | ((u32(buf[2]) & 0x3f) << 6) | (u32(buf[3]) & 0x3f))
		}
		else { `\ufffd` }
	}
}

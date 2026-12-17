module main

fn row_text(t &Terminal, y int) string {
	mut out := []rune{}
	for x in 0 .. t.cols {
		out << t.visible_cell(x, y).ch
	}
	return out.string().trim_right(' ')
}

fn test_plain_text_and_utf8() {
	mut t := new_terminal(20, 5)
	t.feed('Hello λ→∞!'.bytes())
	assert row_text(t, 0) == 'Hello λ→∞!'
	x, y, vis := t.cursor_pos()
	assert x == 10
	assert y == 0
	assert vis
}

fn test_wrap_and_scrollback() {
	mut t := new_terminal(5, 2)
	t.feed('12345abcdeXYZ'.bytes())
	// Line 0 scrolled into scrollback when 'XYZ' wrapped onto a 3rd row.
	assert t.scrollback.len == 1
	assert row_text(t, 0) == 'abcde'
	assert row_text(t, 1) == 'XYZ'
	t.scroll_view(1)
	assert row_text(t, 0) == '12345'
	assert row_text(t, 1) == 'abcde'
	_, _, vis := t.cursor_pos()
	assert !vis
}

fn test_sgr_colors_and_attrs() {
	mut t := new_terminal(30, 4)
	t.feed('\x1b[1;32mG\x1b[38;2;255;140;0mT\x1b[48;5;21mB\x1b[0mN'.bytes())
	c0 := t.visible_cell(0, 0)
	assert c0.ch == `G`
	assert (c0.attrs & attr_bold) != 0
	assert c0.fg == xterm_color(2)

	c1 := t.visible_cell(1, 0)
	assert c1.ch == `T`
	assert c1.fg == u32((255 << 16) | (140 << 8) | 0)

	c2 := t.visible_cell(2, 0)
	assert c2.ch == `B`
	assert c2.bg == xterm_color(21)

	c3 := t.visible_cell(3, 0)
	assert c3.ch == `N`
	assert c3.fg == default_fg
	assert c3.bg == default_bg
	assert c3.attrs == 0
}

fn test_cursor_movement_and_erase() {
	mut t := new_terminal(10, 4)
	t.feed('ABCDEFGHIJ'.bytes())
	t.feed('\x1b[1;5H\x1b[K'.bytes())
	assert row_text(t, 0) == 'ABCD'
	t.feed('\x1b[2;3Hxy'.bytes())
	assert row_text(t, 1) == '  xy'
	t.feed('\x1b[2J\x1b[Hhi'.bytes())
	assert row_text(t, 0) == 'hi'
	assert row_text(t, 1) == ''
}

fn test_scroll_region() {
	mut t := new_terminal(6, 4)
	t.feed('top\r\nmid1\r\nmid2\r\nbot'.bytes())
	t.feed('\x1b[2;3r\x1b[3;1H\nnext'.bytes())
	assert row_text(t, 0) == 'top'
	assert row_text(t, 1) == 'mid2'
	assert row_text(t, 2) == 'next'
	assert row_text(t, 3) == 'bot'
}

fn test_alt_screen_and_dsr() {
	mut t := new_terminal(10, 3)
	t.feed('main'.bytes())
	t.feed('\x1b[?1049halt'.bytes())
	assert t.in_alt
	assert row_text(t, 0) == 'alt'
	t.feed('\x1b[?1049l'.bytes())
	assert !t.in_alt
	assert row_text(t, 0) == 'main'

	t.feed('\x1b[2;4H\x1b[6n'.bytes())
	reply := t.take_replies()
	assert reply.bytestr() == '\x1b[2;4R'
}

fn test_osc_consumed_cleanly() {
	mut t := new_terminal(20, 2)
	t.feed('\x1b]0;my-title\x07ok\x1b]2;other\x1b\\!'.bytes())
	assert row_text(t, 0) == 'ok!'
}

fn test_is_local_vt_name() {
	assert is_local_vt_name('/dev/tty1')
	assert is_local_vt_name('/dev/tty12')
	assert !is_local_vt_name('/dev/pts/0')
	assert !is_local_vt_name('/dev/ttyS0')
	assert !is_local_vt_name('/dev/ttyUSB0')
	assert !is_local_vt_name('/dev/tty')
	assert !is_local_vt_name('')
}

fn test_evdev_key_translation() {
	mut im := &InputManager{}
	// Press 'a' (30) -> 'a'
	a1 := im.handle_evdev_key(30, 1)
	assert a1.kind == .bytes && a1.data == [u8(`a`)]
	// Shift + 'a' -> 'A'
	im.handle_evdev_key(42, 1)
	a2 := im.handle_evdev_key(30, 1)
	assert a2.kind == .bytes && a2.data == [u8(`A`)]
	im.handle_evdev_key(42, 0)
	// Ctrl + 'c' (46) -> 0x03
	im.handle_evdev_key(29, 1)
	a3 := im.handle_evdev_key(46, 1)
	assert a3.kind == .bytes && a3.data == [u8(0x03)]
	im.handle_evdev_key(29, 0)
}

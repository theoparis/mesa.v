module main

import os

#include <termios.h>

struct C.termios {
mut:
	c_iflag  u32
	c_oflag  u32
	c_cflag  u32
	c_lflag  u32
	c_line   u8
	c_cc     [32]u8
	c_ispeed u32
	c_ospeed u32
}

struct EvdevInputEvent {
	tv_sec  i64
	tv_usec i64
	typ     u16
	code    u16
	value   i32
}

fn C.isatty(fd i32) i32
fn C.tcgetattr(fd i32, termios_p &C.termios) i32
fn C.tcsetattr(fd i32, optional_actions i32, termios_p &C.termios) i32
fn C.cfmakeraw(termios_p &C.termios)

const ev_key = u16(0x01)
const eviocgbit_key = u64(0x80204521) // _IOC(_IOC_READ, 'E', 0x21, 32)
const vt_activate = u64(0x5606)

pub enum InputActionKind {
	none
	bytes
	scroll_up
	scroll_down
	quit
	vt_switch
}

pub struct InputAction {
pub:
	kind InputActionKind
	data []u8
	vt   int
}

@[heap]
pub struct InputManager {
pub mut:
	tty_fd      i32 = -1
	tty_saved   bool
	orig_termios C.termios
	evdev_fds   []i32
	shift_l     bool
	shift_r     bool
	ctrl_l      bool
	ctrl_r      bool
	alt_l       bool
	alt_r       bool
	caps_lock   bool
	app_cursor  bool
}

fn is_evdev_keyboard(fd i32) bool {
	mut bits := [32]u8{}
	if C.ioctl(fd, eviocgbit_key, voidptr(&bits[0])) < 0 {
		return false
	}
	// Check key 1 (ESC) and key 30 (KEY_A) are supported.
	has_esc := (bits[0] & (1 << 1)) != 0
	has_a := (bits[30 / 8] & (1 << (30 % 8))) != 0
	return has_esc && has_a
}

pub fn new_input_manager(tty_path string, force_evdev bool, headless bool) &InputManager {
	mut im := &InputManager{}
	if headless {
		return im
	}
	if !force_evdev {
		mut fd := i32(-1)
		if tty_path != '' {
			fd = C.open(&char(tty_path.str), C.O_RDONLY | C.O_NONBLOCK | C.O_CLOEXEC, 0)
		} else if C.isatty(0) != 0 {
			fd = 0
		}
		if fd >= 0 && C.isatty(fd) != 0 {
			if C.tcgetattr(fd, &im.orig_termios) == 0 {
				mut raw := im.orig_termios
				C.cfmakeraw(&raw)
				if C.tcsetattr(fd, C.TCSANOW, &raw) == 0 {
					im.tty_fd = fd
					im.tty_saved = true
					flags := C.fcntl(fd, f_getfl, 0)
					if flags >= 0 {
						C.fcntl(fd, f_setfl, flags | C.O_NONBLOCK)
					}
					return im
				}
			}
			if fd > 0 {
				C.close(fd)
			}
		}
	}
	// Evdev fallback (or forced): open readable keyboard devices under /dev/input/event*.
	entries := os.ls('/dev/input') or { []string{} }
	for name in entries {
		if !name.starts_with('event') {
			continue
		}
		path := '/dev/input/' + name
		fd := C.open(&char(path.str), C.O_RDONLY | C.O_NONBLOCK | C.O_CLOEXEC, 0)
		if fd >= 0 {
			if is_evdev_keyboard(fd) {
				im.evdev_fds << fd
			} else {
				C.close(fd)
			}
		}
	}
	return im
}

pub fn (im &InputManager) poll_fds() []i32 {
	mut fds := []i32{}
	if im.tty_fd >= 0 {
		fds << im.tty_fd
	}
	for fd in im.evdev_fds {
		fds << fd
	}
	return fds
}

pub fn (mut im InputManager) read_actions(fd i32, app_cursor bool) []InputAction {
	im.app_cursor = app_cursor
	mut out := []InputAction{}
	if fd == im.tty_fd && fd >= 0 {
		mut buf := []u8{len: 256}
		for {
			n := C.read(fd, buf.data, uint(buf.len))
			if n <= 0 {
				break
			}
			chunk := buf[..int(n)].clone()
			// Support Shift+PgUp (\x1b[5;2~) / Shift+PgDn (\x1b[6;2~) on tty.
			s := chunk.bytestr()
			if s == '\x1b[5;2~' {
				out << InputAction{
					kind: .scroll_up
				}
			} else if s == '\x1b[6;2~' {
				out << InputAction{
					kind: .scroll_down
				}
			} else {
				out << InputAction{
					kind: .bytes
					data: chunk
				}
			}
		}
		return out
	}
	// Evdev input_event stream.
	mut ev := EvdevInputEvent{}
	ev_size := sizeof(EvdevInputEvent)
	for {
		n := C.read(fd, voidptr(&ev), uint(ev_size))
		if n != int(ev_size) {
			break
		}
		if ev.typ != ev_key {
			continue
		}
		act := im.handle_evdev_key(ev.code, ev.value)
		if act.kind != .none {
			out << act
		}
	}
	return out
}

fn (mut im InputManager) handle_evdev_key(code u16, value i32) InputAction {
	pressed := value != 0
	match code {
		42 { im.shift_l = pressed; return InputAction{} } // KEY_LEFTSHIFT
		54 { im.shift_r = pressed; return InputAction{} } // KEY_RIGHTSHIFT
		29 { im.ctrl_l = pressed; return InputAction{} } // KEY_LEFTCTRL
		97 { im.ctrl_r = pressed; return InputAction{} } // KEY_RIGHTCTRL
		56 { im.alt_l = pressed; return InputAction{} } // KEY_LEFTALT
		100 { im.alt_r = pressed; return InputAction{} } // KEY_RIGHTALT
		58 {
			if value == 1 {
				im.caps_lock = !im.caps_lock
			}
			return InputAction{}
		}
		else {}
	}
	if !pressed {
		return InputAction{}
	}
	shift := im.shift_l || im.shift_r
	ctrl := im.ctrl_l || im.ctrl_r
	alt := im.alt_l || im.alt_r

	if ctrl && alt {
		if code == 14 { // KEY_BACKSPACE
			return InputAction{ kind: .quit }
		}
		if code >= 59 && code <= 64 { // F1..F6
			return InputAction{ kind: .vt_switch, vt: int(code - 59 + 1) }
		}
	}
	if shift && code == 104 { // Shift+PgUp
		return InputAction{ kind: .scroll_up }
	}
	if shift && code == 109 { // Shift+PgDn
		return InputAction{ kind: .scroll_down }
	}

	seq := im.translate_key(code, shift, ctrl, alt)
	if seq.len > 0 {
		return InputAction{
			kind: .bytes
			data: seq
		}
	}
	return InputAction{}
}

fn (im &InputManager) translate_key(code u16, shift bool, ctrl bool, alt bool) []u8 {
	// Special / navigation keys.
	special := match code {
		1 { '\x1b' } // ESC
		14 { '\x7f' } // Backspace
		15 { '\t' } // Tab
		28, 96 { '\r' } // Enter / KPEnter
		102 { '\x1b[H' } // Home
		107 { '\x1b[F' } // End
		104 { '\x1b[5~' } // PageUp
		109 { '\x1b[6~' } // PageDown
		110 { '\x1b[2~' } // Insert
		111 { '\x1b[3~' } // Delete
		103 { if im.app_cursor { '\x1bOA' } else { '\x1b[A' } } // Up
		108 { if im.app_cursor { '\x1bOB' } else { '\x1b[B' } } // Down
		106 { if im.app_cursor { '\x1bOC' } else { '\x1b[C' } } // Right
		105 { if im.app_cursor { '\x1bOD' } else { '\x1b[D' } } // Left
		59 { '\x1bOP' } // F1
		60 { '\x1bOQ' } // F2
		61 { '\x1bOR' } // F3
		62 { '\x1bOS' } // F4
		63 { '\x1b[15~' } // F5
		64 { '\x1b[17~' } // F6
		65 { '\x1b[18~' } // F7
		66 { '\x1b[19~' } // F8
		67 { '\x1b[20~' } // F9
		68 { '\x1b[21~' } // F10
		87 { '\x1b[23~' } // F11
		88 { '\x1b[24~' } // F12
		else { '' }
	}
	if special != '' {
		return special.bytes()
	}

	mut ch := keycode_to_ascii(code, shift, im.caps_lock)
	if ch == 0 {
		return []u8{}
	}
	if ctrl {
		if ch >= `a` && ch <= `z` {
			ch = ch - `a` + 1
		} else if ch >= `A` && ch <= `Z` {
			ch = ch - `A` + 1
		} else if ch == ` ` || ch == `@` {
			ch = 0
		} else if ch == `[` {
			ch = 0x1b
		} else if ch == `\\` {
			ch = 0x1c
		} else if ch == `]` {
			ch = 0x1d
		} else if ch == `^` {
			ch = 0x1e
		} else if ch == `_` {
			ch = 0x1f
		}
	}
	if alt {
		return [u8(0x1b), ch]
	}
	return [ch]
}

fn keycode_to_ascii(code u16, shift bool, caps bool) u8 {
	// Letters
	letter := match code {
		16 { `q` } 17 { `w` } 18 { `e` } 19 { `r` } 20 { `t` }
		21 { `y` } 22 { `u` } 23 { `i` } 24 { `o` } 25 { `p` }
		30 { `a` } 31 { `s` } 32 { `d` } 33 { `f` } 34 { `g` }
		35 { `h` } 36 { `j` } 37 { `k` } 38 { `l` }
		44 { `z` } 45 { `x` } 46 { `c` } 47 { `v` } 48 { `b` }
		49 { `n` } 50 { `m` }
		else { u8(0) }
	}
	if letter != 0 {
		upper := shift != caps
		return if upper { letter - `a` + `A` } else { letter }
	}
	// Digits & punctuation (US QWERTY)
	if !shift {
		return match code {
			2 { `1` } 3 { `2` } 4 { `3` } 5 { `4` } 6 { `5` }
			7 { `6` } 8 { `7` } 9 { `8` } 10 { `9` } 11 { `0` }
			12 { `-` } 13 { `=` } 26 { `[` } 27 { `]` } 39 { `;` }
			40 { `'` } 41 { `\`` } 43 { `\\` } 51 { `,` } 52 { `.` }
			53 { `/` } 57 { ` ` }
			else { u8(0) }
		}
	}
	return match code {
		2 { `!` } 3 { `@` } 4 { `#` } 5 { `$` } 6 { `%` }
		7 { `^` } 8 { `&` } 9 { `*` } 10 { `(` } 11 { `)` }
		12 { `_` } 13 { `+` } 26 { `{` } 27 { `}` } 39 { `:` }
		40 { `"` } 41 { `~` } 43 { `|` } 51 { `<` } 52 { `>` }
		53 { `?` } 57 { ` ` }
		else { u8(0) }
	}
}

pub fn switch_vt(vt int) {
	if vt < 1 || vt > 63 {
		return
	}
	fd := C.open(c'/dev/tty0', C.O_RDWR | C.O_CLOEXEC, 0)
	if fd >= 0 {
		C.ioctl(fd, vt_activate, voidptr(uint(vt)))
		C.close(fd)
	}
}

pub fn (mut im InputManager) destroy() {
	if im.tty_saved && im.tty_fd >= 0 {
		C.tcsetattr(im.tty_fd, C.TCSANOW, &im.orig_termios)
		im.tty_saved = false
	}
	if im.tty_fd > 0 {
		C.close(im.tty_fd)
	}
	im.tty_fd = -1
	for fd in im.evdev_fds {
		if fd >= 0 {
			C.close(fd)
		}
	}
	im.evdev_fds.clear()
}

module main

import os
import time

#include <signal.h>
#include <poll.h>
#include <unistd.h>
#include "@VMODROOT/cmd/mvcon/sig_helper.h"

struct C.pollfd {
pub mut:
	fd      i32
	events  i16
	revents i16
}

fn C.poll(fds &C.pollfd, nfds u64, timeout i32) i32
fn C.pipe(pipefd &i32) i32
fn C.signal(sig i32, handler voidptr) voidptr
fn C.mvcon_set_sig_pipe(fd i32)
fn C.mvcon_on_signal(sig i32)

const poll_in = i16(0x0001)
const poll_hup = i16(0x0010)
const poll_err = i16(0x0008)

struct CliConfig {
mut:
	font_path      string
	bold_font_path string
	font_size      f64
	kms_device     string
	tty_path       string
	force_evdev    bool
	headless       bool
	width          int = 1280
	height         int = 800
	dump_path      string
	duration_s     f64
	cmd_args       []string
}

fn parse_size(s string) !(int, int) {
	parts := s.split('x')
	if parts.len != 2 {
		return error('invalid --size `${s}`, expected WxH')
	}
	w := parts[0].int()
	h := parts[1].int()
	if w <= 0 || h <= 0 || w > 8192 || h > 8192 {
		return error('invalid --size dimensions `${s}`')
	}
	return w, h
}

fn parse_cli(args []string) !CliConfig {
	mut cfg := CliConfig{}
	mut i := 1
	for i < args.len {
		a := args[i]
		if a == '--' {
			cfg.cmd_args = args[i + 1..].clone()
			break
		}
		match a {
			'--font' {
				i++
				if i >= args.len { return error('missing value for --font') }
				cfg.font_path = args[i]
			}
			'--bold-font' {
				i++
				if i >= args.len { return error('missing value for --bold-font') }
				cfg.bold_font_path = args[i]
			}
			'--font-size' {
				i++
				if i >= args.len { return error('missing value for --font-size') }
				cfg.font_size = args[i].f64()
			}
			'--kms-device' {
				i++
				if i >= args.len { return error('missing value for --kms-device') }
				cfg.kms_device = args[i]
			}
			'--tty' {
				i++
				if i >= args.len { return error('missing value for --tty') }
				cfg.tty_path = args[i]
			}
			'--evdev' {
				cfg.force_evdev = true
			}
			'--headless' {
				cfg.headless = true
			}
			'--size' {
				i++
				if i >= args.len { return error('missing value for --size') }
				w, h := parse_size(args[i])!
				cfg.width = w
				cfg.height = h
			}
			'--dump' {
				i++
				if i >= args.len { return error('missing value for --dump') }
				cfg.dump_path = args[i]
			}
			'--duration', '--demo' {
				i++
				if i >= args.len { return error('missing value for ${a}') }
				cfg.duration_s = args[i].f64()
			}
			'--help', '-h' {
				println('mvcon - pure-V Gen9 OpenGL + KMS terminal console')
				println('usage: mvcon [options] [-- cmd [args...]]')
				println('  --headless           render into an EGL pbuffer (no KMS takeover)')
				println('  --size WxH           pbuffer size for --headless (default 1280x800)')
				println('  --dump PATH          write final framebuffer to P6 PPM (headless)')
				println('  --duration SECS      exit after SECS seconds (also --demo SECS)')
				println('  --font PATH          primary monospace TTF/OTF font')
				println('  --bold-font PATH     bold monospace TTF/OTF font')
				println('  --font-size PX       em height in pixels (auto-scaled by default)')
				println('  --kms-device PATH    DRM KMS device (default /dev/dri/card0)')
				println('  --tty PATH           read raw input from tty device')
				println('  --evdev              read keyboard input from /dev/input/event*')
				exit(0)
			}
			else {
				return error('unknown argument `${a}` (use -- before command)')
			}
		}
		i++
	}
	return cfg
}

fn run() ! {
	cfg := parse_cli(os.args)!

	mut pipes := [2]i32{}
	if C.pipe(&pipes[0]) != 0 {
		return error('pipe failed')
	}
	sig_r := pipes[0]
	sig_w := pipes[1]
	C.mvcon_set_sig_pipe(sig_w)
	C.fcntl(sig_r, f_setfl, C.fcntl(sig_r, f_getfl, 0) | C.O_NONBLOCK)
	C.fcntl(sig_w, f_setfl, C.fcntl(sig_w, f_getfl, 0) | C.O_NONBLOCK)
	defer {
		C.mvcon_set_sig_pipe(-1)
		C.close(sig_r)
		C.close(sig_w)
	}
	C.signal(C.SIGINT, voidptr(C.mvcon_on_signal))
	C.signal(C.SIGTERM, voidptr(C.mvcon_on_signal))
	C.signal(C.SIGHUP, voidptr(C.mvcon_on_signal))
	C.signal(C.SIGCHLD, voidptr(C.mvcon_on_signal))

	mut ren := new_renderer(cfg.headless, cfg.width, cfg.height, cfg.kms_device)!
	defer {
		ren.destroy()
	}

	def_reg, def_bold, def_fb := find_default_fonts()
	reg_font := if cfg.font_path != '' { cfg.font_path } else { def_reg }
	bold_font := if cfg.bold_font_path != '' { cfg.bold_font_path } else { def_bold }
	em_px := if cfg.font_size > 0 {
		cfg.font_size
	} else if ren.width >= 2000 {
		28.0
	} else {
		18.0
	}
	mut atlas := new_glyph_atlas(reg_font, bold_font, def_fb, em_px)!
	defer {
		atlas.destroy()
	}

	pad_x := 8
	pad_y := 8
	mut cols := (ren.width - pad_x * 2) / atlas.cell_w
	mut rows := (ren.height - pad_y * 2) / atlas.cell_h
	if cols < 10 { cols = 10 }
	if rows < 4 { rows = 4 }

	mut term := new_terminal(cols, rows)
	mut pty := spawn_pty(cfg.cmd_args, cols, rows, ren.width, ren.height)!
	defer {
		pty.close()
	}
	mut input := new_input_manager(cfg.tty_path, cfg.force_evdev, cfg.headless)
	defer {
		input.destroy()
	}

	ren.render_frame(term, mut atlas, pad_x, pad_y)
	term.dirty = false

	start_ms := time.ticks()
	deadline_ms := if cfg.duration_s > 0 { start_ms + i64(cfg.duration_s * 1000.0) } else { i64(0) }
	mut pty_buf := []u8{len: 16384}
	mut sig_buf := []u8{len: 64}
	mut in_fds := []i32{cap: 8}
	mut pfds := []C.pollfd{cap: 16}
	mut running := true
	mut child_done := false
	mut child_drain_deadline := i64(0)

	for running {
		now_ms := time.ticks()
		if deadline_ms > 0 && now_ms >= deadline_ms {
			break
		}
		if child_done && now_ms >= child_drain_deadline {
			break
		}
		mut timeout_ms := i32(50)
		if deadline_ms > 0 {
			rem := deadline_ms - now_ms
			if rem < i64(timeout_ms) {
				timeout_ms = i32(if rem < 1 { 1 } else { rem })
			}
		}

		input.fill_poll_fds(mut in_fds)
		pfds.clear()
		pfds << C.pollfd{ fd: sig_r, events: poll_in }
		if pty.master_fd >= 0 {
			pfds << C.pollfd{ fd: pty.master_fd, events: poll_in }
		}
		for fd in in_fds {
			pfds << C.pollfd{ fd: fd, events: poll_in }
		}

		rc := C.poll(pfds.data, u64(pfds.len), timeout_ms)
		if rc > 0 {
			// Signal pipe.
			if (pfds[0].revents & poll_in) != 0 {
				for C.read(sig_r, sig_buf.data, uint(sig_buf.len)) > 0 {
				}
				exited, _ := pty.child_exited()
				if exited && !child_done {
					child_done = true
					child_drain_deadline = time.ticks() + 100
				}
				// SIGINT/SIGTERM/SIGHUP exit unless child exited normally.
				if !exited {
					running = false
				}
			}
			// PTY master read.
			mut idx := 1
			if pty.master_fd >= 0 {
				rev := pfds[idx].revents
				if (rev & poll_in) != 0 {
					for {
						n := pty.read(mut pty_buf)
						if n <= 0 {
							break
						}
						term.feed(pty_buf[..n])
					}
					replies := term.take_replies()
					if replies.len > 0 {
						pty.write_all(replies)
					}
				}
				if (rev & (poll_hup | poll_err)) != 0 {
					child_done = true
					child_drain_deadline = time.ticks()
				}
				idx++
			}
			// Input FDs.
			for fd in in_fds {
				if idx < pfds.len && (pfds[idx].revents & poll_in) != 0 {
					actions := input.read_actions(fd, term.app_cursor)
					for act in actions {
						match act.kind {
							.bytes { pty.write_all(act.data) }
							.scroll_up { term.scroll_view(5) }
							.scroll_down { term.scroll_view(-5) }
							.vt_switch { switch_vt(act.vt) }
							.quit { running = false }
							.none {}
						}
					}
				}
				idx++
			}
		}

		// Also check child status periodically.
		if !child_done {
			exited, _ := pty.child_exited()
			if exited {
				child_done = true
				child_drain_deadline = time.ticks() + 100
			}
		}

		if term.dirty {
			ren.render_frame(term, mut atlas, pad_x, pad_y)
			term.dirty = false
		}
	}

	// Final drain & render before dump.
	for {
		n := pty.read(mut pty_buf)
		if n <= 0 {
			break
		}
		term.feed(pty_buf[..n])
	}
	if term.dirty {
		ren.render_frame(term, mut atlas, pad_x, pad_y)
		term.dirty = false
	}
	if cfg.dump_path != '' && cfg.headless {
		ren.dump_ppm(cfg.dump_path)!
		println('mvcon: wrote ${cfg.dump_path} (${ren.width}x${ren.height}, ${cols}x${rows} cells)')
	}
}

fn main() {
	run() or {
		eprintln('mvcon: ${err}')
		exit(1)
	}
}

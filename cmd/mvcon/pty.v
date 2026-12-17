module main

import os

#include <fcntl.h>
#include <stdlib.h>
#include <unistd.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <termios.h>

struct C.winsize {
pub mut:
	ws_row    u16
	ws_col    u16
	ws_xpixel u16
	ws_ypixel u16
}

fn C.posix_openpt(flags i32) i32
fn C.grantpt(fd i32) i32
fn C.unlockpt(fd i32) i32
fn C.ptsname(fd i32) &char
fn C.setsid() i32
fn C.fork() i32
fn C.execvp(file &char, argv &&char) i32
fn C.waitpid(pid i32, status &i32, options i32) i32
fn C.setenv(name &char, value &char, overwrite i32) i32
fn C.ioctl(fd i32, request u64, arg voidptr) i32
fn C.fcntl(fd i32, cmd i32, arg i32) i32

const tiocsctty = u64(0x540e)
const tiocswinsz = u64(0x5414)
const f_getfl = i32(3)
const f_setfl = i32(4)

@[heap]
pub struct PtySession {
pub mut:
	master_fd i32 = -1
	child_pid i32 = -1
}

fn default_shell() string {
	sh := os.getenv('SHELL')
	if sh != '' && os.is_executable(sh) {
		return sh
	}
	for c in ['/bin/bash', '/bin/sh'] {
		if os.is_executable(c) {
			return c
		}
	}
	return '/bin/sh'
}

pub fn spawn_pty(cmd_args []string, cols int, rows int, px_w int, px_h int) !&PtySession {
	master := C.posix_openpt(C.O_RDWR | C.O_NOCTTY | C.O_CLOEXEC)
	if master < 0 {
		return error('pty: posix_openpt failed (errno ${int(C.errno)})')
	}
	if C.grantpt(master) != 0 || C.unlockpt(master) != 0 {
		C.close(master)
		return error('pty: grantpt/unlockpt failed (errno ${int(C.errno)})')
	}
	slave_name_ptr := C.ptsname(master)
	if slave_name_ptr == unsafe { nil } {
		C.close(master)
		return error('pty: ptsname failed')
	}
	slave_name := unsafe { cstring_to_vstring(slave_name_ptr) }

	mut ws := C.winsize{
		ws_row:    u16(rows)
		ws_col:    u16(cols)
		ws_xpixel: u16(px_w)
		ws_ypixel: u16(px_h)
	}
	C.ioctl(master, tiocswinsz, voidptr(&ws))

	mut argv_strs := if cmd_args.len > 0 { cmd_args.clone() } else { [default_shell()] }
	mut argv_ptrs := []&char{cap: argv_strs.len + 1}
	for i in 0 .. argv_strs.len {
		argv_ptrs << &char(argv_strs[i].str)
	}
	argv_ptrs << unsafe { &char(nil) }

	pid := C.fork()
	if pid < 0 {
		C.close(master)
		return error('pty: fork failed (errno ${int(C.errno)})')
	}
	if pid == 0 {
		C.close(master)
		C.setsid()
		slave := C.open(&char(slave_name.str), C.O_RDWR, 0)
		if slave < 0 {
			C._exit(126)
		}
		C.ioctl(slave, tiocsctty, unsafe { nil })
		C.ioctl(slave, tiocswinsz, voidptr(&ws))
		C.dup2(slave, 0)
		C.dup2(slave, 1)
		C.dup2(slave, 2)
		if slave > 2 {
			C.close(slave)
		}
		C.setenv(c'TERM', c'xterm-256color', 1)
		C.setenv(c'COLORTERM', c'truecolor', 1)
		C.execvp(argv_ptrs[0], argv_ptrs.data)
		C._exit(127)
	}

	flags := C.fcntl(master, f_getfl, 0)
	if flags >= 0 {
		C.fcntl(master, f_setfl, flags | C.O_NONBLOCK)
	}
	return &PtySession{
		master_fd: master
		child_pid: pid
	}
}

pub fn (p &PtySession) set_winsize(cols int, rows int, px_w int, px_h int) {
	if p.master_fd < 0 {
		return
	}
	mut ws := C.winsize{
		ws_row:    u16(rows)
		ws_col:    u16(cols)
		ws_xpixel: u16(px_w)
		ws_ypixel: u16(px_h)
	}
	C.ioctl(p.master_fd, tiocswinsz, voidptr(&ws))
}

pub fn (p &PtySession) read(mut buf []u8) int {
	if p.master_fd < 0 || buf.len == 0 {
		return -1
	}
	n := C.read(p.master_fd, buf.data, uint(buf.len))
	return int(n)
}

pub fn (p &PtySession) write_all(data []u8) {
	if p.master_fd < 0 || data.len == 0 {
		return
	}
	mut off := 0
	for off < data.len {
		n := C.write(p.master_fd, unsafe { &u8(data.data) + off }, uint(data.len - off))
		if n > 0 {
			off += int(n)
		} else {
			break
		}
	}
}

pub fn (p &PtySession) child_exited() (bool, int) {
	if p.child_pid <= 0 {
		return true, 0
	}
	mut status := i32(0)
	rc := C.waitpid(p.child_pid, &status, C.WNOHANG)
	if rc == p.child_pid {
		if (status & 0x7f) == 0 {
			return true, int((status >> 8) & 0xff)
		}
		return true, 128 + int(status & 0x7f)
	}
	return false, 0
}

pub fn (mut p PtySession) close() {
	if p.master_fd >= 0 {
		C.close(p.master_fd)
		p.master_fd = -1
	}
	if p.child_pid > 0 {
		mut status := i32(0)
		C.waitpid(p.child_pid, &status, C.WNOHANG)
	}
}

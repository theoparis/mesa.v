V ?= v
REMOTE ?= theo@192.168.2.233
BUILD ?= build
LIBDIR := $(BUILD)/lib
VFLAGS ?= -enable-globals

LIB_SRC := $(wildcard drm/*.v intel/gen9/*.v gl/*.v)
PROBE_SRC := $(wildcard cmd/mvprobe/*.v) $(LIB_SRC)
GLTEST_SRC := $(wildcard cmd/mvgltest/*.v) $(LIB_SRC)
TRIANGLE_SRC := $(wildcard cmd/mvtriangle/*.v) $(LIB_SRC)
TEXTEST_SRC := $(wildcard cmd/mvtextest/*.v) $(LIB_SRC)
DISPLAY_SRC := $(wildcard cmd/mvdisplay/*.v)
CON_SRC := $(wildcard cmd/mvcon/*.v) $(LIB_SRC)
DURATION ?= 10

.PHONY: all lib probe gltest triangle textest display con remote-probe remote-gl remote-triangle remote-textest remote-display remote-con-headless remote-con-demo remote-test clean

all: probe gltest triangle textest display con

lib: $(LIBDIR)/libmesa_v.so.0

$(LIBDIR)/libmesa_v.so.0: $(LIB_SRC) gl/gl_teximage_shim.c gl/exports.map
	@mkdir -p $(LIBDIR)
	$(CC) -fPIC -O2 -c gl/gl_teximage_shim.c -o $(BUILD)/gl_teximage_shim.o
	$(V) $(VFLAGS) -shared -o $(LIBDIR)/libmesa_v.so gl -ldflags '$(CURDIR)/$(BUILD)/gl_teximage_shim.o -Wl,-soname,libmesa_v.so.0 -Wl,--version-script,$(CURDIR)/gl/exports.map'
	mv $(LIBDIR)/libmesa_v.so $(LIBDIR)/libmesa_v.so.0
	ln -sf libmesa_v.so.0 $(LIBDIR)/libGL.so.1
	ln -sf libGL.so.1 $(LIBDIR)/libGL.so
	ln -sf libmesa_v.so.0 $(LIBDIR)/libEGL.so.1
	ln -sf libEGL.so.1 $(LIBDIR)/libEGL.so

probe: $(BUILD)/mvprobe

$(BUILD)/mvprobe: $(PROBE_SRC)
	@mkdir -p $(BUILD)
	$(V) -o $@ cmd/mvprobe

display: $(BUILD)/mvdisplay

$(BUILD)/mvdisplay: $(DISPLAY_SRC)
	@mkdir -p $(BUILD)
	$(V) -o $@ cmd/mvdisplay

triangle: $(BUILD)/mvtriangle

$(BUILD)/mvtriangle: $(TRIANGLE_SRC) $(LIBDIR)/libmesa_v.so.0
	@mkdir -p $(BUILD)
	$(V) -o $@ cmd/mvtriangle -ldflags "-L$(CURDIR)/$(LIBDIR)"

gltest: $(BUILD)/mvgltest

$(BUILD)/mvgltest: $(GLTEST_SRC) $(LIBDIR)/libmesa_v.so.0
	@mkdir -p $(BUILD)
	$(V) -o $@ cmd/mvgltest -ldflags "-L$(CURDIR)/$(LIBDIR)"

textest: $(BUILD)/mvtextest

$(BUILD)/mvtextest: $(TEXTEST_SRC) $(LIBDIR)/libmesa_v.so.0
	@mkdir -p $(BUILD)
	$(V) -o $@ cmd/mvtextest -ldflags "-L$(CURDIR)/$(LIBDIR)"

con: $(BUILD)/mvcon

$(BUILD)/mvcon: $(CON_SRC) $(LIBDIR)/libmesa_v.so.0
	@mkdir -p $(BUILD)
	$(V) -o $@ cmd/mvcon -ldflags "-L$(CURDIR)/$(LIBDIR)"

remote-probe: $(BUILD)/mvprobe
	scp -q $(BUILD)/mvprobe $(REMOTE):/tmp/mvprobe
	ssh $(REMOTE) 'chmod +x /tmp/mvprobe && /tmp/mvprobe'

remote-gl: $(BUILD)/mvgltest $(LIBDIR)/libmesa_v.so.0
	tar -C $(BUILD) -czf $(BUILD)/mesav-run.tgz lib mvgltest
	scp -q $(BUILD)/mesav-run.tgz $(REMOTE):/tmp/mesav-run.tgz
	ssh $(REMOTE) 'rm -rf /tmp/mesav && mkdir -p /tmp/mesav && \
		tar -C /tmp/mesav -xzf /tmp/mesav-run.tgz && cd /tmp/mesav && \
		LD_LIBRARY_PATH=/tmp/mesav/lib ./mvgltest'

remote-triangle: $(BUILD)/mvtriangle $(LIBDIR)/libmesa_v.so.0
	tar -C $(BUILD) -czf $(BUILD)/mesav-triangle.tgz lib mvtriangle
	scp -q $(BUILD)/mesav-triangle.tgz $(REMOTE):/tmp/mesav-triangle.tgz
	ssh $(REMOTE) 'rm -rf /tmp/mesav-triangle && mkdir -p /tmp/mesav-triangle && \
		tar -C /tmp/mesav-triangle -xzf /tmp/mesav-triangle.tgz && cd /tmp/mesav-triangle && \
		LD_LIBRARY_PATH=/tmp/mesav-triangle/lib ./mvtriangle'
	scp -q $(REMOTE):/tmp/mvtriangle.ppm $(BUILD)/mvtriangle.ppm

remote-textest: $(BUILD)/mvtextest $(LIBDIR)/libmesa_v.so.0
	tar -C $(BUILD) -czf $(BUILD)/mesav-textest.tgz lib mvtextest
	scp -q $(BUILD)/mesav-textest.tgz $(REMOTE):/tmp/mesav-textest.tgz
	ssh $(REMOTE) 'rm -rf /tmp/mesav-textest && mkdir -p /tmp/mesav-textest && \
		tar -C /tmp/mesav-textest -xzf /tmp/mesav-textest.tgz && cd /tmp/mesav-textest && \
		LD_LIBRARY_PATH=/tmp/mesav-textest/lib ./mvtextest'
	scp -q $(REMOTE):/tmp/mvtextest.ppm $(BUILD)/mvtextest.ppm

# Temporary KMS modeset; restores the previous display on normal exit or SIGINT/SIGTERM.
remote-display: $(BUILD)/mvtriangle $(BUILD)/mvdisplay $(LIBDIR)/libmesa_v.so.0
	tar -C $(BUILD) -czf $(BUILD)/mesav-display.tgz lib mvtriangle mvdisplay
	scp -q $(BUILD)/mesav-display.tgz $(REMOTE):/tmp/mesav-display.tgz
	ssh $(REMOTE) 'mkdir -p /tmp/mesav-display && \
		tar -C /tmp/mesav-display -xzf /tmp/mesav-display.tgz && cd /tmp/mesav-display && \
		LD_LIBRARY_PATH=/tmp/mesav-display/lib ./mvtriangle && \
		./mvdisplay /tmp/mvtriangle.ppm $(DURATION)'

remote-con-headless: $(BUILD)/mvcon $(LIBDIR)/libmesa_v.so.0
	tar -C $(BUILD) -czf $(BUILD)/mesav-con.tgz lib mvcon
	scp -q $(BUILD)/mesav-con.tgz $(REMOTE):/tmp/mesav-con.tgz
	ssh $(REMOTE) 'rm -rf /tmp/mesav-con && mkdir -p /tmp/mesav-con && \
		tar -C /tmp/mesav-con -xzf /tmp/mesav-con.tgz && cd /tmp/mesav-con && \
		LD_LIBRARY_PATH=/tmp/mesav-con/lib ./mvcon --headless --size 1280x800 --duration 1.5 --dump /tmp/mvcon.ppm -- /bin/bash -lc '\''uname -a; printf "\033[1;32m[OK]\033[0m \033[38;2;255;140;0mTrueColor\033[0m \033[44;37m ANSI \033[0m UTF-8: λ→∞ ┌─┐│└─┘\n"; ls --color=always /'\'''
	scp -q $(REMOTE):/tmp/mvcon.ppm $(BUILD)/mvcon.ppm

remote-con-demo: $(BUILD)/mvcon $(LIBDIR)/libmesa_v.so.0
	tar -C $(BUILD) -czf $(BUILD)/mesav-con.tgz lib mvcon
	scp -q $(BUILD)/mesav-con.tgz $(REMOTE):/tmp/mesav-con.tgz
	ssh $(REMOTE) 'rm -rf /tmp/mesav-con && mkdir -p /tmp/mesav-con && \
		tar -C /tmp/mesav-con -xzf /tmp/mesav-con.tgz && cd /tmp/mesav-con && \
		LD_LIBRARY_PATH=/tmp/mesav-con/lib ./mvcon --demo $(DURATION) -- /bin/bash -lc '\''uname -a; printf "\033[1;32m[mesa-v KMS]\033[0m Pure-V Gen9 Iris + vlib/text\n"; top -b -n1 | head -n 15'\'''

remote-test: remote-probe remote-gl remote-triangle remote-textest

clean:
	rm -rf $(BUILD)

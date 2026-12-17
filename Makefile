V ?= v
REMOTE ?= theo@192.168.2.233
BUILD ?= build
LIBDIR := $(BUILD)/lib
VFLAGS ?= -enable-globals

LIB_SRC := $(wildcard drm/*.v intel/gen9/*.v gl/*.v)
PROBE_SRC := $(wildcard cmd/mvprobe/*.v) $(LIB_SRC)
GLTEST_SRC := $(wildcard cmd/mvgltest/*.v) $(LIB_SRC)
TRIANGLE_SRC := $(wildcard cmd/mvtriangle/*.v) $(LIB_SRC)
DISPLAY_SRC := $(wildcard cmd/mvdisplay/*.v)
DURATION ?= 10

.PHONY: all lib probe gltest triangle display remote-probe remote-gl remote-triangle remote-display remote-test clean

all: probe gltest triangle display

lib: $(LIBDIR)/libmesa_v.so.0

$(LIBDIR)/libmesa_v.so.0: $(LIB_SRC)
	@mkdir -p $(LIBDIR)
	$(V) $(VFLAGS) -shared -o $(LIBDIR)/libmesa_v.so gl -ldflags '-Wl,-soname,libmesa_v.so.0'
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

# Temporary KMS modeset; restores the previous display on normal exit or SIGINT/SIGTERM.
remote-display: $(BUILD)/mvtriangle $(BUILD)/mvdisplay $(LIBDIR)/libmesa_v.so.0
	tar -C $(BUILD) -czf $(BUILD)/mesav-display.tgz lib mvtriangle mvdisplay
	scp -q $(BUILD)/mesav-display.tgz $(REMOTE):/tmp/mesav-display.tgz
	ssh $(REMOTE) 'mkdir -p /tmp/mesav-display && \
		tar -C /tmp/mesav-display -xzf /tmp/mesav-display.tgz && cd /tmp/mesav-display && \
		LD_LIBRARY_PATH=/tmp/mesav-display/lib ./mvtriangle && \
		./mvdisplay /tmp/mvtriangle.ppm $(DURATION)'

remote-test: remote-probe remote-gl remote-triangle

clean:
	rm -rf $(BUILD)

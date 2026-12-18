V ?= v
CC = clang
BUILD ?= build
LIBDIR := $(BUILD)/lib
PREFIX ?= /usr/local
INSTALL_LIBDIR ?= lib
INSTALL_INCDIR ?= include
DESTDIR ?=
VERSION := $(shell sed -n "s/.*version: '\([^']*\)'.*/\1/p" v.mod)
DESCRIPTION := $(shell sed -n "s/.*description: '\([^']*\)'.*/\1/p" v.mod)
PC := $(BUILD)/gl.pc $(BUILD)/egl.pc $(BUILD)/gbm.pc
VBACKEND ?= c
VFLAGS ?= -cc $(CC) -b $(VBACKEND) -enable-globals -gc none -ownership -d no_segfault_handler

ifeq ($(PROD), 1)
	VFLAGS += -prod
else
	VFLAGS += -cg
endif

LIB_SRC := $(wildcard drm/*.v intel/gen9/*.v gl/*.v)
GBM_SRC := $(wildcard gbm/*.v)
PROBE_SRC := $(wildcard cmd/mvprobe/*.v) $(LIB_SRC)
GLTEST_SRC := $(wildcard cmd/mvgltest/*.v) $(LIB_SRC)
TRIANGLE_SRC := $(wildcard cmd/mvtriangle/*.v) $(LIB_SRC)
TEXTEST_SRC := $(wildcard cmd/mvtextest/*.v) $(LIB_SRC)
DISPLAY_SRC := $(wildcard cmd/mvdisplay/*.v)
CON_SRC := $(wildcard cmd/mvcon/*.v) $(LIB_SRC)
DURATION ?= 10

.PHONY: all lib gbm probe gltest triangle textest display con clean install gl.pc egl.pc gbm.pc

all: probe gltest triangle textest display con

lib: $(LIBDIR)/libmesa_v.so.0 gbm $(LIBDIR)/libEGL_mesa-v.so.0

gbm: $(LIBDIR)/libgbm.so.1

$(LIBDIR)/libEGL_mesa-v.so.0: gl/egl_icd.c $(LIBDIR)/libmesa_v.so.0
	@mkdir -p $(LIBDIR)
	$(CC) -shared -fPIC -O2 -I$(CURDIR)/gl/include -I$(CURDIR)/third_party/EGL-Registry/api -I$(CURDIR)/third_party/OpenGL-Registry/api gl/egl_icd.c -o $@ -ldl \
		-Wl,-soname,libEGL_mesa-v.so.0

$(LIBDIR)/libgbm.so.1: $(GBM_SRC) gbm/exports.map
	@mkdir -p $(LIBDIR)
	$(V) $(VFLAGS) -shared -o $(LIBDIR)/libgbm.so gbm -ldflags '-Wl,-soname,libgbm.so.1 -Wl,--version-script,$(CURDIR)/gbm/exports.map'
	mv $(LIBDIR)/libgbm.so $(LIBDIR)/libgbm.so.1
	ln -sf libgbm.so.1 $(LIBDIR)/libgbm.so

$(LIBDIR)/libmesa_v.so.0: $(LIB_SRC) gl/gl_teximage_shim.c gl/x11_present.c gl/x11_present.h gl/trace_gl.c gl/exports.map
	@mkdir -p $(LIBDIR)
	$(CC) -fPIC -O2 -c gl/gl_teximage_shim.c -o $(BUILD)/gl_teximage_shim.o
	$(V) -cflags -O2 $(VFLAGS) -shared -o $(LIBDIR)/libmesa_v.so gl -ldflags '$(CURDIR)/$(BUILD)/gl_teximage_shim.o -Wl,-soname,libmesa_v.so.0 -Wl,--version-script,$(CURDIR)/gl/exports.map'
	mv $(LIBDIR)/libmesa_v.so $(LIBDIR)/libmesa_v.so.0
	ln -sf libmesa_v.so.0 $(LIBDIR)/libGL.so.1
	ln -sf libGL.so.1 $(LIBDIR)/libGL.so
	ln -sf libmesa_v.so.0 $(LIBDIR)/libEGL.so.1
	ln -sf libEGL.so.1 $(LIBDIR)/libEGL.so

probe: $(BUILD)/mvprobe

$(BUILD)/mvprobe: $(PROBE_SRC)
	@mkdir -p $(BUILD)
	$(V) $(VFLAGS) -o $@ cmd/mvprobe

display: $(BUILD)/mvdisplay
$(BUILD)/mvdisplay: $(DISPLAY_SRC)
	@mkdir -p $(BUILD)
	$(V) $(VFLAGS) -o $@ cmd/mvdisplay

triangle: $(BUILD)/mvtriangle
$(BUILD)/mvtriangle: $(TRIANGLE_SRC) $(LIBDIR)/libmesa_v.so.0
	@mkdir -p $(BUILD)
	$(V) $(VFLAGS) -o $@ cmd/mvtriangle -ldflags "-L$(CURDIR)/$(LIBDIR)"

gltest: $(BUILD)/mvgltest
$(BUILD)/mvgltest: $(GLTEST_SRC) $(LIBDIR)/libmesa_v.so.0
	@mkdir -p $(BUILD)
	$(V) $(VFLAGS) -o $@ cmd/mvgltest -ldflags "-L$(CURDIR)/$(LIBDIR)"

textest: $(BUILD)/mvtextest
$(BUILD)/mvtextest: $(TEXTEST_SRC) $(LIBDIR)/libmesa_v.so.0
	@mkdir -p $(BUILD)
	$(V) $(VFLAGS) -o $@ cmd/mvtextest -ldflags "-L$(CURDIR)/$(LIBDIR)"

con: $(BUILD)/mvcon
$(BUILD)/mvcon: $(CON_SRC) $(LIBDIR)/libmesa_v.so.0
	@mkdir -p $(BUILD)
	$(V) $(VFLAGS) -o $@ cmd/mvcon -ldflags "-L$(CURDIR)/$(LIBDIR)"

KHRDIR := $(DESTDIR)$(PREFIX)/$(INSTALL_INCDIR)/KHR

# Only the shippable artifacts; the test tools (`all`) must never be able to
# block a driver install (e.g. when an upstream V change breaks one of them).
install: lib gbm
	$(MAKE) --no-print-directory gl.pc egl.pc gbm.pc
	install -d $(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR) $(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/pkgconfig \
		$(DESTDIR)$(PREFIX)/$(INSTALL_INCDIR)/GL $(DESTDIR)$(PREFIX)/$(INSTALL_INCDIR)/EGL $(KHRDIR)
	install -m 755 $(LIBDIR)/libmesa_v.so.0 $(LIBDIR)/libgbm.so.1 $(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/
	ln -sf libgbm.so.1 $(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/libgbm.so
	ln -sf libmesa_v.so.0 $(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/libGL.so.1
	ln -sf libGL.so.1 $(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/libGL.so
	ln -sf libmesa_v.so.0 $(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/libEGL.so.1
	ln -sf libEGL.so.1 $(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/libEGL.so
	install -m 644 $(PC) $(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/pkgconfig/
	install -d $(DESTDIR)$(PREFIX)/$(INSTALL_INCDIR)
	install -m 644 gbm/gbm.h $(DESTDIR)$(PREFIX)/$(INSTALL_INCDIR)/gbm.h
	install -d $(DESTDIR)$(PREFIX)/share/glvnd/egl_vendor.d
	install -m 644 gl/50_mesa-v.json $(DESTDIR)$(PREFIX)/share/glvnd/egl_vendor.d/
	install -m 755 $(LIBDIR)/libEGL_mesa-v.so.0 $(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/

gl.pc: $(BUILD)/gl.pc

$(BUILD)/gl.pc: gl/gl.pc.in FORCE
	@mkdir -p $(BUILD)
	sed -e "s|@PREFIX@|$(PREFIX)|g" -e "s|@LIBDIR@|$(INSTALL_LIBDIR)|g" -e "s|@INCDIR@|$(INSTALL_INCDIR)|g" \
		-e "s|@VERSION@|$(VERSION)|g" -e "s|@DESCRIPTION@|$(DESCRIPTION)|g" $< > $@

egl.pc: $(BUILD)/egl.pc
gbm.pc: $(BUILD)/gbm.pc

$(BUILD)/gbm.pc: gbm/gbm.pc.in FORCE
	@mkdir -p $(BUILD)
	sed -e "s|@PREFIX@|$(PREFIX)|g" -e "s|@LIBDIR@|$(INSTALL_LIBDIR)|g" -e "s|@INCDIR@|$(INSTALL_INCDIR)|g" \
		-e "s|@VERSION@|$(VERSION)|g" -e "s|@DESCRIPTION@|$(DESCRIPTION)|g" $< > $@

$(BUILD)/egl.pc: gl/egl.pc.in FORCE
	@mkdir -p $(BUILD)
	sed -e "s|@PREFIX@|$(PREFIX)|g" -e "s|@LIBDIR@|$(INSTALL_LIBDIR)|g" -e "s|@INCDIR@|$(INSTALL_INCDIR)|g" \
		-e "s|@VERSION@|$(VERSION)|g" -e "s|@DESCRIPTION@|$(DESCRIPTION)|g" $< > $@

FORCE:
.PHONY: FORCE


clean:
	rm -rf $(BUILD)

.PHONY: uninstall

uninstall:
	rm -rf $(KHRDIR) $(DESTDIR)$(PREFIX)/$(INSTALL_INCDIR)/GL $(DESTDIR)$(PREFIX)/$(INSTALL_INCDIR)/EGL
	rm -f $(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/libmesa_v.so.0 \
		$(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/libGL.so.1 \
		$(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/libGL.so \
		$(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/libEGL.so.1 \
		$(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/libEGL.so \
		$(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/pkgconfig/gl.pc \
		$(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/pkgconfig/egl.pc \
		$(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/pkgconfig/gbm.pc \
		$(DESTDIR)$(PREFIX)/$(INSTALL_INCDIR)/gbm.h \
		$(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/libgbm.so.1 \
		$(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/libgbm.so \
		$(DESTDIR)$(PREFIX)/$(INSTALL_LIBDIR)/libEGL_mesa-v.so.0 \
		$(DESTDIR)$(PREFIX)/share/glvnd/egl_vendor.d/50_mesa-v.json

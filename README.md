# mesa-v

Pure-V OpenGL driver stack for Intel Gen9 (Skylake / Iris Graphics 550) on
Linux. The target is a headless Gentoo laptop (`i915`, `/dev/dri/renderD128`)
where Mesa's LLVM/SPIR-V C++ compiler stack is too expensive to build.

This is an incremental bring-up, not a complete OpenGL implementation yet.
The current milestone connects to the kernel driver, submits GPU batches, and
implements a minimal EGL + OpenGL 1.0 clear/readback and GPU triangle path.

## Current state

- **Kernel transport (`drm/`)**: opens the i915 render node (or KMS primary node
  for zero-copy window surfaces), allocates GEM buffers, maps them, emits
  relocations, submits execbuffers, and presents via DRM KMS (`drmModeSetCrtc` /
  `drmModePageFlip`). `libdrm` / `libdrm_intel` are used for this transport
  only; command encoding and driver state are in V.
- **Gen9 command encoding (`intel/gen9/`)**: MI_STORE_DWORD_IMM,
  XY_COLOR_BLT, and a 3D render pipeline (STATE_BASE_ADDRESS, surface state,
  dynamic state with BLEND_STATE & SAMPLER_STATE, VS/PS EU kernels including
  hardware texture sampling via SFID_SAMPLER, vertex fetch, hardware scissor via
  3DSTATE_DRAWING_RECTANGLE, 3DPRIMITIVE), with 8-byte batch alignment required
  by i915.
- **OpenGL/EGL subset (`gl/`)**: EGL 1.4 pbuffer & zero-copy double-buffered
  KMS window surfaces (`eglCreateWindowSurface`, `eglSwapBuffers`), OpenGL
  context state, `glClear`, `glReadPixels`, viewport/3D scissor, hardware alpha
  blending (`GL_BLEND`, `glBlendFunc`), 2D textures (`GL_RGBA` & `GL_ALPHA`/R8,
  `glTexImage2D`, `glTexSubImage2D`), matrix stack (`glMatrixMode`,
  `glLoadIdentity`, `glOrtho`, `glPushMatrix`/`glPopMatrix`), `GL_TRIANGLES`,
  `GL_QUADS`, vertex arrays (`glDrawArrays`), `glGetString`, `glGetIntegerv`,
  `glGetError`, `glFlush`, `glFinish`.
- **Probes & Console**:
  - `cmd/mvprobe`: no-op submit, GPU memory write, and 64x64 BLT clear.
  - `cmd/mvgltest`: EGL pbuffer + OpenGL clear, scissored clear, readback.
  - `cmd/mvtriangle`: EGL pbuffer + GPU-rasterized interpolated-color
    triangle in a non-full viewport, pixel checks, and PPM output
    (`/tmp/mvtriangle.ppm`).
  - `cmd/mvtextest`: `glOrtho`, `GL_QUADS`, 3D hardware scissor, alpha blending,
    `GL_RGBA` texture, and `GL_ALPHA` (`R8_UNORM`) glyph atlas rendering with
    `vlib/text`.
  - `cmd/mvcon`: Pure-V `kmscon` alternative using `mesa-v` zero-copy KMS
    window surfaces (or `--headless` pbuffer) + `vlib/text` glyph atlas +
    VT100/ANSI/256-color/TrueColor/UTF-8 terminal + POSIX PTY + raw tty/`evdev`
    input.

The GL implementation exports `libGL.so.1` and `libEGL.so.1` names through one
shared object (`libmesa_v.so.0`) so both APIs share process state.

Set `MESA_V_DRM_DEVICE` to override the default `/dev/dri/renderD128`.

## Build

Requirements on the build host: V (0.5.x) and a C compiler. On the target:
`libdrm.so` and `libdrm_intel.so` (headers are only needed by the build host).
No Mesa, LLVM, or SPIR-V translator is required.

```sh
make          # builds mvprobe, mvgltest, mvtriangle, mvtextest, mvdisplay, mvcon
make lib      # builds only the shared library
make probe    # builds the low-level GPU probe
make gltest   # builds the EGL/OpenGL probe
make triangle # builds the triangle demo
make textest  # builds the scissor/blend/texture/text probe
make display  # builds the timed KMS presenter
make con      # builds the pure-V kmscon alternative (mvcon)
make gbm      # builds libgbm.so.1 (linear i915 GEM allocator)
```

The Khronos GL/EGL headers come in as git submodules; clone with
`git clone --recursive`, or run `git submodule update --init` afterwards.

## Install

```sh
make install PREFIX=/usr/local                  # or: sudo make install
make install PREFIX=$HOME/.local DESTDIR=/tmp/stage   # staged install
```

Installs `libmesa_v.so.0` with `libGL`/`libEGL` soname symlinks,
`libgbm.so.1`, the Khronos GL/EGL headers plus `gbm.h`, and the `gl.pc`,
`egl.pc`, and `gbm.pc` pkg-config files, so projects that link via
`pkg-config --libs gl`, `egl`, or `gbm` pick mesa-v up (e.g. Xlibre's
glamor, which needs GBM symbols, headers, and `gbm.pc`). `make uninstall`
removes them.

The GBM implementation is ABI-compatible with Mesa's libgbm: buffers are
linear i915 GEM allocations that work on render nodes, with PRIME
(dma-buf) export/import, full-buffer CPU maps, a four-buffer `gbm_surface`
swapchain (`lock_front_buffer`/`release_buffer`/`has_free_buffers`), and
LINEAR/INVALID modifiers only (explicit-modifier requests fail so callers
fall back to `gbm_bo_create`).

## glvnd EGL vendor ICD

`make install` also drops a glvnd EGL vendor ICD (`libEGL_mesa-v.so.0` +
`share/glvnd/egl_vendor.d/50_mesa-v.json`), so a system libglvnd
`libEGL.so.1` dispatches to mesa-v: glamor's `eglGetPlatformDisplayEXT`,
contexts, surfaceless makecurrent and GL entry-point lookup all go through
the vendor boundary. GLX vendor dispatch is not provided yet; the X server
still needs a GLX provider (swrast DRI driver) for the GLX extension.

## Surfaceless Piglit

From the mesa-v checkout, after `make lib`, run the local driver without
installing it:

```sh
export LD_LIBRARY_PATH="$PWD/build/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export PIGLIT_PLATFORM=surfaceless_egl PIGLIT_NO_WINDOW=1
../piglit/build/bin/vbo -auto
../piglit/build/bin/drawoverhead -auto -test 1 -duration 1
```

`PIGLIT_NO_WINDOW=1` makes Piglit call the benchmark directly. Otherwise
its surfaceless event loop returns without running the benchmark and the
winsys framework aborts.

## Run on the i915 host

```sh
make remote-probe
make remote-gl
make remote-triangle     # also copies /tmp/mvtriangle.ppm to build/mvtriangle.ppm
make remote-textest      # also copies /tmp/mvtextest.ppm to build/mvtextest.ppm
make remote-con-headless # runs mvcon headlessly and copies build/mvcon.ppm
make remote-con-demo DURATION=10 # live KMS console demo, restores display
make remote-display DURATION=10  # render, display temporarily, then restore
make remote-test REMOTE=user@host
```

`remote-display` temporarily replaces the current scanout using the primary DRM
node, then restores it after the requested number of seconds. The user needs
access to `/dev/dri/card0` and DRM master; stop any compositor first. The
presenter stretches the demo's PPM output to the full display, so this is not
yet an EGL window surface or zero-copy presentation. Duration must be greater
than zero and at most 300 seconds. SIGINT and SIGTERM request restoration;
SIGKILL, power loss, or a failed restore cannot be handled by the presenter.

## Layout

```text
drm/            libdrm-backed GEM / execbuffer transport
intel/gen9/     Gen9 batch encoding
gl/             EGL and OpenGL entry points
cmd/mvprobe/    kernel/GPU bring-up probe
cmd/mvgltest/   EGL/OpenGL clear/readback probe
cmd/mvtriangle/ GPU triangle demo
cmd/mvtextest/  3D scissor, blend, texture, and vlib/text probe
cmd/mvdisplay/  timed KMS image presenter
cmd/mvcon/      pure-V kmscon alternative (OpenGL + KMS + vlib/text)
```

## Current GL limits

- One RGBA8/BGRA8 config; no depth, stencil, or multisampling.
- Fixed-function pipeline supports `GL_TRIANGLES` and `GL_QUADS` with
  `glOrtho`/matrix stack, smooth RGBA interpolation, 3D hardware scissor,
  hardware alpha blending, and 2D `GL_RGBA`/`GL_ALPHA` textures.
- `glClear` is synchronous and uses the BLT ring.
- No GLSL shader compiler, VBO handles (`glGenBuffers`), depth/stencil buffers,
  or GLX yet.

## Next milestones

1. Scissor state for 3D draws, alpha interpolation, and matrix stacks
   (`glMatrixMode`/`glLoadIdentity`/`glOrtho`).
2. GLSL-to-Gen9 shader compiler in V: direct GLSL front end and register
   allocation; no LLVM/SPIR-V dependency.
3. Textures, samplers, buffers, VAOs and the core GL 2.x/3.x state machine.
4. Window-system integration (GLX and/or EGL platform surfaces + KMS/GBM
   presentation) and a shared-library layout matching Mesa's sonames.
5. Replace `libdrm_intel` transport with direct i915 ioctl bindings in V.

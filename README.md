# mesa-v

Pure-V OpenGL driver stack for Intel Gen9 (Skylake / Iris Graphics 550) on
Linux. The target is a headless Gentoo laptop (`i915`, `/dev/dri/renderD128`)
where Mesa's LLVM/SPIR-V C++ compiler stack is too expensive to build.

This is an incremental bring-up, not a complete OpenGL implementation yet.
The current milestone connects to the kernel driver, submits GPU batches, and
implements a minimal EGL + OpenGL 1.0 clear/readback and GPU triangle path.

## Current state

- **Kernel transport (`drm/`)**: opens the i915 render node, allocates GEM
  buffers, maps them, emits relocations, and submits execbuffers. `libdrm` /
  `libdrm_intel` are used for this transport only; command encoding and driver
  state are in V. The raw i915 ABI can replace this layer later.
- **Gen9 command encoding (`intel/gen9/`)**: MI_STORE_DWORD_IMM,
  XY_COLOR_BLT, and a real 3D render pipeline (STATE_BASE_ADDRESS, surface
  state, dynamic state, VS/PS EU kernels, vertex fetch, 3DPRIMITIVE), with
  8-byte batch alignment required by i915.
- **OpenGL/EGL subset (`gl/`)**: EGL 1.4 pbuffer setup, OpenGL context state,
  `glClear`, `glReadPixels`, viewport/scissor, `glGetString`, `glGetIntegerv`,
  `glGetError`, `glFlush`, `glFinish`, plus immediate-mode triangles:
  `glBegin`/`glEnd`, `glVertex2f`/`glVertex3f`/`glVertex4f`,
  `glColor3f`/`glColor4f`, per-vertex RGB interpolation, and a 3D viewport
  transform driven by `glViewport`.
- **Probes**:
  - `cmd/mvprobe`: no-op submit, GPU memory write, and 64x64 BLT clear.
  - `cmd/mvgltest`: EGL pbuffer + OpenGL clear, scissored clear, readback.
  - `cmd/mvtriangle`: EGL pbuffer + GPU-rasterized interpolated-color
    triangle in a non-full viewport, pixel checks, and PPM output
    (`/tmp/mvtriangle.ppm`).

The GL implementation exports `libGL.so.1` and `libEGL.so.1` names through one
shared object (`libmesa_v.so.0`) so both APIs share process state.

Set `MESA_V_DRM_DEVICE` to override the default `/dev/dri/renderD128`.

## Build

Requirements on the build host: V (0.5.x) and a C compiler. On the target:
`libdrm.so` and `libdrm_intel.so` (headers are only needed by the build host).
No Mesa, LLVM, or SPIR-V translator is required.

```sh
make          # builds mvprobe and mvgltest + lib/libmesa_v.so.0
make lib      # builds only the shared library
make probe    # builds the low-level GPU probe
make gltest   # builds the EGL/OpenGL probe
make triangle # builds the triangle demo
make display  # builds the timed KMS presenter
```

## Run on the i915 host

```sh
make remote-probe
make remote-gl
make remote-triangle   # also copies /tmp/mvtriangle.ppm to build/mvtriangle.ppm
make remote-display DURATION=10 # render, display temporarily, then restore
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
cmd/mvdisplay/  timed KMS image presenter
```

## Current GL limits

- One RGBA8 pbuffer config; no depth, stencil, or multisampling.
- Immediate mode supports `GL_TRIANGLES` only with unpremultiplied NDC vertex
  coordinates (identity transforms). Colour is interpolated across each
  triangle; alpha is currently fixed at 1.0.
- `glViewport` affects 3D draws through the SF viewport transform.
  `glScissor`/`GL_SCISSOR_TEST` still apply only to `glClear` (BLT), not to
  3D primitives.
- `glClear` is synchronous and still uses the BLT ring.
- No textures, shaders, VBOs/VAOs, indexed draws, EGL window surfaces, or GLX.
  KMS presentation is currently a separate image-copy demo.

## Next milestones

1. Scissor state for 3D draws, alpha interpolation, and matrix stacks
   (`glMatrixMode`/`glLoadIdentity`/`glOrtho`).
2. GLSL-to-Gen9 shader compiler in V: direct GLSL front end and register
   allocation; no LLVM/SPIR-V dependency.
3. Textures, samplers, buffers, VAOs and the core GL 2.x/3.x state machine.
4. Window-system integration (GLX and/or EGL platform surfaces + KMS/GBM
   presentation) and a shared-library layout matching Mesa's sonames.
5. Replace `libdrm_intel` transport with direct i915 ioctl bindings in V.

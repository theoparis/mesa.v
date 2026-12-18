#include <stdint.h>

void mv_gl_tex_image_2d_impl(uint32_t target, int32_t level, int32_t internal_format,
                             int32_t width, int32_t height, int32_t border,
                             uint32_t format, uint32_t typ, void *data);

// Generic fallback for GL/EGL entry points resolved through eglGetProcAddress
// that mesa-v does not implement: ignores all arguments (they are passed in
// registers and dropped) and returns 0, which callers read as EGL_FALSE /
// EGL_NO_* / NULL handles.
__attribute__((visibility("default")))
unsigned long mv_egl_generic_stub(void) {
	return 0;
}

__attribute__((visibility("default")))
void glTexImage2D(uint32_t target, int32_t level, int32_t internal_format,
                  int32_t width, int32_t height, int32_t border,
                  uint32_t format, uint32_t typ, void *data) {
	mv_gl_tex_image_2d_impl(target, level, internal_format, width, height, border, format, typ, data);
}


// Portable 32-bit pattern fill (memset_pattern4 is Darwin-only).
__attribute__((visibility("default")))
void mv_fill_u32(void *dst, uint32_t value, unsigned long count) {
	uint32_t *p = (uint32_t *)dst;
	for (unsigned long i = 0; i < count; i++) p[i] = value;
}

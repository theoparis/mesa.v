#include <stdint.h>

void mv_gl_tex_image_2d_impl(uint32_t target, int32_t level, int32_t internal_format,
                             int32_t width, int32_t height, int32_t border,
                             uint32_t format, uint32_t typ, void *data);

__attribute__((visibility("default")))
void glTexImage2D(uint32_t target, int32_t level, int32_t internal_format,
                  int32_t width, int32_t height, int32_t border,
                  uint32_t format, uint32_t typ, void *data) {
	mv_gl_tex_image_2d_impl(target, level, internal_format, width, height, border, format, typ, data);
}

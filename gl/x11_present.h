#ifndef MV_X11_PRESENT_H
#define MV_X11_PRESENT_H

#include <stdint.h>
#include <sys/ipc.h>
#include <sys/shm.h>

int32_t mv_x11_default_visual_id(void *x_dpy);
void *mv_x11_win_create(void *x_dpy, unsigned long win, int32_t *out_w, int32_t *out_h);
void mv_x11_win_query_size(void *handle, int32_t *out_w, int32_t *out_h);
int32_t mv_x11_win_present(void *handle, const void *bgra_pixels, int32_t w, int32_t h, uint32_t pitch);
void mv_x11_win_destroy(void *handle);

#endif

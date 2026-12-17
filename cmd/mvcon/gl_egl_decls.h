#ifndef MVCON_GL_EGL_DECLS_H
#define MVCON_GL_EGL_DECLS_H

#include <stdint.h>

void *eglGetDisplay(void *display_id);
uint32_t eglInitialize(void *dpy, void *major, void *minor);
uint32_t eglBindAPI(uint32_t api);
uint32_t eglChooseConfig(void *dpy, void *attrib_list, void *configs, int32_t config_size, void *num_config);
void *eglCreateContext(void *dpy, void *config, void *share_context, void *attrib_list);
void *eglCreatePbufferSurface(void *dpy, void *config, void *attrib_list);
void *eglCreateWindowSurface(void *dpy, void *config, void *win, void *attrib_list);
uint32_t eglMakeCurrent(void *dpy, void *draw, void *read, void *ctx);
uint32_t eglSwapBuffers(void *dpy, void *surface);
uint32_t eglDestroySurface(void *dpy, void *surface);
uint32_t eglDestroyContext(void *dpy, void *ctx);
uint32_t eglTerminate(void *dpy);
uint32_t eglGetError(void);

void glViewport(int32_t x, int32_t y, int32_t width, int32_t height);
void glEnable(uint32_t cap);
void glDisable(uint32_t cap);
void glBlendFunc(uint32_t sfactor, uint32_t dfactor);
void glMatrixMode(uint32_t mode);
void glLoadIdentity(void);
void glOrtho(double left, double right, double bottom, double top, double near, double far);
void glClearColor(float red, float green, float blue, float alpha);
void glClear(uint32_t mask);
void glEnableClientState(uint32_t arr);
void glDisableClientState(uint32_t arr);
void glVertexPointer(int32_t size, uint32_t typ, int32_t stride, void *ptr);
void glColorPointer(int32_t size, uint32_t typ, int32_t stride, void *ptr);
void glTexCoordPointer(int32_t size, uint32_t typ, int32_t stride, void *ptr);
void glDrawArrays(uint32_t mode, int32_t first, int32_t count);
void glFinish(void);
void glReadPixels(int32_t x, int32_t y, int32_t width, int32_t height, uint32_t format, uint32_t typ, void *pixels);
void glPixelStorei(uint32_t pname, int32_t param);
void glGenTextures(int32_t n, uint32_t *textures);
void glDeleteTextures(int32_t n, uint32_t *textures);
void glBindTexture(uint32_t target, uint32_t texture);
void glTexParameteri(uint32_t target, uint32_t pname, int32_t param);
void glTexImage2D(uint32_t target, int32_t level, int32_t internal_format, int32_t width, int32_t height, int32_t border, uint32_t format, uint32_t typ, void *data);
void glTexSubImage2D(uint32_t target, int32_t level, int32_t xoffset, int32_t yoffset, int32_t width, int32_t height, uint32_t format, uint32_t typ, void *data);

#endif

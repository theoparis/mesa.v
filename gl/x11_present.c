#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

// Lazy runtime X11 presenter for EGL X11 window surfaces (no DT_NEEDED on libX11).
// Looks up Xlib symbols via dlopen("libX11.so.6") only when an app passes an
// X11 Display / Window to eglGetDisplay / eglCreateWindowSurface.

typedef void *(*PFN_XOpenDisplay)(const char *);
typedef unsigned long (*PFN_XDefaultVisual)(void *, int);
typedef unsigned long (*PFN_XVisualIDFromVisual)(void *);
typedef int (*PFN_XDefaultScreen)(void *);
typedef int (*PFN_XGetGeometry)(void *, unsigned long, unsigned long *, int *, int *,
                                unsigned int *, unsigned int *, unsigned int *, unsigned int *);
typedef void *(*PFN_XCreateGC)(void *, unsigned long, unsigned long, void *);
typedef int (*PFN_XFreeGC)(void *, void *);
typedef void *(*PFN_XCreateImage)(void *, void *, unsigned int, int, int, char *,
                                  unsigned int, unsigned int, int, int);
typedef int (*PFN_XPutImage)(void *, unsigned long, void *, void *, int, int, int, int,
                             unsigned int, unsigned int);
typedef int (*PFN_XFlush)(void *);

static void *x11_lib = NULL;
static int x11_tried = 0;

static PFN_XOpenDisplay p_XOpenDisplay = NULL;
static PFN_XDefaultVisual p_XDefaultVisual = NULL;
static PFN_XVisualIDFromVisual p_XVisualIDFromVisual = NULL;
static PFN_XDefaultScreen p_XDefaultScreen = NULL;
static PFN_XGetGeometry p_XGetGeometry = NULL;
static PFN_XCreateGC p_XCreateGC = NULL;
static PFN_XFreeGC p_XFreeGC = NULL;
static PFN_XCreateImage p_XCreateImage = NULL;
static PFN_XPutImage p_XPutImage = NULL;
static PFN_XFlush p_XFlush = NULL;

static int ensure_x11(void) {
    if (x11_tried) return x11_lib != NULL;
    x11_tried = 1;
    x11_lib = dlopen("libX11.so.6", RTLD_LAZY | RTLD_LOCAL);
    if (!x11_lib) return 0;
    p_XOpenDisplay = (PFN_XOpenDisplay)dlsym(x11_lib, "XOpenDisplay");
    p_XDefaultVisual = (PFN_XDefaultVisual)dlsym(x11_lib, "XDefaultVisual");
    p_XVisualIDFromVisual = (PFN_XVisualIDFromVisual)dlsym(x11_lib, "XVisualIDFromVisual");
    p_XDefaultScreen = (PFN_XDefaultScreen)dlsym(x11_lib, "XDefaultScreen");
    p_XGetGeometry = (PFN_XGetGeometry)dlsym(x11_lib, "XGetGeometry");
    p_XCreateGC = (PFN_XCreateGC)dlsym(x11_lib, "XCreateGC");
    p_XFreeGC = (PFN_XFreeGC)dlsym(x11_lib, "XFreeGC");
    p_XCreateImage = (PFN_XCreateImage)dlsym(x11_lib, "XCreateImage");
    p_XPutImage = (PFN_XPutImage)dlsym(x11_lib, "XPutImage");
    p_XFlush = (PFN_XFlush)dlsym(x11_lib, "XFlush");
    if (!p_XDefaultVisual || !p_XVisualIDFromVisual || !p_XDefaultScreen ||
        !p_XGetGeometry || !p_XCreateGC || !p_XFreeGC ||
        !p_XCreateImage || !p_XPutImage || !p_XFlush) {
        x11_lib = NULL;
        return 0;
    }
    return 1;
}

typedef struct {
    void *dpy;
    unsigned long win;
    void *gc;
    void *visual;
    int depth;
    int width;
    int height;
} mv_x11_win_t;

// Returns >0 XVisualID for the default screen of x_dpy (or opens $DISPLAY if NULL).
int32_t mv_x11_default_visual_id(void *x_dpy) {
    if (!ensure_x11()) return 0;
    void *d = x_dpy;
    int opened = 0;
    if (!d && p_XOpenDisplay) {
        const char *env = getenv("DISPLAY");
        if (!env || !env[0]) return 0;
        d = p_XOpenDisplay(NULL);
        opened = 1;
    }
    if (!d) return 0;
    int scr = p_XDefaultScreen(d);
    void *vis = (void *)p_XDefaultVisual(d, scr);
    unsigned long vid = vis ? p_XVisualIDFromVisual(vis) : 0;
    (void)opened;
    return (int32_t)vid;
}

// Create an X11 window presentation handle. Returns NULL if win is not a valid X11 drawable.
void *mv_x11_win_create(void *x_dpy, unsigned long win, int32_t *out_w, int32_t *out_h) {
    if (!ensure_x11() || !x_dpy || !win) return NULL;
    unsigned long root = 0;
    int x = 0, y = 0;
    unsigned int w = 0, h = 0, bw = 0, depth = 0;
    if (!p_XGetGeometry(x_dpy, win, &root, &x, &y, &w, &h, &bw, &depth)) {
        return NULL;
    }
    if (w == 0 || h == 0) return NULL;
    int scr = p_XDefaultScreen(x_dpy);
    void *vis = (void *)p_XDefaultVisual(x_dpy, scr);
    void *gc = p_XCreateGC(x_dpy, win, 0, NULL);
    if (!gc) return NULL;
    mv_x11_win_t *ctx = (mv_x11_win_t *)calloc(1, sizeof(mv_x11_win_t));
    ctx->dpy = x_dpy;
    ctx->win = win;
    ctx->gc = gc;
    ctx->visual = vis;
    ctx->depth = (int)depth;
    ctx->width = (int)w;
    ctx->height = (int)h;
    if (out_w) *out_w = (int32_t)w;
    if (out_h) *out_h = (int32_t)h;
    return ctx;
}

void mv_x11_win_query_size(void *handle, int32_t *out_w, int32_t *out_h) {
    mv_x11_win_t *ctx = (mv_x11_win_t *)handle;
    if (!ctx || !ensure_x11()) return;
    unsigned long root = 0;
    int x = 0, y = 0;
    unsigned int w = 0, h = 0, bw = 0, depth = 0;
    if (p_XGetGeometry(ctx->dpy, ctx->win, &root, &x, &y, &w, &h, &bw, &depth) && w > 0 && h > 0) {
        ctx->width = (int)w;
        ctx->height = (int)h;
    }
    if (out_w) *out_w = (int32_t)ctx->width;
    if (out_h) *out_h = (int32_t)ctx->height;
}

int32_t mv_x11_win_present(void *handle, const void *bgra_pixels, int32_t w, int32_t h, uint32_t pitch) {
    mv_x11_win_t *ctx = (mv_x11_win_t *)handle;
    if (!ctx || !bgra_pixels || !ensure_x11() || w <= 0 || h <= 0) return 0;
    // XCreateImage does not own the buffer if data is freed separately; set data=NULL before XDestroyImage.
    size_t sz = (size_t)pitch * (size_t)h;
    char *copy = (char *)malloc(sz);
    if (!copy) return 0;
    memcpy(copy, bgra_pixels, sz);
    // ZPixmap = 2
    typedef struct {
        int width, height, xoffset, format;
        char *data;
        int byte_order, bitmap_unit, bitmap_bit_order, bitmap_pad;
        int depth, bytes_per_line, bits_per_pixel;
        unsigned long red_mask, green_mask, blue_mask;
        void *obdata;
        struct {
            void *(*create_image)(void);
            int (*destroy_image)(void *);
        } f;
    } ximg_head_t;
    void *img = p_XCreateImage(ctx->dpy, ctx->visual, (unsigned int)ctx->depth, 2, 0,
                               copy, (unsigned int)w, (unsigned int)h, 32, (int)pitch);
    if (!img) {
        free(copy);
        return 0;
    }
    p_XPutImage(ctx->dpy, ctx->win, ctx->gc, img, 0, 0, 0, 0, (unsigned int)w, (unsigned int)h);
    p_XFlush(ctx->dpy);
    ximg_head_t *ih = (ximg_head_t *)img;
    if (ih->f.destroy_image) {
        ih->f.destroy_image(img); // frees copy too
    } else {
        free(copy);
    }
    return 1;
}

void mv_x11_win_destroy(void *handle) {
    mv_x11_win_t *ctx = (mv_x11_win_t *)handle;
    if (!ctx) return;
    if (ensure_x11() && ctx->gc) {
        p_XFreeGC(ctx->dpy, ctx->gc);
    }
    free(ctx);
}

#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ipc.h>
#include <sys/shm.h>

// Lazy runtime X11 presenter for EGL X11 window surfaces (no DT_NEEDED on
// libX11/libXext). Xlib and XShm symbols are resolved with dlopen only when an
// app actually presents to an X11 window. Uses MIT-SHM when available so a
// frame is a memcpy into memory the X server already maps.

typedef void *(*PFN_XOpenDisplay)(const char *);
typedef unsigned long (*PFN_XDefaultVisual)(void *, int);
typedef unsigned long (*PFN_XVisualIDFromVisual)(void *);
typedef int (*PFN_XDefaultScreen)(void *);
typedef int (*PFN_XGetGeometry)(void *, unsigned long, unsigned long *, int *, int *,
                                unsigned int *, unsigned int *, unsigned int *, unsigned int *);
typedef void *(*PFN_XCreateGC)(void *, unsigned long, unsigned long, void *);
typedef int (*PFN_XFreeGC)(void *, void *);
typedef int (*PFN_XPutImage)(void *, unsigned long, void *, void *, int, int, int, int,
                             unsigned int, unsigned int);
typedef int (*PFN_XFlush)(void *);
typedef int (*PFN_XSync)(void *, int);
typedef void *(*PFN_XCreateImage)(void *, void *, unsigned int, int, int, char *,
                                  unsigned int, unsigned int, int, int);
typedef void (*PFN_XDestroyImage)(void *);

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

typedef struct {
    unsigned long shmseg; // resource id, filled in by XShmAttach
    int shmid;
    void *shmaddr;
    int readOnly;
} XShmSegmentInfo;

typedef int (*PFN_XSetErrorHandler)(int (*)(void *, void *));
typedef int (*PFN_XSetIOErrorHandler)(int (*)(void *));
typedef int (*PFN_XShmQueryVersion)(void *, int *, int *, int *);
typedef void *(*PFN_XShmCreateImage)(void *, void *, unsigned, int, char *, XShmSegmentInfo *, unsigned, unsigned);
typedef int (*PFN_XShmAttach)(void *, XShmSegmentInfo *);
typedef int (*PFN_XShmDetach)(void *, XShmSegmentInfo *);
typedef int (*PFN_XShmPutImage)(void *, unsigned long, void *, void *, int, int, int, int,
                               unsigned, unsigned, int);

static void *x11_lib = NULL;
static int x11_tried = 0;

static PFN_XOpenDisplay p_XOpenDisplay = NULL;
static PFN_XDefaultVisual p_XDefaultVisual = NULL;
static PFN_XVisualIDFromVisual p_XVisualIDFromVisual = NULL;
static PFN_XDefaultScreen p_XDefaultScreen = NULL;
static PFN_XGetGeometry p_XGetGeometry = NULL;
static PFN_XCreateGC p_XCreateGC = NULL;
static PFN_XFreeGC p_XFreeGC = NULL;
static PFN_XPutImage p_XPutImage = NULL;
static PFN_XFlush p_XFlush = NULL;
static PFN_XSync p_XSync = NULL;
static PFN_XCreateImage p_XCreateImage = NULL;
static PFN_XDestroyImage p_XDestroyImage = NULL;

static int shm_tried = 0;
static PFN_XShmQueryVersion p_XShmQueryVersion = NULL;
static PFN_XShmCreateImage p_XShmCreateImage = NULL;
static PFN_XShmAttach p_XShmAttach = NULL;
static PFN_XShmDetach p_XShmDetach = NULL;
static PFN_XShmPutImage p_XShmPutImage = NULL;
static PFN_XSetErrorHandler p_XSetErrorHandler = NULL;

// X error trap: XShmAttach can raise BadAccess asynchronously (e.g. when the
// X server runs as a different uid and rejects the segment); without a handler
// Xlib would abort the process instead of letting us fall back.
static int x_err_seen = 0;
static int x_err_handler(void *dpy, void *event) {
    (void)dpy;
    (void)event;
    x_err_seen = 1;
    return 0;
}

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
    p_XPutImage = (PFN_XPutImage)dlsym(x11_lib, "XPutImage");
    p_XFlush = (PFN_XFlush)dlsym(x11_lib, "XFlush");
    p_XSync = (PFN_XSync)dlsym(x11_lib, "XSync");
    p_XCreateImage = (PFN_XCreateImage)dlsym(x11_lib, "XCreateImage");
    p_XDestroyImage = (PFN_XDestroyImage)dlsym(x11_lib, "XDestroyImage");
    p_XSetErrorHandler = (PFN_XSetErrorHandler)dlsym(x11_lib, "XSetErrorHandler");
    if (!p_XDefaultVisual || !p_XVisualIDFromVisual || !p_XDefaultScreen ||
        !p_XGetGeometry || !p_XCreateGC || !p_XFreeGC || !p_XPutImage || !p_XFlush ||
        !p_XCreateImage || !p_XDestroyImage) {
        x11_lib = NULL;
        return 0;
    }
    return 1;
}

static int ensure_shm(void) {
    if (shm_tried) return p_XShmPutImage != NULL;
    shm_tried = 1;
    void *ext = dlopen("libXext.so.6", RTLD_LAZY | RTLD_LOCAL);
    if (!ext) return 0;
    p_XShmQueryVersion = (PFN_XShmQueryVersion)dlsym(ext, "XShmQueryVersion");
    p_XShmCreateImage = (PFN_XShmCreateImage)dlsym(ext, "XShmCreateImage");
    p_XShmAttach = (PFN_XShmAttach)dlsym(ext, "XShmAttach");
    p_XShmDetach = (PFN_XShmDetach)dlsym(ext, "XShmDetach");
    p_XShmPutImage = (PFN_XShmPutImage)dlsym(ext, "XShmPutImage");
    return p_XShmPutImage != NULL;
}

typedef struct {
    void *dpy;
    unsigned long win;
    void *gc;
    void *visual;
    int depth;
    int width;
    int height;
    int shm_ok;
    XShmSegmentInfo shm;
    void *shm_img;
    int shm_w;
    int shm_h;
    char *img_data;
    void *img;
    int img_w;
    int img_h;
} mv_x11_win_t;

int32_t mv_x11_default_visual_id(void *x_dpy) {
    if (!ensure_x11()) return 0;
    void *d = x_dpy;
    if (!d && p_XOpenDisplay) {
        const char *env = getenv("DISPLAY");
        if (!env || !env[0]) return 0;
        d = p_XOpenDisplay(NULL);
    }
    if (!d) return 0;
    int scr = p_XDefaultScreen(d);
    void *vis = (void *)p_XDefaultVisual(d, scr);
    return vis ? (int32_t)p_XVisualIDFromVisual(vis) : 0;
}

void *mv_x11_win_create(void *x_dpy, unsigned long win, int32_t *out_w, int32_t *out_h) {
    if (!ensure_x11() || !x_dpy || !win) return NULL;
    unsigned long root = 0;
    int x = 0, y = 0;
    unsigned int w = 0, h = 0, bw = 0, depth = 0;
    if (!p_XGetGeometry(x_dpy, win, &root, &x, &y, &w, &h, &bw, &depth)) return NULL;
    if (w == 0 || h == 0) return NULL;
    mv_x11_win_t *ctx = (mv_x11_win_t *)calloc(1, sizeof(mv_x11_win_t));
    ctx->dpy = x_dpy;
    ctx->win = win;
    ctx->gc = p_XCreateGC(x_dpy, win, 0, NULL);
    ctx->visual = (void *)p_XDefaultVisual(x_dpy, p_XDefaultScreen(x_dpy));
    ctx->depth = (int)depth;
    ctx->width = (int)w;
    ctx->height = (int)h;
    ctx->shm_ok = ensure_shm() && p_XShmQueryVersion != NULL;
    if (ctx->shm_ok) {
        int major = 0, minor = 0, pixmaps = 0;
        if (!p_XShmQueryVersion(x_dpy, &major, &minor, &pixmaps)) ctx->shm_ok = 0;
    }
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

static void drop_shm_image(mv_x11_win_t *ctx) {
    if (ctx->shm_img) {
        p_XShmDetach(ctx->dpy, &ctx->shm);
        p_XDestroyImage(ctx->shm_img);
        shmdt(ctx->shm.shmaddr);
        shmctl(ctx->shm.shmid, IPC_RMID, 0);
        ctx->shm_img = NULL;
        ctx->shm_w = ctx->shm_h = 0;
    }
}

static int ensure_shm_image(mv_x11_win_t *ctx, int w, int h) {
    if (ctx->shm_img && ctx->shm_w == w && ctx->shm_h == h) return 1;
    if (ctx->shm_img) drop_shm_image(ctx);
    ctx->shm_img = p_XShmCreateImage(ctx->dpy, ctx->visual, (unsigned)ctx->depth, 2, NULL, &ctx->shm, (unsigned)w, (unsigned)h);
    if (!ctx->shm_img) return 0;
    ximg_head_t *xh = (ximg_head_t *)ctx->shm_img;
    // 0666: the X server may run as a different uid (setuid root) and its
    // ShmAttach permission check rejects a segment it cannot access.
    ctx->shm.shmid = shmget(IPC_PRIVATE, (size_t)xh->bytes_per_line * xh->height, IPC_CREAT | 0666);
    // The mode passed to shmget is masked by the process umask; the X server
    // (possibly setuid root) enforces the segment's mode against the client
    // uid, so force world read/write access.
    if (ctx->shm.shmid >= 0) {
        struct shmid_ds ds;
        if (shmctl(ctx->shm.shmid, IPC_STAT, &ds) == 0) {
            ds.shm_perm.mode |= 0666;
            shmctl(ctx->shm.shmid, IPC_SET, &ds);
        }
    }
    if (ctx->shm.shmid < 0) {
        p_XDestroyImage(ctx->shm_img);
        ctx->shm_img = NULL;
        return 0;
    }
    ctx->shm.shmaddr = shmat(ctx->shm.shmid, 0, 0);
    if (ctx->shm.shmaddr == (char *)-1) {
        shmctl(ctx->shm.shmid, IPC_RMID, 0);
        p_XDestroyImage(ctx->shm_img);
        ctx->shm_img = NULL;
        return 0;
    }
    xh->data = ctx->shm.shmaddr;
    ctx->shm.readOnly = 0;
    x_err_seen = 0;
    int (*old_handler)(void *, void *) = NULL;
    if (p_XSetErrorHandler) old_handler = (int (*)(void *, void *))p_XSetErrorHandler(x_err_handler);
    int attached = p_XShmAttach(ctx->dpy, &ctx->shm);
    p_XSync(ctx->dpy, 0);
    if (p_XSetErrorHandler) p_XSetErrorHandler(old_handler);
    if (!attached || x_err_seen) {
        shmdt(ctx->shm.shmaddr);
        shmctl(ctx->shm.shmid, IPC_RMID, 0);
        p_XDestroyImage(ctx->shm_img);
        ctx->shm_img = NULL;
        ctx->shm_ok = 0;
        return 0;
    }
    ctx->shm_w = w;
    ctx->shm_h = h;
    return 1;
}

static int ensure_fallback_image(mv_x11_win_t *ctx, int w, int h, int pitch) {
    if (ctx->img && ctx->img_w == w && ctx->img_h == h) return 1;
    if (ctx->img) {
        p_XDestroyImage(ctx->img);
        ctx->img = NULL;
        ctx->img_data = NULL;
        ctx->img_w = ctx->img_h = 0;
    }
    int bpl = pitch > 0 ? pitch : w * 4;
    char *data = (char *)malloc((size_t)bpl * h);
    if (!data) return 0;
    ctx->img = p_XCreateImage(ctx->dpy, ctx->visual, (unsigned)ctx->depth, 2, 0, data, (unsigned)w, (unsigned)h, 32, bpl);
    if (!ctx->img) {
        free(data);
        return 0;
    }
    ctx->img_data = data;
    ctx->img_w = w;
    ctx->img_h = h;
    return 1;
}

int32_t mv_x11_win_present(void *handle, const void *bgra_pixels, int32_t w, int32_t h, uint32_t pitch) {
    mv_x11_win_t *ctx = (mv_x11_win_t *)handle;
    if (!ctx || !bgra_pixels || !ensure_x11() || w <= 0 || h <= 0) return 0;
    if (ctx->shm_ok && ensure_shm_image(ctx, w, h)) {
        ximg_head_t *xh = (ximg_head_t *)ctx->shm_img;
        char *dst = xh->data;
        int dst_pitch = xh->bytes_per_line;
        const char *src = (const char *)bgra_pixels;
        if (dst_pitch == (int)pitch) {
            memcpy(dst, src, (size_t)pitch * h);
        } else {
            int row_bytes = w * 4;
            for (int y = 0; y < h; y++) memcpy(dst + (size_t)y * dst_pitch, src + (size_t)y * pitch, row_bytes);
        }
        p_XShmPutImage(ctx->dpy, ctx->win, ctx->gc, ctx->shm_img, 0, 0, 0, 0, (unsigned)w, (unsigned)h, 0);
        p_XFlush(ctx->dpy);
        return 1;
    }
    if (!ensure_fallback_image(ctx, w, h, (int)pitch)) return 0;
    memcpy(ctx->img_data, bgra_pixels, (size_t)pitch * h);
    p_XPutImage(ctx->dpy, ctx->win, ctx->gc, ctx->img, 0, 0, 0, 0, (unsigned)w, (unsigned)h);
    p_XFlush(ctx->dpy);
    return 1;
}

void mv_x11_win_destroy(void *handle) {
    mv_x11_win_t *ctx = (mv_x11_win_t *)handle;
    if (!ctx) return;
    if (ensure_x11()) {
        drop_shm_image(ctx);
        if (ctx->img) p_XDestroyImage(ctx->img);
        if (ctx->gc) p_XFreeGC(ctx->dpy, ctx->gc);
    }
    free(ctx);
}

/*
 * mesa-v glvnd EGL vendor ICD: implements __egl_Main (glvnd libeglabi.h) and
 * dispatch stubs for every display function in the Khronos egl.xml registry,
 * forwarding to the real implementations in libmesa_v.so. The dispatch-stub
 * section is generated from egl.xml - do not edit by hand.
 */
#include <stdlib.h>
#include <string.h>
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <glvnd/libeglabi.h>

/* unprototyped call type: arguments follow the caller's real prototype */
typedef unsigned long (*CallFn)(...);

/* real implementations live in libmesa_v.so, loaded lazily on first use:
 * loading it under glvnd's vendor-discovery pthread_once deadlocks the V
 * runtime constructor */
#include <dlfcn.h>

static const __EGLapiExports *exports;

/* defined below, after the generated stub section */
extern const char *const __EGL_DISPATCH_FUNC_NAMES[];
extern const __eglMustCastToProperFunctionPointerType __EGL_DISPATCH_FUNCS[];
extern int __EGL_DISPATCH_FUNC_INDICES[];
#define __EGL_DISPATCH_COUNT 147
static void *mesa_v_handle(void) {
	static void *h;
	static int tried;
	if (h == NULL && !tried) {
		tried = 1;
		h = dlopen("$ORIGIN/libmesa_v.so.0", RTLD_NOW | RTLD_GLOBAL | RTLD_NODELETE);
	}
	return h;
}

static void *mesa_v_sym(const char *name) {
	void *h = mesa_v_handle();
	if (h == NULL) {
		return NULL;
	}
	return dlsym(h, name);
}

static const __EGLapiExports *exports;

static const char *icd_query_string(EGLDisplay dpy, EGLenum name) {
	if (dpy == EGL_NO_DISPLAY && name == EGL_EXTENSIONS) {
		return "EGL_KHR_surfaceless_context EGL_KHR_no_config_context EGL_KHR_image_base EGL_KHR_image EGL_EXT_image_dma_buf_import";
	}
	typedef const char *(*QS)(EGLDisplay, EGLint);
	QS qs = (QS)mesa_v_sym("eglQueryString");
	return qs ? qs(dpy, name) : NULL;
}

static EGLDisplay icd_get_platform_display(EGLenum platform, void *native_display, const EGLAttrib *attrib_list) {
	if (platform == EGL_NONE) {
		typedef void *(*GD)(void *);
		GD gd = (GD)mesa_v_sym("eglGetDisplay");
		return gd ? gd(native_display) : NULL;
	}
	typedef void *(*GPD)(EGLenum, void *, const EGLAttrib *);
	GPD gpd = (GPD)mesa_v_sym("eglGetPlatformDisplay");
	return gpd ? gpd(platform, native_display, attrib_list) : NULL;
}

static void *icd_get_proc_address(const char *procName) {
	void *r = NULL;
	if (strcmp(procName, "eglQueryString") == 0) {
		r = (void *)icd_query_string;
	} else {
		r = mesa_v_sym(procName);
	}
	return r;
}

static const char *icd_get_vendor_string(int name) {
	if (name == __EGL_VENDOR_STRING_PLATFORM_EXTENSIONS) {
		return "EGL_EXT_platform_base EGL_MESA_platform_gbm EGL_EXT_platform_gbm EGL_KHR_platform_x11 EGL_EXT_platform_x11 EGL_MESA_platform_surfaceless";
	}
	return NULL;
}

static EGLBoolean icd_get_supports_api(EGLenum api) {
	// The Gen9 GL also serves ES2/ES3-style requests; wlroots and other
	// GLES consumers bind EGL_OPENGL_ES_API before creating a context.
	return api == EGL_OPENGL_API || api == EGL_OPENGL_ES_API;
}


static int stub_compare(const void *l, const void *r) {
	const char *s = *(const char **)r;
	return strcmp(l, s);
}

static int stub_find_index(const char *name) {
	const char **match = bsearch(name, __EGL_DISPATCH_FUNC_NAMES, __EGL_DISPATCH_COUNT, sizeof(const char *), stub_compare);
	if (match == NULL) {
		return __EGL_DISPATCH_COUNT;
	}
	return match - __EGL_DISPATCH_FUNC_NAMES;
}

static __eglMustCastToProperFunctionPointerType fetch_vendor_func(__EGLvendorInfo *vendor, int index, EGLint error) {
	__eglMustCastToProperFunctionPointerType func = NULL;
	int dispatch_index = __EGL_DISPATCH_FUNC_INDICES[index];
	if (vendor != NULL && dispatch_index >= 0) {
		func = exports->fetchDispatchEntry(vendor, dispatch_index);
	}
	if (func == NULL) {
		if (error != EGL_SUCCESS && vendor == NULL) {
			exports->setEGLError(error);
		}
		return NULL;
	}
	if (!exports->setLastVendor(vendor)) {
		return NULL;
	}
	return func;
}

static __eglMustCastToProperFunctionPointerType __egl_dispatch_fetch_by_display(EGLDisplay dpy, int index) {
	__EGLvendorInfo *vendor;
	exports->threadInit();
	vendor = exports->getVendorFromDisplay(dpy);
	return fetch_vendor_func(vendor, index, EGL_BAD_DISPLAY);
}

static __eglMustCastToProperFunctionPointerType __egl_dispatch_fetch_by_current(int index) {
	__EGLvendorInfo *vendor;
	exports->threadInit();
	vendor = exports->getCurrentVendor();
	return fetch_vendor_func(vendor, index, EGL_SUCCESS);
}

static EGLBoolean egl_BindTexImage(EGLDisplay dpy, EGLSurface surface, EGLint buffer) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 0);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLint))func)(dpy, surface, buffer);
}

static EGLBoolean egl_BindWaylandDisplayWL(EGLDisplay dpy, struct wl_display * display) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 1);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, struct wl_display *))func)(dpy, display);
}

static EGLBoolean egl_ChooseConfig(EGLDisplay dpy, const EGLint * attrib_list, EGLConfig * configs, EGLint config_size, EGLint * num_config) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 2);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, const EGLint *, EGLConfig *, EGLint, EGLint *))func)(dpy, attrib_list, configs, config_size, num_config);
}

static EGLBoolean egl_ClientSignalSyncEXT(EGLDisplay dpy, EGLSync sync, const EGLAttrib * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 3);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSync, const EGLAttrib *))func)(dpy, sync, attrib_list);
}

static EGLint egl_ClientWaitSync(EGLDisplay dpy, EGLSync sync, EGLint flags, EGLTime timeout) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 4);
	if (func == NULL) return (0);
	return ((EGLint (*)(EGLDisplay, EGLSync, EGLint, EGLTime))func)(dpy, sync, flags, timeout);
}

static EGLint egl_ClientWaitSyncKHR(EGLDisplay dpy, EGLSyncKHR sync, EGLint flags, EGLTimeKHR timeout) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 5);
	if (func == NULL) return (0);
	return ((EGLint (*)(EGLDisplay, EGLSyncKHR, EGLint, EGLTimeKHR))func)(dpy, sync, flags, timeout);
}

static EGLint egl_ClientWaitSyncNV(EGLSyncNV sync, EGLint flags, EGLTimeNV timeout) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(6);
	if (func == NULL) return (0);
	return ((EGLint (*)(EGLSyncNV, EGLint, EGLTimeNV))func)(sync, flags, timeout);
}

static EGLBoolean egl_CompositorBindTexWindowEXT(EGLint external_win_id) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(7);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLint))func)(external_win_id);
}

static EGLBoolean egl_CompositorSetContextAttributesEXT(EGLint external_ref_id, const EGLint * context_attributes, EGLint num_entries) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(8);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLint, const EGLint *, EGLint))func)(external_ref_id, context_attributes, num_entries);
}

static EGLBoolean egl_CompositorSetContextListEXT(const EGLint * external_ref_ids, EGLint num_entries) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(9);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(const EGLint *, EGLint))func)(external_ref_ids, num_entries);
}

static EGLBoolean egl_CompositorSetSizeEXT(EGLint external_win_id, EGLint width, EGLint height) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(10);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLint, EGLint, EGLint))func)(external_win_id, width, height);
}

static EGLBoolean egl_CompositorSetWindowAttributesEXT(EGLint external_win_id, const EGLint * window_attributes, EGLint num_entries) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(11);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLint, const EGLint *, EGLint))func)(external_win_id, window_attributes, num_entries);
}

static EGLBoolean egl_CompositorSetWindowListEXT(EGLint external_ref_id, const EGLint * external_win_ids, EGLint num_entries) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(12);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLint, const EGLint *, EGLint))func)(external_ref_id, external_win_ids, num_entries);
}

static EGLBoolean egl_CompositorSwapPolicyEXT(EGLint external_win_id, EGLint policy) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(13);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLint, EGLint))func)(external_win_id, policy);
}

static EGLBoolean egl_CopyBuffers(EGLDisplay dpy, EGLSurface surface, EGLNativePixmapType target) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 14);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLNativePixmapType))func)(dpy, surface, target);
}

static EGLContext egl_CreateContext(EGLDisplay dpy, EGLConfig config, EGLContext share_context, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 15);
	if (func == NULL) return NULL;
	return ((EGLContext (*)(EGLDisplay, EGLConfig, EGLContext, const EGLint *))func)(dpy, config, share_context, attrib_list);
}

static EGLImageKHR egl_CreateDRMImageMESA(EGLDisplay dpy, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 16);
	if (func == NULL) return NULL;
	return ((EGLImageKHR (*)(EGLDisplay, const EGLint *))func)(dpy, attrib_list);
}

static EGLSyncNV egl_CreateFenceSyncNV(EGLDisplay dpy, EGLenum condition, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 17);
	if (func == NULL) return NULL;
	return ((EGLSyncNV (*)(EGLDisplay, EGLenum, const EGLint *))func)(dpy, condition, attrib_list);
}

static EGLImage egl_CreateImage(EGLDisplay dpy, EGLContext ctx, EGLenum target, EGLClientBuffer buffer, const EGLAttrib * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 18);
	if (func == NULL) return NULL;
	return ((EGLImage (*)(EGLDisplay, EGLContext, EGLenum, EGLClientBuffer, const EGLAttrib *))func)(dpy, ctx, target, buffer, attrib_list);
}

static EGLImageKHR egl_CreateImageKHR(EGLDisplay dpy, EGLContext ctx, EGLenum target, EGLClientBuffer buffer, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 19);
	if (func == NULL) return NULL;
	return ((EGLImageKHR (*)(EGLDisplay, EGLContext, EGLenum, EGLClientBuffer, const EGLint *))func)(dpy, ctx, target, buffer, attrib_list);
}

static EGLClientBuffer egl_CreateNativeClientBufferANDROID(const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(20);
	if (func == NULL) return NULL;
	return ((EGLClientBuffer (*)(const EGLint *))func)(attrib_list);
}

static EGLSurface egl_CreatePbufferFromClientBuffer(EGLDisplay dpy, EGLenum buftype, EGLClientBuffer buffer, EGLConfig config, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 21);
	if (func == NULL) return NULL;
	return ((EGLSurface (*)(EGLDisplay, EGLenum, EGLClientBuffer, EGLConfig, const EGLint *))func)(dpy, buftype, buffer, config, attrib_list);
}

static EGLSurface egl_CreatePbufferSurface(EGLDisplay dpy, EGLConfig config, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 22);
	if (func == NULL) return NULL;
	return ((EGLSurface (*)(EGLDisplay, EGLConfig, const EGLint *))func)(dpy, config, attrib_list);
}

static EGLSurface egl_CreatePixmapSurface(EGLDisplay dpy, EGLConfig config, EGLNativePixmapType pixmap, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 23);
	if (func == NULL) return NULL;
	return ((EGLSurface (*)(EGLDisplay, EGLConfig, EGLNativePixmapType, const EGLint *))func)(dpy, config, pixmap, attrib_list);
}

static EGLSurface egl_CreatePixmapSurfaceHI(EGLDisplay dpy, EGLConfig config, struct EGLClientPixmapHI * pixmap) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 24);
	if (func == NULL) return NULL;
	return ((EGLSurface (*)(EGLDisplay, EGLConfig, struct EGLClientPixmapHI *))func)(dpy, config, pixmap);
}

static EGLSurface egl_CreatePlatformPixmapSurface(EGLDisplay dpy, EGLConfig config, void * native_pixmap, const EGLAttrib * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 25);
	if (func == NULL) return NULL;
	return ((EGLSurface (*)(EGLDisplay, EGLConfig, void *, const EGLAttrib *))func)(dpy, config, native_pixmap, attrib_list);
}

static EGLSurface egl_CreatePlatformPixmapSurfaceEXT(EGLDisplay dpy, EGLConfig config, void * native_pixmap, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 26);
	if (func == NULL) return NULL;
	return ((EGLSurface (*)(EGLDisplay, EGLConfig, void *, const EGLint *))func)(dpy, config, native_pixmap, attrib_list);
}

static EGLSurface egl_CreatePlatformWindowSurface(EGLDisplay dpy, EGLConfig config, void * native_window, const EGLAttrib * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 27);
	if (func == NULL) return NULL;
	return ((EGLSurface (*)(EGLDisplay, EGLConfig, void *, const EGLAttrib *))func)(dpy, config, native_window, attrib_list);
}

static EGLSurface egl_CreatePlatformWindowSurfaceEXT(EGLDisplay dpy, EGLConfig config, void * native_window, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 28);
	if (func == NULL) return NULL;
	return ((EGLSurface (*)(EGLDisplay, EGLConfig, void *, const EGLint *))func)(dpy, config, native_window, attrib_list);
}

static EGLStreamKHR egl_CreateStreamAttribKHR(EGLDisplay dpy, const EGLAttrib * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 29);
	if (func == NULL) return NULL;
	return ((EGLStreamKHR (*)(EGLDisplay, const EGLAttrib *))func)(dpy, attrib_list);
}

static EGLStreamKHR egl_CreateStreamFromFileDescriptorKHR(EGLDisplay dpy, EGLNativeFileDescriptorKHR file_descriptor) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 30);
	if (func == NULL) return NULL;
	return ((EGLStreamKHR (*)(EGLDisplay, EGLNativeFileDescriptorKHR))func)(dpy, file_descriptor);
}

static EGLStreamKHR egl_CreateStreamKHR(EGLDisplay dpy, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 31);
	if (func == NULL) return NULL;
	return ((EGLStreamKHR (*)(EGLDisplay, const EGLint *))func)(dpy, attrib_list);
}

static EGLSurface egl_CreateStreamProducerSurfaceKHR(EGLDisplay dpy, EGLConfig config, EGLStreamKHR stream, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 32);
	if (func == NULL) return NULL;
	return ((EGLSurface (*)(EGLDisplay, EGLConfig, EGLStreamKHR, const EGLint *))func)(dpy, config, stream, attrib_list);
}

static EGLSyncKHR egl_CreateStreamSyncNV(EGLDisplay dpy, EGLStreamKHR stream, EGLenum type, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 33);
	if (func == NULL) return NULL;
	return ((EGLSyncKHR (*)(EGLDisplay, EGLStreamKHR, EGLenum, const EGLint *))func)(dpy, stream, type, attrib_list);
}

static EGLSync egl_CreateSync(EGLDisplay dpy, EGLenum type, const EGLAttrib * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 34);
	if (func == NULL) return NULL;
	return ((EGLSync (*)(EGLDisplay, EGLenum, const EGLAttrib *))func)(dpy, type, attrib_list);
}

static EGLSyncKHR egl_CreateSync64KHR(EGLDisplay dpy, EGLenum type, const EGLAttribKHR * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 35);
	if (func == NULL) return NULL;
	return ((EGLSyncKHR (*)(EGLDisplay, EGLenum, const EGLAttribKHR *))func)(dpy, type, attrib_list);
}

static EGLSyncKHR egl_CreateSyncKHR(EGLDisplay dpy, EGLenum type, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 36);
	if (func == NULL) return NULL;
	return ((EGLSyncKHR (*)(EGLDisplay, EGLenum, const EGLint *))func)(dpy, type, attrib_list);
}

static struct wl_buffer * egl_CreateWaylandBufferFromImageWL(EGLDisplay dpy, EGLImageKHR image) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 37);
	if (func == NULL) return NULL;
	return ((struct wl_buffer * (*)(EGLDisplay, EGLImageKHR))func)(dpy, image);
}

static EGLSurface egl_CreateWindowSurface(EGLDisplay dpy, EGLConfig config, EGLNativeWindowType win, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 38);
	if (func == NULL) return NULL;
	return ((EGLSurface (*)(EGLDisplay, EGLConfig, EGLNativeWindowType, const EGLint *))func)(dpy, config, win, attrib_list);
}

static EGLint egl_DebugMessageControlKHR(EGLDEBUGPROCKHR callback, const EGLAttrib * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(39);
	if (func == NULL) return (0);
	return ((EGLint (*)(EGLDEBUGPROCKHR, const EGLAttrib *))func)(callback, attrib_list);
}

static EGLBoolean egl_DestroyContext(EGLDisplay dpy, EGLContext ctx) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 40);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLContext))func)(dpy, ctx);
}

static EGLBoolean egl_DestroyDisplayEXT(EGLDisplay dpy) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 41);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay))func)(dpy);
}

static EGLBoolean egl_DestroyImage(EGLDisplay dpy, EGLImage image) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 42);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLImage))func)(dpy, image);
}

static EGLBoolean egl_DestroyImageKHR(EGLDisplay dpy, EGLImageKHR image) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 43);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLImageKHR))func)(dpy, image);
}

static EGLBoolean egl_DestroyStreamKHR(EGLDisplay dpy, EGLStreamKHR stream) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 44);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR))func)(dpy, stream);
}

static EGLBoolean egl_DestroySurface(EGLDisplay dpy, EGLSurface surface) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 45);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface))func)(dpy, surface);
}

static EGLBoolean egl_DestroySync(EGLDisplay dpy, EGLSync sync) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 46);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSync))func)(dpy, sync);
}

static EGLBoolean egl_DestroySyncKHR(EGLDisplay dpy, EGLSyncKHR sync) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 47);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSyncKHR))func)(dpy, sync);
}

static EGLBoolean egl_DestroySyncNV(EGLSyncNV sync) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(48);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLSyncNV))func)(sync);
}

static EGLint egl_DupNativeFenceFDANDROID(EGLDisplay dpy, EGLSyncKHR sync) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 49);
	if (func == NULL) return (0);
	return ((EGLint (*)(EGLDisplay, EGLSyncKHR))func)(dpy, sync);
}

static EGLBoolean egl_ExportDMABUFImageMESA(EGLDisplay dpy, EGLImageKHR image, int * fds, EGLint * strides, EGLint * offsets) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 50);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLImageKHR, int *, EGLint *, EGLint *))func)(dpy, image, fds, strides, offsets);
}

static EGLBoolean egl_ExportDMABUFImageQueryMESA(EGLDisplay dpy, EGLImageKHR image, int * fourcc, int * num_planes, EGLuint64KHR * modifiers) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 51);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLImageKHR, int *, int *, EGLuint64KHR *))func)(dpy, image, fourcc, num_planes, modifiers);
}

static EGLBoolean egl_ExportDRMImageMESA(EGLDisplay dpy, EGLImageKHR image, EGLint * name, EGLint * handle, EGLint * stride) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 52);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLImageKHR, EGLint *, EGLint *, EGLint *))func)(dpy, image, name, handle, stride);
}

static EGLBoolean egl_FenceNV(EGLSyncNV sync) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(53);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLSyncNV))func)(sync);
}

static EGLBoolean egl_GetCompositorTimingANDROID(EGLDisplay dpy, EGLSurface surface, EGLint numTimestamps, const EGLint * names, EGLnsecsANDROID * values) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 54);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLint, const EGLint *, EGLnsecsANDROID *))func)(dpy, surface, numTimestamps, names, values);
}

static EGLBoolean egl_GetCompositorTimingSupportedANDROID(EGLDisplay dpy, EGLSurface surface, EGLint name) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 55);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLint))func)(dpy, surface, name);
}

static EGLBoolean egl_GetConfigAttrib(EGLDisplay dpy, EGLConfig config, EGLint attribute, EGLint * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 56);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLConfig, EGLint, EGLint *))func)(dpy, config, attribute, value);
}

static EGLBoolean egl_GetConfigs(EGLDisplay dpy, EGLConfig * configs, EGLint config_size, EGLint * num_config) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 57);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLConfig *, EGLint, EGLint *))func)(dpy, configs, config_size, num_config);
}

static EGLDisplay egl_GetDisplay(EGLNativeDisplayType display_id) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(58);
	if (func == NULL) return NULL;
	return ((EGLDisplay (*)(EGLNativeDisplayType))func)(display_id);
}

static char * egl_GetDisplayDriverConfig(EGLDisplay dpy) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 59);
	if (func == NULL) return NULL;
	return ((char * (*)(EGLDisplay))func)(dpy);
}

static const char * egl_GetDisplayDriverName(EGLDisplay dpy) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 60);
	if (func == NULL) return NULL;
	return ((const char * (*)(EGLDisplay))func)(dpy);
}

static EGLBoolean egl_GetFrameTimestampSupportedANDROID(EGLDisplay dpy, EGLSurface surface, EGLint timestamp) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 61);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLint))func)(dpy, surface, timestamp);
}

static EGLBoolean egl_GetFrameTimestampsANDROID(EGLDisplay dpy, EGLSurface surface, EGLuint64KHR frameId, EGLint numTimestamps, const EGLint * timestamps, EGLnsecsANDROID * values) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 62);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLuint64KHR, EGLint, const EGLint *, EGLnsecsANDROID *))func)(dpy, surface, frameId, numTimestamps, timestamps, values);
}

static EGLBoolean egl_GetMscRateANGLE(EGLDisplay dpy, EGLSurface surface, EGLint * numerator, EGLint * denominator) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 63);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLint *, EGLint *))func)(dpy, surface, numerator, denominator);
}

static EGLClientBuffer egl_GetNativeClientBufferANDROID(const struct AHardwareBuffer * buffer) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(64);
	if (func == NULL) return NULL;
	return ((EGLClientBuffer (*)(const struct AHardwareBuffer *))func)(buffer);
}

static EGLBoolean egl_GetNextFrameIdANDROID(EGLDisplay dpy, EGLSurface surface, EGLuint64KHR * frameId) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 65);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLuint64KHR *))func)(dpy, surface, frameId);
}

static EGLBoolean egl_GetOutputLayersEXT(EGLDisplay dpy, const EGLAttrib * attrib_list, EGLOutputLayerEXT * layers, EGLint max_layers, EGLint * num_layers) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 66);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, const EGLAttrib *, EGLOutputLayerEXT *, EGLint, EGLint *))func)(dpy, attrib_list, layers, max_layers, num_layers);
}

static EGLBoolean egl_GetOutputPortsEXT(EGLDisplay dpy, const EGLAttrib * attrib_list, EGLOutputPortEXT * ports, EGLint max_ports, EGLint * num_ports) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 67);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, const EGLAttrib *, EGLOutputPortEXT *, EGLint, EGLint *))func)(dpy, attrib_list, ports, max_ports, num_ports);
}

static EGLNativeFileDescriptorKHR egl_GetStreamFileDescriptorKHR(EGLDisplay dpy, EGLStreamKHR stream) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 68);
	if (func == NULL) return (0);
	return ((EGLNativeFileDescriptorKHR (*)(EGLDisplay, EGLStreamKHR))func)(dpy, stream);
}

static EGLBoolean egl_GetSyncAttrib(EGLDisplay dpy, EGLSync sync, EGLint attribute, EGLAttrib * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 69);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSync, EGLint, EGLAttrib *))func)(dpy, sync, attribute, value);
}

static EGLBoolean egl_GetSyncAttribKHR(EGLDisplay dpy, EGLSyncKHR sync, EGLint attribute, EGLint * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 70);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSyncKHR, EGLint, EGLint *))func)(dpy, sync, attribute, value);
}

static EGLBoolean egl_GetSyncAttribNV(EGLSyncNV sync, EGLint attribute, EGLint * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(71);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLSyncNV, EGLint, EGLint *))func)(sync, attribute, value);
}

static EGLuint64NV egl_GetSystemTimeFrequencyNV(void) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(72);
	if (func == NULL) return (0);
	return ((EGLuint64NV (*)(void))func)();
}

static EGLuint64NV egl_GetSystemTimeNV(void) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(73);
	if (func == NULL) return (0);
	return ((EGLuint64NV (*)(void))func)();
}

static EGLBoolean egl_Initialize(EGLDisplay dpy, EGLint * major, EGLint * minor) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 74);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLint *, EGLint *))func)(dpy, major, minor);
}

static EGLint egl_LabelObjectKHR(EGLDisplay display, EGLenum objectType, EGLObjectKHR object, EGLLabelKHR label) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 75);
	if (func == NULL) return (0);
	return ((EGLint (*)(EGLDisplay, EGLenum, EGLObjectKHR, EGLLabelKHR))func)(display, objectType, object, label);
}

static EGLBoolean egl_LockSurfaceKHR(EGLDisplay dpy, EGLSurface surface, const EGLint * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 76);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, const EGLint *))func)(dpy, surface, attrib_list);
}

static EGLBoolean egl_MakeCurrent(EGLDisplay dpy, EGLSurface draw, EGLSurface read, EGLContext ctx) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 77);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLSurface, EGLContext))func)(dpy, draw, read, ctx);
}

static EGLBoolean egl_OutputLayerAttribEXT(EGLDisplay dpy, EGLOutputLayerEXT layer, EGLint attribute, EGLAttrib value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 78);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLOutputLayerEXT, EGLint, EGLAttrib))func)(dpy, layer, attribute, value);
}

static EGLBoolean egl_OutputPortAttribEXT(EGLDisplay dpy, EGLOutputPortEXT port, EGLint attribute, EGLAttrib value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 79);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLOutputPortEXT, EGLint, EGLAttrib))func)(dpy, port, attribute, value);
}

static EGLBoolean egl_PostSubBufferNV(EGLDisplay dpy, EGLSurface surface, EGLint x, EGLint y, EGLint width, EGLint height) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 80);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLint, EGLint, EGLint, EGLint))func)(dpy, surface, x, y, width, height);
}

static EGLBoolean egl_PresentationTimeANDROID(EGLDisplay dpy, EGLSurface surface, EGLnsecsANDROID time) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 81);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLnsecsANDROID))func)(dpy, surface, time);
}

static EGLBoolean egl_QueryContext(EGLDisplay dpy, EGLContext ctx, EGLint attribute, EGLint * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 82);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLContext, EGLint, EGLint *))func)(dpy, ctx, attribute, value);
}

static EGLBoolean egl_QueryDebugKHR(EGLint attribute, EGLAttrib * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(83);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLint, EGLAttrib *))func)(attribute, value);
}

static EGLBoolean egl_QueryDeviceAttribEXT(EGLDeviceEXT device, EGLint attribute, EGLAttrib * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(84);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDeviceEXT, EGLint, EGLAttrib *))func)(device, attribute, value);
}

static EGLBoolean egl_QueryDeviceBinaryEXT(EGLDeviceEXT device, EGLint name, EGLint max_size, void * value, EGLint * size) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(85);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDeviceEXT, EGLint, EGLint, void *, EGLint *))func)(device, name, max_size, value, size);
}

static const char * egl_QueryDeviceStringEXT(EGLDeviceEXT device, EGLint name) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(86);
	if (func == NULL) return NULL;
	return ((const char * (*)(EGLDeviceEXT, EGLint))func)(device, name);
}

static EGLBoolean egl_QueryDevicesEXT(EGLint max_devices, EGLDeviceEXT * devices, EGLint * num_devices) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(87);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLint, EGLDeviceEXT *, EGLint *))func)(max_devices, devices, num_devices);
}

static EGLBoolean egl_QueryDisplayAttribEXT(EGLDisplay dpy, EGLint attribute, EGLAttrib * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 88);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLint, EGLAttrib *))func)(dpy, attribute, value);
}

static EGLBoolean egl_QueryDisplayAttribKHR(EGLDisplay dpy, EGLint name, EGLAttrib * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 89);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLint, EGLAttrib *))func)(dpy, name, value);
}

static EGLBoolean egl_QueryDisplayAttribNV(EGLDisplay dpy, EGLint attribute, EGLAttrib * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 90);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLint, EGLAttrib *))func)(dpy, attribute, value);
}

static EGLBoolean egl_QueryDmaBufFormatsEXT(EGLDisplay dpy, EGLint max_formats, EGLint * formats, EGLint * num_formats) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 91);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLint, EGLint *, EGLint *))func)(dpy, max_formats, formats, num_formats);
}

static EGLBoolean egl_QueryDmaBufModifiersEXT(EGLDisplay dpy, EGLint format, EGLint max_modifiers, EGLuint64KHR * modifiers, EGLBoolean * external_only, EGLint * num_modifiers) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 92);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLint, EGLint, EGLuint64KHR *, EGLBoolean *, EGLint *))func)(dpy, format, max_modifiers, modifiers, external_only, num_modifiers);
}

static EGLBoolean egl_QueryNativeDisplayNV(EGLDisplay dpy, EGLNativeDisplayType * display_id) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 93);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLNativeDisplayType *))func)(dpy, display_id);
}

static EGLBoolean egl_QueryNativePixmapNV(EGLDisplay dpy, EGLSurface surf, EGLNativePixmapType * pixmap) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 94);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLNativePixmapType *))func)(dpy, surf, pixmap);
}

static EGLBoolean egl_QueryNativeWindowNV(EGLDisplay dpy, EGLSurface surf, EGLNativeWindowType * window) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 95);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLNativeWindowType *))func)(dpy, surf, window);
}

static EGLBoolean egl_QueryOutputLayerAttribEXT(EGLDisplay dpy, EGLOutputLayerEXT layer, EGLint attribute, EGLAttrib * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 96);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLOutputLayerEXT, EGLint, EGLAttrib *))func)(dpy, layer, attribute, value);
}

static const char * egl_QueryOutputLayerStringEXT(EGLDisplay dpy, EGLOutputLayerEXT layer, EGLint name) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 97);
	if (func == NULL) return NULL;
	return ((const char * (*)(EGLDisplay, EGLOutputLayerEXT, EGLint))func)(dpy, layer, name);
}

static EGLBoolean egl_QueryOutputPortAttribEXT(EGLDisplay dpy, EGLOutputPortEXT port, EGLint attribute, EGLAttrib * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 98);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLOutputPortEXT, EGLint, EGLAttrib *))func)(dpy, port, attribute, value);
}

static const char * egl_QueryOutputPortStringEXT(EGLDisplay dpy, EGLOutputPortEXT port, EGLint name) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 99);
	if (func == NULL) return NULL;
	return ((const char * (*)(EGLDisplay, EGLOutputPortEXT, EGLint))func)(dpy, port, name);
}

static EGLBoolean egl_QueryStreamAttribKHR(EGLDisplay dpy, EGLStreamKHR stream, EGLenum attribute, EGLAttrib * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 100);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, EGLenum, EGLAttrib *))func)(dpy, stream, attribute, value);
}

static EGLint egl_QueryStreamConsumerEventNV(EGLDisplay dpy, EGLStreamKHR stream, EGLTime timeout, EGLenum * event, EGLAttrib * aux) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 101);
	if (func == NULL) return (0);
	return ((EGLint (*)(EGLDisplay, EGLStreamKHR, EGLTime, EGLenum *, EGLAttrib *))func)(dpy, stream, timeout, event, aux);
}

static EGLBoolean egl_QueryStreamKHR(EGLDisplay dpy, EGLStreamKHR stream, EGLenum attribute, EGLint * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 102);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, EGLenum, EGLint *))func)(dpy, stream, attribute, value);
}

static EGLBoolean egl_QueryStreamMetadataNV(EGLDisplay dpy, EGLStreamKHR stream, EGLenum name, EGLint n, EGLint offset, EGLint size, void * data) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 103);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, EGLenum, EGLint, EGLint, EGLint, void *))func)(dpy, stream, name, n, offset, size, data);
}

static EGLBoolean egl_QueryStreamTimeKHR(EGLDisplay dpy, EGLStreamKHR stream, EGLenum attribute, EGLTimeKHR * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 104);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, EGLenum, EGLTimeKHR *))func)(dpy, stream, attribute, value);
}

static EGLBoolean egl_QueryStreamu64KHR(EGLDisplay dpy, EGLStreamKHR stream, EGLenum attribute, EGLuint64KHR * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 105);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, EGLenum, EGLuint64KHR *))func)(dpy, stream, attribute, value);
}

static EGLBoolean egl_QuerySupportedCompressionRatesEXT(EGLDisplay dpy, EGLConfig config, const EGLAttrib * attrib_list, EGLint * rates, EGLint rate_size, EGLint * num_rates) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 106);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLConfig, const EGLAttrib *, EGLint *, EGLint, EGLint *))func)(dpy, config, attrib_list, rates, rate_size, num_rates);
}

static EGLBoolean egl_QuerySurface(EGLDisplay dpy, EGLSurface surface, EGLint attribute, EGLint * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 107);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLint, EGLint *))func)(dpy, surface, attribute, value);
}

static EGLBoolean egl_QuerySurface64KHR(EGLDisplay dpy, EGLSurface surface, EGLint attribute, EGLAttribKHR * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 108);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLint, EGLAttribKHR *))func)(dpy, surface, attribute, value);
}

static EGLBoolean egl_QuerySurfacePointerANGLE(EGLDisplay dpy, EGLSurface surface, EGLint attribute, void ** value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 109);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLint, void **))func)(dpy, surface, attribute, value);
}

static EGLBoolean egl_QueryWaylandBufferWL(EGLDisplay dpy, struct wl_resource * buffer, EGLint attribute, EGLint * value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 110);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, struct wl_resource *, EGLint, EGLint *))func)(dpy, buffer, attribute, value);
}

static EGLBoolean egl_ReleaseTexImage(EGLDisplay dpy, EGLSurface surface, EGLint buffer) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 111);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLint))func)(dpy, surface, buffer);
}

static EGLBoolean egl_ResetStreamNV(EGLDisplay dpy, EGLStreamKHR stream) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 112);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR))func)(dpy, stream);
}

static void egl_SetBlobCacheFuncsANDROID(EGLDisplay dpy, EGLSetBlobFuncANDROID set, EGLGetBlobFuncANDROID get) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 113);
	if (func == NULL) return;
	((void (*)(EGLDisplay, EGLSetBlobFuncANDROID, EGLGetBlobFuncANDROID))func)(dpy, set, get);
}

static EGLBoolean egl_SetDamageRegionKHR(EGLDisplay dpy, EGLSurface surface, EGLint * rects, EGLint n_rects) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 114);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLint *, EGLint))func)(dpy, surface, rects, n_rects);
}

static EGLBoolean egl_SetStreamAttribKHR(EGLDisplay dpy, EGLStreamKHR stream, EGLenum attribute, EGLAttrib value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 115);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, EGLenum, EGLAttrib))func)(dpy, stream, attribute, value);
}

static EGLBoolean egl_SetStreamMetadataNV(EGLDisplay dpy, EGLStreamKHR stream, EGLint n, EGLint offset, EGLint size, const void * data) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 116);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, EGLint, EGLint, EGLint, const void *))func)(dpy, stream, n, offset, size, data);
}

static EGLBoolean egl_SignalSyncKHR(EGLDisplay dpy, EGLSyncKHR sync, EGLenum mode) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 117);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSyncKHR, EGLenum))func)(dpy, sync, mode);
}

static EGLBoolean egl_SignalSyncNV(EGLSyncNV sync, EGLenum mode) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(118);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLSyncNV, EGLenum))func)(sync, mode);
}

static EGLBoolean egl_StreamAcquireImageNV(EGLDisplay dpy, EGLStreamKHR stream, EGLImage * pImage, EGLSync sync) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 119);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, EGLImage *, EGLSync))func)(dpy, stream, pImage, sync);
}

static EGLBoolean egl_StreamAttribKHR(EGLDisplay dpy, EGLStreamKHR stream, EGLenum attribute, EGLint value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 120);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, EGLenum, EGLint))func)(dpy, stream, attribute, value);
}

static EGLBoolean egl_StreamConsumerAcquireAttribKHR(EGLDisplay dpy, EGLStreamKHR stream, const EGLAttrib * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 121);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, const EGLAttrib *))func)(dpy, stream, attrib_list);
}

static EGLBoolean egl_StreamConsumerAcquireKHR(EGLDisplay dpy, EGLStreamKHR stream) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 122);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR))func)(dpy, stream);
}

static EGLBoolean egl_StreamConsumerGLTextureExternalAttribsNV(EGLDisplay dpy, EGLStreamKHR stream, const EGLAttrib * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 123);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, const EGLAttrib *))func)(dpy, stream, attrib_list);
}

static EGLBoolean egl_StreamConsumerGLTextureExternalKHR(EGLDisplay dpy, EGLStreamKHR stream) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 124);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR))func)(dpy, stream);
}

static EGLBoolean egl_StreamConsumerOutputEXT(EGLDisplay dpy, EGLStreamKHR stream, EGLOutputLayerEXT layer) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 125);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, EGLOutputLayerEXT))func)(dpy, stream, layer);
}

static EGLBoolean egl_StreamConsumerReleaseAttribKHR(EGLDisplay dpy, EGLStreamKHR stream, const EGLAttrib * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 126);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, const EGLAttrib *))func)(dpy, stream, attrib_list);
}

static EGLBoolean egl_StreamConsumerReleaseKHR(EGLDisplay dpy, EGLStreamKHR stream) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 127);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR))func)(dpy, stream);
}

static EGLBoolean egl_StreamFlushNV(EGLDisplay dpy, EGLStreamKHR stream) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 128);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR))func)(dpy, stream);
}

static EGLBoolean egl_StreamImageConsumerConnectNV(EGLDisplay dpy, EGLStreamKHR stream, EGLint num_modifiers, const EGLuint64KHR * modifiers, const EGLAttrib * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 129);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, EGLint, const EGLuint64KHR *, const EGLAttrib *))func)(dpy, stream, num_modifiers, modifiers, attrib_list);
}

static EGLBoolean egl_StreamReleaseImageNV(EGLDisplay dpy, EGLStreamKHR stream, EGLImage image, EGLSync sync) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 130);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLStreamKHR, EGLImage, EGLSync))func)(dpy, stream, image, sync);
}

static EGLBoolean egl_SurfaceAttrib(EGLDisplay dpy, EGLSurface surface, EGLint attribute, EGLint value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 131);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLint, EGLint))func)(dpy, surface, attribute, value);
}

static EGLBoolean egl_SwapBuffers(EGLDisplay dpy, EGLSurface surface) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 132);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface))func)(dpy, surface);
}

static EGLBoolean egl_SwapBuffersRegion2NOK(EGLDisplay dpy, EGLSurface surface, EGLint numRects, const EGLint * rects) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 133);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLint, const EGLint *))func)(dpy, surface, numRects, rects);
}

static EGLBoolean egl_SwapBuffersRegionNOK(EGLDisplay dpy, EGLSurface surface, EGLint numRects, const EGLint * rects) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 134);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, EGLint, const EGLint *))func)(dpy, surface, numRects, rects);
}

static EGLBoolean egl_SwapBuffersWithDamageEXT(EGLDisplay dpy, EGLSurface surface, const EGLint * rects, EGLint n_rects) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 135);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, const EGLint *, EGLint))func)(dpy, surface, rects, n_rects);
}

static EGLBoolean egl_SwapBuffersWithDamageKHR(EGLDisplay dpy, EGLSurface surface, const EGLint * rects, EGLint n_rects) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 136);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface, const EGLint *, EGLint))func)(dpy, surface, rects, n_rects);
}

static EGLBoolean egl_SwapInterval(EGLDisplay dpy, EGLint interval) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 137);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLint))func)(dpy, interval);
}

static EGLBoolean egl_Terminate(EGLDisplay dpy) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 138);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay))func)(dpy);
}

static EGLBoolean egl_UnbindWaylandDisplayWL(EGLDisplay dpy, struct wl_display * display) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 139);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, struct wl_display *))func)(dpy, display);
}

static EGLBoolean egl_UnlockSurfaceKHR(EGLDisplay dpy, EGLSurface surface) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 140);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSurface))func)(dpy, surface);
}

static EGLBoolean egl_UnsignalSyncEXT(EGLDisplay dpy, EGLSync sync, const EGLAttrib * attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 141);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSync, const EGLAttrib *))func)(dpy, sync, attrib_list);
}

static EGLBoolean egl_WaitClient(void) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(142);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(void))func)();
}

static EGLBoolean egl_WaitGL(void) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(143);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(void))func)();
}

static EGLBoolean egl_WaitNative(EGLint engine) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_current(144);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLint))func)(engine);
}

static EGLBoolean egl_WaitSync(EGLDisplay dpy, EGLSync sync, EGLint flags) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 145);
	if (func == NULL) return (0);
	return ((EGLBoolean (*)(EGLDisplay, EGLSync, EGLint))func)(dpy, sync, flags);
}

static EGLint egl_WaitSyncKHR(EGLDisplay dpy, EGLSyncKHR sync, EGLint flags) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(dpy, 146);
	if (func == NULL) return (0);
	return ((EGLint (*)(EGLDisplay, EGLSyncKHR, EGLint))func)(dpy, sync, flags);
}

const char *const __EGL_DISPATCH_FUNC_NAMES[] = {
	"eglBindTexImage",
	"eglBindWaylandDisplayWL",
	"eglChooseConfig",
	"eglClientSignalSyncEXT",
	"eglClientWaitSync",
	"eglClientWaitSyncKHR",
	"eglClientWaitSyncNV",
	"eglCompositorBindTexWindowEXT",
	"eglCompositorSetContextAttributesEXT",
	"eglCompositorSetContextListEXT",
	"eglCompositorSetSizeEXT",
	"eglCompositorSetWindowAttributesEXT",
	"eglCompositorSetWindowListEXT",
	"eglCompositorSwapPolicyEXT",
	"eglCopyBuffers",
	"eglCreateContext",
	"eglCreateDRMImageMESA",
	"eglCreateFenceSyncNV",
	"eglCreateImage",
	"eglCreateImageKHR",
	"eglCreateNativeClientBufferANDROID",
	"eglCreatePbufferFromClientBuffer",
	"eglCreatePbufferSurface",
	"eglCreatePixmapSurface",
	"eglCreatePixmapSurfaceHI",
	"eglCreatePlatformPixmapSurface",
	"eglCreatePlatformPixmapSurfaceEXT",
	"eglCreatePlatformWindowSurface",
	"eglCreatePlatformWindowSurfaceEXT",
	"eglCreateStreamAttribKHR",
	"eglCreateStreamFromFileDescriptorKHR",
	"eglCreateStreamKHR",
	"eglCreateStreamProducerSurfaceKHR",
	"eglCreateStreamSyncNV",
	"eglCreateSync",
	"eglCreateSync64KHR",
	"eglCreateSyncKHR",
	"eglCreateWaylandBufferFromImageWL",
	"eglCreateWindowSurface",
	"eglDebugMessageControlKHR",
	"eglDestroyContext",
	"eglDestroyDisplayEXT",
	"eglDestroyImage",
	"eglDestroyImageKHR",
	"eglDestroyStreamKHR",
	"eglDestroySurface",
	"eglDestroySync",
	"eglDestroySyncKHR",
	"eglDestroySyncNV",
	"eglDupNativeFenceFDANDROID",
	"eglExportDMABUFImageMESA",
	"eglExportDMABUFImageQueryMESA",
	"eglExportDRMImageMESA",
	"eglFenceNV",
	"eglGetCompositorTimingANDROID",
	"eglGetCompositorTimingSupportedANDROID",
	"eglGetConfigAttrib",
	"eglGetConfigs",
	"eglGetDisplay",
	"eglGetDisplayDriverConfig",
	"eglGetDisplayDriverName",
	"eglGetFrameTimestampSupportedANDROID",
	"eglGetFrameTimestampsANDROID",
	"eglGetMscRateANGLE",
	"eglGetNativeClientBufferANDROID",
	"eglGetNextFrameIdANDROID",
	"eglGetOutputLayersEXT",
	"eglGetOutputPortsEXT",
	"eglGetStreamFileDescriptorKHR",
	"eglGetSyncAttrib",
	"eglGetSyncAttribKHR",
	"eglGetSyncAttribNV",
	"eglGetSystemTimeFrequencyNV",
	"eglGetSystemTimeNV",
	"eglInitialize",
	"eglLabelObjectKHR",
	"eglLockSurfaceKHR",
	"eglMakeCurrent",
	"eglOutputLayerAttribEXT",
	"eglOutputPortAttribEXT",
	"eglPostSubBufferNV",
	"eglPresentationTimeANDROID",
	"eglQueryContext",
	"eglQueryDebugKHR",
	"eglQueryDeviceAttribEXT",
	"eglQueryDeviceBinaryEXT",
	"eglQueryDeviceStringEXT",
	"eglQueryDevicesEXT",
	"eglQueryDisplayAttribEXT",
	"eglQueryDisplayAttribKHR",
	"eglQueryDisplayAttribNV",
	"eglQueryDmaBufFormatsEXT",
	"eglQueryDmaBufModifiersEXT",
	"eglQueryNativeDisplayNV",
	"eglQueryNativePixmapNV",
	"eglQueryNativeWindowNV",
	"eglQueryOutputLayerAttribEXT",
	"eglQueryOutputLayerStringEXT",
	"eglQueryOutputPortAttribEXT",
	"eglQueryOutputPortStringEXT",
	"eglQueryStreamAttribKHR",
	"eglQueryStreamConsumerEventNV",
	"eglQueryStreamKHR",
	"eglQueryStreamMetadataNV",
	"eglQueryStreamTimeKHR",
	"eglQueryStreamu64KHR",
	"eglQuerySupportedCompressionRatesEXT",
	"eglQuerySurface",
	"eglQuerySurface64KHR",
	"eglQuerySurfacePointerANGLE",
	"eglQueryWaylandBufferWL",
	"eglReleaseTexImage",
	"eglResetStreamNV",
	"eglSetBlobCacheFuncsANDROID",
	"eglSetDamageRegionKHR",
	"eglSetStreamAttribKHR",
	"eglSetStreamMetadataNV",
	"eglSignalSyncKHR",
	"eglSignalSyncNV",
	"eglStreamAcquireImageNV",
	"eglStreamAttribKHR",
	"eglStreamConsumerAcquireAttribKHR",
	"eglStreamConsumerAcquireKHR",
	"eglStreamConsumerGLTextureExternalAttribsNV",
	"eglStreamConsumerGLTextureExternalKHR",
	"eglStreamConsumerOutputEXT",
	"eglStreamConsumerReleaseAttribKHR",
	"eglStreamConsumerReleaseKHR",
	"eglStreamFlushNV",
	"eglStreamImageConsumerConnectNV",
	"eglStreamReleaseImageNV",
	"eglSurfaceAttrib",
	"eglSwapBuffers",
	"eglSwapBuffersRegion2NOK",
	"eglSwapBuffersRegionNOK",
	"eglSwapBuffersWithDamageEXT",
	"eglSwapBuffersWithDamageKHR",
	"eglSwapInterval",
	"eglTerminate",
	"eglUnbindWaylandDisplayWL",
	"eglUnlockSurfaceKHR",
	"eglUnsignalSyncEXT",
	"eglWaitClient",
	"eglWaitGL",
	"eglWaitNative",
	"eglWaitSync",
	"eglWaitSyncKHR",
};
int __EGL_DISPATCH_FUNC_INDICES[__EGL_DISPATCH_COUNT + 1];
const __eglMustCastToProperFunctionPointerType __EGL_DISPATCH_FUNCS[] = {
	(__eglMustCastToProperFunctionPointerType)egl_BindTexImage,
	(__eglMustCastToProperFunctionPointerType)egl_BindWaylandDisplayWL,
	(__eglMustCastToProperFunctionPointerType)egl_ChooseConfig,
	(__eglMustCastToProperFunctionPointerType)egl_ClientSignalSyncEXT,
	(__eglMustCastToProperFunctionPointerType)egl_ClientWaitSync,
	(__eglMustCastToProperFunctionPointerType)egl_ClientWaitSyncKHR,
	(__eglMustCastToProperFunctionPointerType)egl_ClientWaitSyncNV,
	(__eglMustCastToProperFunctionPointerType)egl_CompositorBindTexWindowEXT,
	(__eglMustCastToProperFunctionPointerType)egl_CompositorSetContextAttributesEXT,
	(__eglMustCastToProperFunctionPointerType)egl_CompositorSetContextListEXT,
	(__eglMustCastToProperFunctionPointerType)egl_CompositorSetSizeEXT,
	(__eglMustCastToProperFunctionPointerType)egl_CompositorSetWindowAttributesEXT,
	(__eglMustCastToProperFunctionPointerType)egl_CompositorSetWindowListEXT,
	(__eglMustCastToProperFunctionPointerType)egl_CompositorSwapPolicyEXT,
	(__eglMustCastToProperFunctionPointerType)egl_CopyBuffers,
	(__eglMustCastToProperFunctionPointerType)egl_CreateContext,
	(__eglMustCastToProperFunctionPointerType)egl_CreateDRMImageMESA,
	(__eglMustCastToProperFunctionPointerType)egl_CreateFenceSyncNV,
	(__eglMustCastToProperFunctionPointerType)egl_CreateImage,
	(__eglMustCastToProperFunctionPointerType)egl_CreateImageKHR,
	(__eglMustCastToProperFunctionPointerType)egl_CreateNativeClientBufferANDROID,
	(__eglMustCastToProperFunctionPointerType)egl_CreatePbufferFromClientBuffer,
	(__eglMustCastToProperFunctionPointerType)egl_CreatePbufferSurface,
	(__eglMustCastToProperFunctionPointerType)egl_CreatePixmapSurface,
	(__eglMustCastToProperFunctionPointerType)egl_CreatePixmapSurfaceHI,
	(__eglMustCastToProperFunctionPointerType)egl_CreatePlatformPixmapSurface,
	(__eglMustCastToProperFunctionPointerType)egl_CreatePlatformPixmapSurfaceEXT,
	(__eglMustCastToProperFunctionPointerType)egl_CreatePlatformWindowSurface,
	(__eglMustCastToProperFunctionPointerType)egl_CreatePlatformWindowSurfaceEXT,
	(__eglMustCastToProperFunctionPointerType)egl_CreateStreamAttribKHR,
	(__eglMustCastToProperFunctionPointerType)egl_CreateStreamFromFileDescriptorKHR,
	(__eglMustCastToProperFunctionPointerType)egl_CreateStreamKHR,
	(__eglMustCastToProperFunctionPointerType)egl_CreateStreamProducerSurfaceKHR,
	(__eglMustCastToProperFunctionPointerType)egl_CreateStreamSyncNV,
	(__eglMustCastToProperFunctionPointerType)egl_CreateSync,
	(__eglMustCastToProperFunctionPointerType)egl_CreateSync64KHR,
	(__eglMustCastToProperFunctionPointerType)egl_CreateSyncKHR,
	(__eglMustCastToProperFunctionPointerType)egl_CreateWaylandBufferFromImageWL,
	(__eglMustCastToProperFunctionPointerType)egl_CreateWindowSurface,
	(__eglMustCastToProperFunctionPointerType)egl_DebugMessageControlKHR,
	(__eglMustCastToProperFunctionPointerType)egl_DestroyContext,
	(__eglMustCastToProperFunctionPointerType)egl_DestroyDisplayEXT,
	(__eglMustCastToProperFunctionPointerType)egl_DestroyImage,
	(__eglMustCastToProperFunctionPointerType)egl_DestroyImageKHR,
	(__eglMustCastToProperFunctionPointerType)egl_DestroyStreamKHR,
	(__eglMustCastToProperFunctionPointerType)egl_DestroySurface,
	(__eglMustCastToProperFunctionPointerType)egl_DestroySync,
	(__eglMustCastToProperFunctionPointerType)egl_DestroySyncKHR,
	(__eglMustCastToProperFunctionPointerType)egl_DestroySyncNV,
	(__eglMustCastToProperFunctionPointerType)egl_DupNativeFenceFDANDROID,
	(__eglMustCastToProperFunctionPointerType)egl_ExportDMABUFImageMESA,
	(__eglMustCastToProperFunctionPointerType)egl_ExportDMABUFImageQueryMESA,
	(__eglMustCastToProperFunctionPointerType)egl_ExportDRMImageMESA,
	(__eglMustCastToProperFunctionPointerType)egl_FenceNV,
	(__eglMustCastToProperFunctionPointerType)egl_GetCompositorTimingANDROID,
	(__eglMustCastToProperFunctionPointerType)egl_GetCompositorTimingSupportedANDROID,
	(__eglMustCastToProperFunctionPointerType)egl_GetConfigAttrib,
	(__eglMustCastToProperFunctionPointerType)egl_GetConfigs,
	(__eglMustCastToProperFunctionPointerType)egl_GetDisplay,
	(__eglMustCastToProperFunctionPointerType)egl_GetDisplayDriverConfig,
	(__eglMustCastToProperFunctionPointerType)egl_GetDisplayDriverName,
	(__eglMustCastToProperFunctionPointerType)egl_GetFrameTimestampSupportedANDROID,
	(__eglMustCastToProperFunctionPointerType)egl_GetFrameTimestampsANDROID,
	(__eglMustCastToProperFunctionPointerType)egl_GetMscRateANGLE,
	(__eglMustCastToProperFunctionPointerType)egl_GetNativeClientBufferANDROID,
	(__eglMustCastToProperFunctionPointerType)egl_GetNextFrameIdANDROID,
	(__eglMustCastToProperFunctionPointerType)egl_GetOutputLayersEXT,
	(__eglMustCastToProperFunctionPointerType)egl_GetOutputPortsEXT,
	(__eglMustCastToProperFunctionPointerType)egl_GetStreamFileDescriptorKHR,
	(__eglMustCastToProperFunctionPointerType)egl_GetSyncAttrib,
	(__eglMustCastToProperFunctionPointerType)egl_GetSyncAttribKHR,
	(__eglMustCastToProperFunctionPointerType)egl_GetSyncAttribNV,
	(__eglMustCastToProperFunctionPointerType)egl_GetSystemTimeFrequencyNV,
	(__eglMustCastToProperFunctionPointerType)egl_GetSystemTimeNV,
	(__eglMustCastToProperFunctionPointerType)egl_Initialize,
	(__eglMustCastToProperFunctionPointerType)egl_LabelObjectKHR,
	(__eglMustCastToProperFunctionPointerType)egl_LockSurfaceKHR,
	(__eglMustCastToProperFunctionPointerType)egl_MakeCurrent,
	(__eglMustCastToProperFunctionPointerType)egl_OutputLayerAttribEXT,
	(__eglMustCastToProperFunctionPointerType)egl_OutputPortAttribEXT,
	(__eglMustCastToProperFunctionPointerType)egl_PostSubBufferNV,
	(__eglMustCastToProperFunctionPointerType)egl_PresentationTimeANDROID,
	(__eglMustCastToProperFunctionPointerType)egl_QueryContext,
	(__eglMustCastToProperFunctionPointerType)egl_QueryDebugKHR,
	(__eglMustCastToProperFunctionPointerType)egl_QueryDeviceAttribEXT,
	(__eglMustCastToProperFunctionPointerType)egl_QueryDeviceBinaryEXT,
	(__eglMustCastToProperFunctionPointerType)egl_QueryDeviceStringEXT,
	(__eglMustCastToProperFunctionPointerType)egl_QueryDevicesEXT,
	(__eglMustCastToProperFunctionPointerType)egl_QueryDisplayAttribEXT,
	(__eglMustCastToProperFunctionPointerType)egl_QueryDisplayAttribKHR,
	(__eglMustCastToProperFunctionPointerType)egl_QueryDisplayAttribNV,
	(__eglMustCastToProperFunctionPointerType)egl_QueryDmaBufFormatsEXT,
	(__eglMustCastToProperFunctionPointerType)egl_QueryDmaBufModifiersEXT,
	(__eglMustCastToProperFunctionPointerType)egl_QueryNativeDisplayNV,
	(__eglMustCastToProperFunctionPointerType)egl_QueryNativePixmapNV,
	(__eglMustCastToProperFunctionPointerType)egl_QueryNativeWindowNV,
	(__eglMustCastToProperFunctionPointerType)egl_QueryOutputLayerAttribEXT,
	(__eglMustCastToProperFunctionPointerType)egl_QueryOutputLayerStringEXT,
	(__eglMustCastToProperFunctionPointerType)egl_QueryOutputPortAttribEXT,
	(__eglMustCastToProperFunctionPointerType)egl_QueryOutputPortStringEXT,
	(__eglMustCastToProperFunctionPointerType)egl_QueryStreamAttribKHR,
	(__eglMustCastToProperFunctionPointerType)egl_QueryStreamConsumerEventNV,
	(__eglMustCastToProperFunctionPointerType)egl_QueryStreamKHR,
	(__eglMustCastToProperFunctionPointerType)egl_QueryStreamMetadataNV,
	(__eglMustCastToProperFunctionPointerType)egl_QueryStreamTimeKHR,
	(__eglMustCastToProperFunctionPointerType)egl_QueryStreamu64KHR,
	(__eglMustCastToProperFunctionPointerType)egl_QuerySupportedCompressionRatesEXT,
	(__eglMustCastToProperFunctionPointerType)egl_QuerySurface,
	(__eglMustCastToProperFunctionPointerType)egl_QuerySurface64KHR,
	(__eglMustCastToProperFunctionPointerType)egl_QuerySurfacePointerANGLE,
	(__eglMustCastToProperFunctionPointerType)egl_QueryWaylandBufferWL,
	(__eglMustCastToProperFunctionPointerType)egl_ReleaseTexImage,
	(__eglMustCastToProperFunctionPointerType)egl_ResetStreamNV,
	(__eglMustCastToProperFunctionPointerType)egl_SetBlobCacheFuncsANDROID,
	(__eglMustCastToProperFunctionPointerType)egl_SetDamageRegionKHR,
	(__eglMustCastToProperFunctionPointerType)egl_SetStreamAttribKHR,
	(__eglMustCastToProperFunctionPointerType)egl_SetStreamMetadataNV,
	(__eglMustCastToProperFunctionPointerType)egl_SignalSyncKHR,
	(__eglMustCastToProperFunctionPointerType)egl_SignalSyncNV,
	(__eglMustCastToProperFunctionPointerType)egl_StreamAcquireImageNV,
	(__eglMustCastToProperFunctionPointerType)egl_StreamAttribKHR,
	(__eglMustCastToProperFunctionPointerType)egl_StreamConsumerAcquireAttribKHR,
	(__eglMustCastToProperFunctionPointerType)egl_StreamConsumerAcquireKHR,
	(__eglMustCastToProperFunctionPointerType)egl_StreamConsumerGLTextureExternalAttribsNV,
	(__eglMustCastToProperFunctionPointerType)egl_StreamConsumerGLTextureExternalKHR,
	(__eglMustCastToProperFunctionPointerType)egl_StreamConsumerOutputEXT,
	(__eglMustCastToProperFunctionPointerType)egl_StreamConsumerReleaseAttribKHR,
	(__eglMustCastToProperFunctionPointerType)egl_StreamConsumerReleaseKHR,
	(__eglMustCastToProperFunctionPointerType)egl_StreamFlushNV,
	(__eglMustCastToProperFunctionPointerType)egl_StreamImageConsumerConnectNV,
	(__eglMustCastToProperFunctionPointerType)egl_StreamReleaseImageNV,
	(__eglMustCastToProperFunctionPointerType)egl_SurfaceAttrib,
	(__eglMustCastToProperFunctionPointerType)egl_SwapBuffers,
	(__eglMustCastToProperFunctionPointerType)egl_SwapBuffersRegion2NOK,
	(__eglMustCastToProperFunctionPointerType)egl_SwapBuffersRegionNOK,
	(__eglMustCastToProperFunctionPointerType)egl_SwapBuffersWithDamageEXT,
	(__eglMustCastToProperFunctionPointerType)egl_SwapBuffersWithDamageKHR,
	(__eglMustCastToProperFunctionPointerType)egl_SwapInterval,
	(__eglMustCastToProperFunctionPointerType)egl_Terminate,
	(__eglMustCastToProperFunctionPointerType)egl_UnbindWaylandDisplayWL,
	(__eglMustCastToProperFunctionPointerType)egl_UnlockSurfaceKHR,
	(__eglMustCastToProperFunctionPointerType)egl_UnsignalSyncEXT,
	(__eglMustCastToProperFunctionPointerType)egl_WaitClient,
	(__eglMustCastToProperFunctionPointerType)egl_WaitGL,
	(__eglMustCastToProperFunctionPointerType)egl_WaitNative,
	(__eglMustCastToProperFunctionPointerType)egl_WaitSync,
	(__eglMustCastToProperFunctionPointerType)egl_WaitSyncKHR,
};

void __egl_init_dispatch_stubs(const __EGLapiExports *exportsTable) {
	int i;
	exports = exportsTable;
	for (i = 0; i < __EGL_DISPATCH_COUNT; i++) {
		__EGL_DISPATCH_FUNC_INDICES[i] = -1;
	}
}

void __egl_set_dispatch_index(const char *name, int dispatchIndex) {
	__EGL_DISPATCH_FUNC_INDICES[stub_find_index(name)] = dispatchIndex;
}

void *__egl_dispatch_find_dispatch_function(const char *name) {
	int index = stub_find_index(name);
	if (index >= __EGL_DISPATCH_COUNT) {
		return NULL;
	}
	return (void *)__EGL_DISPATCH_FUNCS[index];
}

EGLAPI EGLBoolean
__egl_Main(uint32_t version, const __EGLapiExports *api_exports,
           __EGLvendorInfo *vendor, __EGLapiImports *imports) {
	if (EGL_VENDOR_ABI_GET_MAJOR_VERSION(version) != EGL_VENDOR_ABI_MAJOR_VERSION) {
		return EGL_FALSE;
	}
	(void)vendor;
	__egl_init_dispatch_stubs(api_exports);
	imports->getPlatformDisplay = icd_get_platform_display;
	imports->getSupportsAPI = icd_get_supports_api;
	imports->getVendorString = icd_get_vendor_string;
	imports->getProcAddress = icd_get_proc_address;
	imports->getDispatchAddress = __egl_dispatch_find_dispatch_function;
	imports->setDispatchIndex = __egl_set_dispatch_index;
	imports->isPatchSupported = NULL;
	imports->initiatePatch = NULL;
	imports->releasePatch = NULL;
	imports->patchThreadAttach = NULL;
	imports->findNativeDisplayPlatform = NULL;
	return EGL_TRUE;
}

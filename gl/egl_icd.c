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
		h = dlopen("/usr/lib/libmesa_v.so.0", RTLD_NOW | RTLD_GLOBAL | RTLD_NODELETE);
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
		return "EGL_EXT_platform_base EGL_MESA_platform_gbm EGL_EXT_platform_gbm";
	}
	return NULL;
}

static EGLBoolean icd_get_supports_api(EGLenum api) {
	return api == EGL_OPENGL_API;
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

static EGLBoolean egl_BindTexImage(EGLDisplay display, EGLSurface surface, EGLint buffer) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 0);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, buffer);
}

static EGLBoolean egl_BindWaylandDisplayWL(EGLDisplay display, void * arg1) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 1);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( arg1);
}

static EGLBoolean egl_ChooseConfig(EGLDisplay display, EGLint attrib_list, EGLConfig configs, EGLint config_size, EGLint num_config) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 2);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( attrib_list, configs, config_size, num_config);
}

static EGLBoolean egl_ClientSignalSyncEXT(EGLDisplay display, EGLSync sync, EGLAttrib attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 3);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( sync, attrib_list);
}

static EGLint egl_ClientWaitSync(EGLDisplay display, EGLSync sync, EGLint flags, EGLTime timeout) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 4);
	if (func == NULL) return 0;
	return (EGLint)((CallFn)func)( sync, flags, timeout);
}

static EGLint egl_ClientWaitSyncKHR(EGLDisplay display, EGLSyncKHR sync, EGLint flags, EGLTimeKHR timeout) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 5);
	if (func == NULL) return 0;
	return (EGLint)((CallFn)func)( sync, flags, timeout);
}

static EGLint egl_ClientWaitSyncNV(EGLSyncNV sync, EGLint flags, EGLTimeNV timeout) {
	return 0;
}


static EGLBoolean egl_CompositorBindTexWindowEXT(EGLint external_win_id) {
	return 0;
}


static EGLBoolean egl_CompositorSetContextAttributesEXT(EGLint external_ref_id, EGLint context_attributes, EGLint num_entries) {
	return 0;
}


static EGLBoolean egl_CompositorSetContextListEXT(EGLint external_ref_ids, EGLint num_entries) {
	return 0;
}


static EGLBoolean egl_CompositorSetSizeEXT(EGLint external_win_id, EGLint width, EGLint height) {
	return 0;
}


static EGLBoolean egl_CompositorSetWindowAttributesEXT(EGLint external_win_id, EGLint window_attributes, EGLint num_entries) {
	return 0;
}


static EGLBoolean egl_CompositorSetWindowListEXT(EGLint external_ref_id, EGLint external_win_ids, EGLint num_entries) {
	return 0;
}


static EGLBoolean egl_CompositorSwapPolicyEXT(EGLint external_win_id, EGLint policy) {
	return 0;
}


static EGLBoolean egl_CopyBuffers(EGLDisplay display, EGLSurface surface, EGLNativePixmapType target) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 14);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, target);
}

static EGLContext egl_CreateContext(EGLDisplay display, EGLConfig config, EGLContext share_context, EGLint attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 15);
	if (func == NULL) return NULL;
	return (EGLContext)((CallFn)func)( config, share_context, attrib_list);
}

static EGLImageKHR egl_CreateDRMImageMESA(EGLDisplay display, EGLint attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 16);
	if (func == NULL) return 0;
	return (EGLImageKHR)((CallFn)func)( attrib_list);
}

static EGLSyncNV egl_CreateFenceSyncNV(EGLDisplay display, EGLenum condition, EGLint attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 17);
	if (func == NULL) return 0;
	return (EGLSyncNV)((CallFn)func)( condition, attrib_list);
}

static EGLImage egl_CreateImage(EGLDisplay display, EGLContext ctx, EGLenum target, EGLClientBuffer buffer, EGLAttrib attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 18);
	if (func == NULL) return 0;
	return (EGLImage)((CallFn)func)( ctx, target, buffer, attrib_list);
}

static EGLImageKHR egl_CreateImageKHR(EGLDisplay display, EGLContext ctx, EGLenum target, EGLClientBuffer buffer, EGLint attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 19);
	if (func == NULL) return 0;
	return (EGLImageKHR)((CallFn)func)( ctx, target, buffer, attrib_list);
}

static EGLClientBuffer egl_CreateNativeClientBufferANDROID(EGLint attrib_list) {
	return NULL;
}


static EGLSurface egl_CreatePbufferFromClientBuffer(EGLDisplay display, EGLenum buftype, EGLClientBuffer buffer, EGLConfig config, EGLint attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 21);
	if (func == NULL) return NULL;
	return (EGLSurface)((CallFn)func)( buftype, buffer, config, attrib_list);
}

static EGLSurface egl_CreatePbufferSurface(EGLDisplay display, EGLConfig config, EGLint attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 22);
	if (func == NULL) return NULL;
	return (EGLSurface)((CallFn)func)( config, attrib_list);
}

static EGLSurface egl_CreatePixmapSurface(EGLDisplay display, EGLConfig config, EGLNativePixmapType pixmap, EGLint attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 23);
	if (func == NULL) return NULL;
	return (EGLSurface)((CallFn)func)( config, pixmap, attrib_list);
}

static EGLSurface egl_CreatePixmapSurfaceHI(EGLDisplay display, EGLConfig config, void * pixmap) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 24);
	if (func == NULL) return NULL;
	return (EGLSurface)((CallFn)func)( config, pixmap);
}

static EGLSurface egl_CreatePlatformPixmapSurface(EGLDisplay display, EGLConfig config, void *native_pixmap, const EGLAttrib *attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 25);
	if (func == NULL) return NULL;
	return (EGLSurface)((CallFn)func)(display, config, native_pixmap, attrib_list);
}

static EGLSurface egl_CreatePlatformPixmapSurfaceEXT(EGLDisplay display, EGLConfig config, void *native_pixmap, const EGLint *attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 26);
	if (func == NULL) return NULL;
	return (EGLSurface)((CallFn)func)(display, config, native_pixmap, attrib_list);
}

static EGLSurface egl_CreatePlatformWindowSurface(EGLDisplay display, EGLConfig config, void *native_window, const EGLAttrib *attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 27);
	if (func == NULL) return NULL;
	return (EGLSurface)((CallFn)func)(display, config, native_window, attrib_list);
}

static EGLSurface egl_CreatePlatformWindowSurfaceEXT(EGLDisplay display, EGLConfig config, void *native_window, const EGLint *attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 28);
	if (func == NULL) return NULL;
	return (EGLSurface)((CallFn)func)(display, config, native_window, attrib_list);
}

static EGLStreamKHR egl_CreateStreamAttribKHR(EGLDisplay display, EGLAttrib attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 29);
	if (func == NULL) return NULL;
	return (EGLStreamKHR)((CallFn)func)( attrib_list);
}

static EGLStreamKHR egl_CreateStreamFromFileDescriptorKHR(EGLDisplay display, EGLNativeFileDescriptorKHR file_descriptor) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 30);
	if (func == NULL) return NULL;
	return (EGLStreamKHR)((CallFn)func)( file_descriptor);
}

static EGLStreamKHR egl_CreateStreamKHR(EGLDisplay display, EGLint attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 31);
	if (func == NULL) return NULL;
	return (EGLStreamKHR)((CallFn)func)( attrib_list);
}

static EGLSurface egl_CreateStreamProducerSurfaceKHR(EGLDisplay display, EGLConfig config, EGLStreamKHR stream, EGLint attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 32);
	if (func == NULL) return NULL;
	return (EGLSurface)((CallFn)func)( config, stream, attrib_list);
}

static EGLSyncKHR egl_CreateStreamSyncNV(EGLDisplay display, EGLStreamKHR stream, EGLenum type, EGLint attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 33);
	if (func == NULL) return 0;
	return (EGLSyncKHR)((CallFn)func)( stream, type, attrib_list);
}

static EGLSync egl_CreateSync(EGLDisplay display, EGLenum type, EGLAttrib attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 34);
	if (func == NULL) return 0;
	return (EGLSync)((CallFn)func)( type, attrib_list);
}

static EGLSyncKHR egl_CreateSync64KHR(EGLDisplay display, EGLenum type, EGLAttribKHR attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 35);
	if (func == NULL) return 0;
	return (EGLSyncKHR)((CallFn)func)( type, attrib_list);
}

static EGLSyncKHR egl_CreateSyncKHR(EGLDisplay display, EGLenum type, EGLint attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 36);
	if (func == NULL) return 0;
	return (EGLSyncKHR)((CallFn)func)( type, attrib_list);
}

static void * egl_CreateWaylandBufferFromImageWL(EGLDisplay display, EGLImageKHR image) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 37);
	if (func == NULL) return NULL;
	return (void *)((CallFn)func)( image);
}

static EGLSurface egl_CreateWindowSurface(EGLDisplay display, EGLConfig config, EGLNativeWindowType win, EGLint attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 38);
	if (func == NULL) return NULL;
	return (EGLSurface)((CallFn)func)( config, win, attrib_list);
}

static EGLint egl_DebugMessageControlKHR(EGLDEBUGPROCKHR callback, EGLAttrib attrib_list) {
	return 0;
}


static EGLBoolean egl_DestroyContext(EGLDisplay display, EGLContext ctx) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 40);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( ctx);
}

static EGLBoolean egl_DestroyDisplayEXT(EGLDisplay arg0) {
	return 0;
}


static EGLBoolean egl_DestroyImage(EGLDisplay display, EGLImage image) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 42);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( image);
}

static EGLBoolean egl_DestroyImageKHR(EGLDisplay display, EGLImageKHR image) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 43);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( image);
}

static EGLBoolean egl_DestroyStreamKHR(EGLDisplay display, EGLStreamKHR stream) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 44);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)(display, stream);
}

static EGLBoolean egl_DestroySurface(EGLDisplay display, EGLSurface surface) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 45);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface);
}

static EGLBoolean egl_DestroySync(EGLDisplay display, EGLSync sync) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 46);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( sync);
}

static EGLBoolean egl_DestroySyncKHR(EGLDisplay display, EGLSyncKHR sync) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 47);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( sync);
}

static EGLBoolean egl_DestroySyncNV(EGLSyncNV sync) {
	return 0;
}


static EGLint egl_DupNativeFenceFDANDROID(EGLDisplay display, EGLSyncKHR sync) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 49);
	if (func == NULL) return 0;
	return (EGLint)((CallFn)func)( sync);
}

static EGLBoolean egl_ExportDMABUFImageMESA(EGLDisplay display, EGLImageKHR image, int *fds, EGLint strides, EGLint offsets) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 50);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)(display, image, fds, strides, offsets);
}

static EGLBoolean egl_ExportDMABUFImageQueryMESA(EGLDisplay display, EGLImageKHR image, int *fourcc, int *num_planes, EGLuint64KHR modifiers) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 51);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)(display, image, fourcc, num_planes, modifiers);
}

static EGLBoolean egl_ExportDRMImageMESA(EGLDisplay display, EGLImageKHR image, EGLint name, EGLint handle, EGLint stride) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 52);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( image, name, handle, stride);
}

static EGLBoolean egl_FenceNV(EGLSyncNV sync) {
	return 0;
}


static EGLBoolean egl_GetCompositorTimingANDROID(EGLDisplay display, EGLSurface surface, EGLint numTimestamps, EGLint names, EGLnsecsANDROID values) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 54);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, numTimestamps, names, values);
}

static EGLBoolean egl_GetCompositorTimingSupportedANDROID(EGLDisplay display, EGLSurface surface, EGLint name) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 55);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, name);
}

static EGLBoolean egl_GetConfigAttrib(EGLDisplay display, EGLConfig config, EGLint attribute, EGLint value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 56);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( config, attribute, value);
}

static EGLBoolean egl_GetConfigs(EGLDisplay display, EGLConfig configs, EGLint config_size, EGLint num_config) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 57);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( configs, config_size, num_config);
}

static EGLDisplay egl_GetDisplay(EGLNativeDisplayType display_id) {
	return NULL;
}


static const char *egl_GetDisplayDriverConfig(EGLDisplay display) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 59);
	if (func == NULL) return NULL;
	return (const char *)((CallFn)func)(display);
}

static const char *egl_GetDisplayDriverName(EGLDisplay display) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 60);
	if (func == NULL) return NULL;
	return (const char *)((CallFn)func)(display);
}

static EGLBoolean egl_GetFrameTimestampSupportedANDROID(EGLDisplay display, EGLSurface surface, EGLint timestamp) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 61);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, timestamp);
}

static EGLBoolean egl_GetFrameTimestampsANDROID(EGLDisplay display, EGLSurface surface, EGLuint64KHR frameId, EGLint numTimestamps, EGLint timestamps, EGLnsecsANDROID values) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 62);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, frameId, numTimestamps, timestamps, values);
}

static EGLBoolean egl_GetMscRateANGLE(EGLDisplay display, EGLSurface surface, EGLint numerator, EGLint denominator) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 63);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, numerator, denominator);
}

static EGLClientBuffer egl_GetNativeClientBufferANDROID(void *buffer) {
	return NULL;
}


static EGLBoolean egl_GetNextFrameIdANDROID(EGLDisplay display, EGLSurface surface, EGLuint64KHR frameId) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 65);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, frameId);
}

static EGLBoolean egl_GetOutputLayersEXT(EGLDisplay display, EGLAttrib attrib_list, EGLOutputLayerEXT layers, EGLint max_layers, EGLint num_layers) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 66);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( attrib_list, layers, max_layers, num_layers);
}

static EGLBoolean egl_GetOutputPortsEXT(EGLDisplay display, EGLAttrib attrib_list, EGLOutputPortEXT ports, EGLint max_ports, EGLint num_ports) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 67);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( attrib_list, ports, max_ports, num_ports);
}

static EGLNativeFileDescriptorKHR egl_GetStreamFileDescriptorKHR(EGLDisplay display, EGLStreamKHR stream) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 68);
	if (func == NULL) return 0;
	return (EGLNativeFileDescriptorKHR)((CallFn)func)( stream);
}

static EGLBoolean egl_GetSyncAttrib(EGLDisplay display, EGLSync sync, EGLint attribute, EGLAttrib value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 69);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( sync, attribute, value);
}

static EGLBoolean egl_GetSyncAttribKHR(EGLDisplay display, EGLSyncKHR sync, EGLint attribute, EGLint value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 70);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( sync, attribute, value);
}

static EGLBoolean egl_GetSyncAttribNV(EGLSyncNV sync, EGLint attribute, EGLint value) {
	return 0;
}


static EGLuint64NV egl_GetSystemTimeFrequencyNV(void) {
	return 0;
}


static EGLuint64NV egl_GetSystemTimeNV(void) {
	return 0;
}


static EGLBoolean egl_Initialize(EGLDisplay display, EGLint major, EGLint minor) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 74);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( major, minor);
}

static EGLint egl_LabelObjectKHR(EGLDisplay display, EGLenum objectType, EGLObjectKHR object, EGLLabelKHR label) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 75);
	if (func == NULL) return 0;
	return (EGLint)((CallFn)func)( objectType, object, label);
}

static EGLBoolean egl_LockSurfaceKHR(EGLDisplay display, EGLSurface surface, EGLint attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 76);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, attrib_list);
}

static EGLBoolean egl_MakeCurrent(EGLDisplay display, EGLSurface draw, EGLSurface read, EGLContext ctx) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 77);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( draw, read, ctx);
}

static EGLBoolean egl_OutputLayerAttribEXT(EGLDisplay display, EGLOutputLayerEXT layer, EGLint attribute, EGLAttrib value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 78);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)(display, layer, attribute, value);
}

static EGLBoolean egl_OutputPortAttribEXT(EGLDisplay display, EGLOutputPortEXT port, EGLint attribute, EGLAttrib value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 79);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)(display, port, attribute, value);
}

static EGLBoolean egl_PostSubBufferNV(EGLDisplay display, EGLSurface surface, EGLint x, EGLint y, EGLint width, EGLint height) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 80);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, x, y, width, height);
}

static EGLBoolean egl_PresentationTimeANDROID(EGLDisplay display, EGLSurface surface, EGLnsecsANDROID time) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 81);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, time);
}

static EGLBoolean egl_QueryContext(EGLDisplay display, EGLContext ctx, EGLint attribute, EGLint value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 82);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( ctx, attribute, value);
}

static EGLBoolean egl_QueryDebugKHR(EGLint attribute, EGLAttrib value) {
	return 0;
}


static EGLBoolean egl_QueryDeviceAttribEXT(EGLDeviceEXT device, EGLint attribute, EGLAttrib value) {
	return 0;
}


static EGLBoolean egl_QueryDeviceBinaryEXT(EGLDeviceEXT device, EGLint name, EGLint max_size, void *value, EGLint *size) {
	return 0;
}


static const char *egl_QueryDeviceStringEXT(EGLDeviceEXT device, EGLint name) {
	return "mesa-v";
}

static EGLBoolean egl_QueryDevicesEXT(EGLint max_devices, EGLDeviceEXT devices, EGLint num_devices) {
	return 0;
}


static EGLBoolean egl_QueryDisplayAttribEXT(EGLDisplay display, EGLint attribute, EGLAttrib value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 88);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( attribute, value);
}

static EGLBoolean egl_QueryDisplayAttribKHR(EGLDisplay display, EGLint name, EGLAttrib value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 89);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( name, value);
}

static EGLBoolean egl_QueryDisplayAttribNV(EGLDisplay display, EGLint attribute, EGLAttrib value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 90);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( attribute, value);
}

static EGLBoolean egl_QueryDmaBufFormatsEXT(EGLDisplay display, EGLint max_formats, EGLint formats, EGLint num_formats) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 91);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( max_formats, formats, num_formats);
}

static EGLBoolean egl_QueryDmaBufModifiersEXT(EGLDisplay display, EGLint format, EGLint max_modifiers, EGLuint64KHR modifiers, EGLBoolean external_only, EGLint num_modifiers) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 92);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( format, max_modifiers, modifiers, external_only, num_modifiers);
}

static EGLBoolean egl_QueryNativeDisplayNV(EGLDisplay display, EGLNativeDisplayType display_id) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 93);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( display_id);
}

static EGLBoolean egl_QueryNativePixmapNV(EGLDisplay display, EGLSurface surf, EGLNativePixmapType pixmap) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 94);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surf, pixmap);
}

static EGLBoolean egl_QueryNativeWindowNV(EGLDisplay display, EGLSurface surf, EGLNativeWindowType window) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 95);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surf, window);
}

static EGLBoolean egl_QueryOutputLayerAttribEXT(EGLDisplay display, EGLOutputLayerEXT layer, EGLint attribute, EGLAttrib value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 96);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)(display, layer, attribute, value);
}

static const char *egl_QueryOutputLayerStringEXT(EGLDisplay display, EGLOutputLayerEXT layer, EGLint name) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 97);
	if (func == NULL) return 0;
	return (const char *)((CallFn)func)(display, layer, name);
}

static EGLBoolean egl_QueryOutputPortAttribEXT(EGLDisplay display, EGLOutputPortEXT port, EGLint attribute, EGLAttrib value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 98);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)(display, port, attribute, value);
}

static const char *egl_QueryOutputPortStringEXT(EGLDisplay display, EGLOutputPortEXT port, EGLint name) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 99);
	if (func == NULL) return 0;
	return (const char *)((CallFn)func)(display, port, name);
}

static EGLBoolean egl_QueryStreamAttribKHR(EGLDisplay display, EGLStreamKHR stream, EGLenum attribute, EGLAttrib value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 100);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, attribute, value);
}

static EGLint egl_QueryStreamConsumerEventNV(EGLDisplay display, EGLStreamKHR stream, EGLTime timeout, EGLenum event, EGLAttrib aux) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 101);
	if (func == NULL) return 0;
	return (EGLint)((CallFn)func)( stream, timeout, event, aux);
}

static EGLBoolean egl_QueryStreamKHR(EGLDisplay display, EGLStreamKHR stream, EGLenum attribute, EGLint value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 102);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, attribute, value);
}

static EGLBoolean egl_QueryStreamMetadataNV(EGLDisplay display, EGLStreamKHR stream, EGLenum name, EGLint n, EGLint offset, EGLint size, void *data) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 103);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, name, n, offset, size, data);
}

static EGLBoolean egl_QueryStreamTimeKHR(EGLDisplay display, EGLStreamKHR stream, EGLenum attribute, EGLTimeKHR value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 104);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, attribute, value);
}

static EGLBoolean egl_QueryStreamu64KHR(EGLDisplay display, EGLStreamKHR stream, EGLenum attribute, EGLuint64KHR value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 105);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, attribute, value);
}

static EGLBoolean egl_QuerySupportedCompressionRatesEXT(EGLDisplay display, EGLConfig config, EGLAttrib attrib_list, EGLint rates, EGLint rate_size, EGLint num_rates) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 106);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( config, attrib_list, rates, rate_size, num_rates);
}

static EGLBoolean egl_QuerySurface(EGLDisplay display, EGLSurface surface, EGLint attribute, EGLint value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 107);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, attribute, value);
}

static EGLBoolean egl_QuerySurface64KHR(EGLDisplay display, EGLSurface surface, EGLint attribute, EGLAttribKHR value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 108);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, attribute, value);
}

static void *egl_QuerySurfacePointerANGLE(EGLDisplay display, EGLSurface surface, EGLint attribute) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 109);
	if (func == NULL) return NULL;
	return (void *)((CallFn)func)(display, surface, attribute);
}

static EGLBoolean egl_QueryWaylandBufferWL(EGLDisplay display, void * buffer, EGLint attribute, EGLint value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 110);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( buffer, attribute, value);
}

static EGLBoolean egl_ReleaseTexImage(EGLDisplay display, EGLSurface surface, EGLint buffer) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 111);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, buffer);
}

static EGLBoolean egl_ResetStreamNV(EGLDisplay display, EGLStreamKHR stream) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 112);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)(display, stream);
}

static void egl_SetBlobCacheFuncsANDROID(EGLDisplay display, EGLSetBlobFuncANDROID set, EGLGetBlobFuncANDROID get) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 113);
	if (func == NULL) return;
	((CallFn)func)(display, set, get);
}

static EGLBoolean egl_SetDamageRegionKHR(EGLDisplay display, EGLSurface surface, EGLint rects, EGLint n_rects) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 114);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, rects, n_rects);
}

static EGLBoolean egl_SetStreamAttribKHR(EGLDisplay display, EGLStreamKHR stream, EGLenum attribute, EGLAttrib value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 115);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, attribute, value);
}

static EGLBoolean egl_SetStreamMetadataNV(EGLDisplay display, EGLStreamKHR stream, EGLint n, EGLint offset, EGLint size, void *data) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 116);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, n, offset, size, data);
}

static EGLBoolean egl_SignalSyncKHR(EGLDisplay display, EGLSyncKHR sync, EGLenum mode) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 117);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( sync, mode);
}

static EGLBoolean egl_SignalSyncNV(EGLSyncNV sync, EGLenum mode) {
	return 0;
}


static EGLBoolean egl_StreamAcquireImageNV(EGLDisplay display, EGLStreamKHR stream, EGLImage pImage, EGLSync sync) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 119);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, pImage, sync);
}

static EGLBoolean egl_StreamAttribKHR(EGLDisplay display, EGLStreamKHR stream, EGLenum attribute, EGLint value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 120);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, attribute, value);
}

static EGLBoolean egl_StreamConsumerAcquireAttribKHR(EGLDisplay display, EGLStreamKHR stream, EGLAttrib attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 121);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, attrib_list);
}

static EGLBoolean egl_StreamConsumerAcquireKHR(EGLDisplay display, EGLStreamKHR stream) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 122);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)(display, stream);
}

static EGLBoolean egl_StreamConsumerGLTextureExternalAttribsNV(EGLDisplay display, EGLStreamKHR stream, EGLAttrib attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 123);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, attrib_list);
}

static EGLBoolean egl_StreamConsumerGLTextureExternalKHR(EGLDisplay display, EGLStreamKHR stream) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 124);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)(display, stream);
}

static EGLBoolean egl_StreamConsumerOutputEXT(EGLDisplay display, EGLStreamKHR stream, EGLOutputLayerEXT layer) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 125);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, layer);
}

static EGLBoolean egl_StreamConsumerReleaseAttribKHR(EGLDisplay display, EGLStreamKHR stream, EGLAttrib attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 126);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, attrib_list);
}

static EGLBoolean egl_StreamConsumerReleaseKHR(EGLDisplay display, EGLStreamKHR stream) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 127);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)(display, stream);
}

static EGLBoolean egl_StreamFlushNV(EGLDisplay display, EGLStreamKHR stream) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 128);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)(display, stream);
}

static EGLBoolean egl_StreamImageConsumerConnectNV(EGLDisplay display, EGLStreamKHR stream, EGLint num_modifiers, EGLuint64KHR modifiers, EGLAttrib attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 129);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, num_modifiers, modifiers, attrib_list);
}

static EGLBoolean egl_StreamReleaseImageNV(EGLDisplay display, EGLStreamKHR stream, EGLImage image, EGLSync sync) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 130);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( stream, image, sync);
}

static EGLBoolean egl_SurfaceAttrib(EGLDisplay display, EGLSurface surface, EGLint attribute, EGLint value) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 131);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, attribute, value);
}

static EGLBoolean egl_SwapBuffers(EGLDisplay display, EGLSurface surface) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 132);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface);
}

static EGLBoolean egl_SwapBuffersRegion2NOK(EGLDisplay display, EGLSurface surface, EGLint numRects, EGLint rects) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 133);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, numRects, rects);
}

static EGLBoolean egl_SwapBuffersRegionNOK(EGLDisplay display, EGLSurface surface, EGLint numRects, EGLint rects) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 134);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, numRects, rects);
}

static EGLBoolean egl_SwapBuffersWithDamageEXT(EGLDisplay display, EGLSurface surface, EGLint rects, EGLint n_rects) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 135);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, rects, n_rects);
}

static EGLBoolean egl_SwapBuffersWithDamageKHR(EGLDisplay display, EGLSurface surface, EGLint rects, EGLint n_rects) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 136);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface, rects, n_rects);
}

static EGLBoolean egl_SwapInterval(EGLDisplay display, EGLint interval) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 137);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( interval);
}

static EGLBoolean egl_Terminate(EGLDisplay arg0) {
	return 0;
}


static EGLBoolean egl_UnbindWaylandDisplayWL(EGLDisplay display, void * arg1) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 139);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( arg1);
}

static EGLBoolean egl_UnlockSurfaceKHR(EGLDisplay display, EGLSurface surface) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 140);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( surface);
}

static EGLBoolean egl_UnsignalSyncEXT(EGLDisplay display, EGLSync sync, EGLAttrib attrib_list) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 141);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( sync, attrib_list);
}

static EGLBoolean egl_WaitClient(void) {
	return 0;
}


static EGLBoolean egl_WaitGL(void) {
	return 0;
}


static EGLBoolean egl_WaitNative(EGLint engine) {
	return 0;
}


static EGLBoolean egl_WaitSync(EGLDisplay display, EGLSync sync, EGLint flags) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 145);
	if (func == NULL) return 0;
	return (EGLBoolean)((CallFn)func)( sync, flags);
}

static EGLint egl_WaitSyncKHR(EGLDisplay display, EGLSyncKHR sync, EGLint flags) {
	__eglMustCastToProperFunctionPointerType func = __egl_dispatch_fetch_by_display(display, 146);
	if (func == NULL) return 0;
	return (EGLint)((CallFn)func)( sync, flags);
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

// EGL ABI stubs: libepoxy dlsym-resolves every EGL entry point it knows and
// aborts on the first miss. Pointer-returning functions return NULL; scalar
// returns 0 (EGL_FALSE / EGL_NO_*). Generated from Khronos egl.xml —
// do not edit by hand.
module gl

@[export: 'eglBindTexImage']
pub fn mv_egl_stub_bind_tex_image(p0 voidptr, p1 voidptr, p2 i32) u32 {
	return u32(0)
}

@[export: 'eglClientSignalSyncEXT']
pub fn mv_egl_stub_client_signal_sync_ext(p0 voidptr, p1 voidptr, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglClientWaitSync']
pub fn mv_egl_stub_client_wait_sync(p0 voidptr, p1 voidptr, p2 i32, p3 u32) i32 {
	return i32(0)
}

@[export: 'eglClientWaitSyncKHR']
pub fn mv_egl_stub_client_wait_sync_khr(p0 voidptr, p1 voidptr, p2 i32, p3 u64) i32 {
	return i32(0)
}

@[export: 'eglClientWaitSyncNV']
pub fn mv_egl_stub_client_wait_sync_nv(p0 voidptr, p1 i32, p2 u64) i32 {
	return i32(0)
}

@[export: 'eglCopyBuffers']
pub fn mv_egl_stub_copy_buffers(p0 voidptr, p1 voidptr, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglCreateDRMImageMESA']
pub fn mv_egl_stub_create_drmimage_mesa(p0 voidptr, p1 i32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreateFenceSyncNV']
pub fn mv_egl_stub_create_fence_sync_nv(p0 voidptr, p1 u32, p2 i32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreateImage']
pub fn mv_egl_stub_create_image(p0 voidptr, p1 voidptr, p2 u32, p3 voidptr, p4 u32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreateImageKHR']
pub fn mv_egl_stub_create_image_khr(p0 voidptr, p1 voidptr, p2 u32, p3 voidptr, p4 i32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreateNativeClientBufferANDROID']
pub fn mv_egl_stub_create_native_client_buffer_android(p0 i32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreatePbufferFromClientBuffer']
pub fn mv_egl_stub_create_pbuffer_from_client_buffer(p0 voidptr, p1 u32, p2 voidptr, p3 voidptr, p4 i32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreatePixmapSurface']
pub fn mv_egl_stub_create_pixmap_surface(p0 voidptr, p1 voidptr, p2 u32, p3 i32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreatePixmapSurfaceHI']
pub fn mv_egl_stub_create_pixmap_surface_hi(p0 voidptr, p1 voidptr, p2 u32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreatePlatformPixmapSurface']
pub fn mv_egl_stub_create_platform_pixmap_surface(p0 voidptr, p1 voidptr, p2 u32, p3 u32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreatePlatformPixmapSurfaceEXT']
pub fn mv_egl_stub_create_platform_pixmap_surface_ext(p0 voidptr, p1 voidptr, p2 u32, p3 i32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreatePlatformWindowSurface']
pub fn mv_egl_stub_create_platform_window_surface(p0 voidptr, p1 voidptr, p2 u32, p3 u32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreatePlatformWindowSurfaceEXT']
pub fn mv_egl_stub_create_platform_window_surface_ext(p0 voidptr, p1 voidptr, p2 u32, p3 i32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreateStreamFromFileDescriptorKHR']
pub fn mv_egl_stub_create_stream_from_file_descriptor_khr(p0 voidptr, p1 u32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreateStreamKHR']
pub fn mv_egl_stub_create_stream_khr(p0 voidptr, p1 i32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreateStreamAttribKHR']
pub fn mv_egl_stub_create_stream_attrib_khr(p0 voidptr, p1 u32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreateStreamProducerSurfaceKHR']
pub fn mv_egl_stub_create_stream_producer_surface_khr(p0 voidptr, p1 voidptr, p2 voidptr, p3 i32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreateStreamSyncNV']
pub fn mv_egl_stub_create_stream_sync_nv(p0 voidptr, p1 voidptr, p2 u32, p3 i32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreateSync']
pub fn mv_egl_stub_create_sync(p0 voidptr, p1 u32, p2 u32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreateSyncKHR']
pub fn mv_egl_stub_create_sync_khr(p0 voidptr, p1 u32, p2 i32) voidptr {
	return unsafe { nil }
}

@[export: 'eglCreateSync64KHR']
pub fn mv_egl_stub_create_sync64_khr(p0 voidptr, p1 u32, p2 u32) voidptr {
	return unsafe { nil }
}

@[export: 'eglDebugMessageControlKHR']
pub fn mv_egl_stub_debug_message_control_khr(p0 voidptr, p1 u32) i32 {
	return i32(0)
}

@[export: 'eglDestroyImage']
pub fn mv_egl_stub_destroy_image(p0 voidptr, p1 voidptr) u32 {
	return u32(0)
}

@[export: 'eglDestroyImageKHR']
pub fn mv_egl_stub_destroy_image_khr(p0 voidptr, p1 voidptr) u32 {
	return u32(0)
}

@[export: 'eglDestroyStreamKHR']
pub fn mv_egl_stub_destroy_stream_khr(p0 voidptr, p1 voidptr) u32 {
	return u32(0)
}

@[export: 'eglDestroySync']
pub fn mv_egl_stub_destroy_sync(p0 voidptr, p1 voidptr) u32 {
	return u32(0)
}

@[export: 'eglDestroySyncKHR']
pub fn mv_egl_stub_destroy_sync_khr(p0 voidptr, p1 voidptr) u32 {
	return u32(0)
}

@[export: 'eglDestroySyncNV']
pub fn mv_egl_stub_destroy_sync_nv(p0 voidptr) u32 {
	return u32(0)
}

@[export: 'eglDupNativeFenceFDANDROID']
pub fn mv_egl_stub_dup_native_fence_fdandroid(p0 voidptr, p1 voidptr) i32 {
	return i32(0)
}

@[export: 'eglExportDMABUFImageMESA']
pub fn mv_egl_stub_export_dmabufimage_mesa(p0 voidptr, p1 voidptr, p2 u32, p3 i32, p4 i32) u32 {
	return u32(0)
}

@[export: 'eglExportDMABUFImageQueryMESA']
pub fn mv_egl_stub_export_dmabufimage_query_mesa(p0 voidptr, p1 voidptr, p2 u32, p3 u32, p4 u64) u32 {
	return u32(0)
}

@[export: 'eglExportDRMImageMESA']
pub fn mv_egl_stub_export_drmimage_mesa(p0 voidptr, p1 voidptr, p2 i32, p3 i32, p4 i32) u32 {
	return u32(0)
}

@[export: 'eglFenceNV']
pub fn mv_egl_stub_fence_nv(p0 voidptr) u32 {
	return u32(0)
}

@[export: 'eglGetConfigAttrib']
pub fn mv_egl_stub_get_config_attrib(p0 voidptr, p1 voidptr, p2 i32, p3 i32) u32 {
	return u32(0)
}

@[export: 'eglGetDisplayDriverConfig']
pub fn mv_egl_stub_get_display_driver_config(p0 voidptr) {
}

@[export: 'eglGetDisplayDriverName']
pub fn mv_egl_stub_get_display_driver_name(p0 voidptr) {
}

@[export: 'eglGetMscRateANGLE']
pub fn mv_egl_stub_get_msc_rate_angle(p0 voidptr, p1 voidptr, p2 i32, p3 i32) u32 {
	return u32(0)
}

@[export: 'eglGetNativeClientBufferANDROID']
pub fn mv_egl_stub_get_native_client_buffer_android(p0 u32) voidptr {
	return unsafe { nil }
}

@[export: 'eglGetOutputLayersEXT']
pub fn mv_egl_stub_get_output_layers_ext(p0 voidptr, p1 u32, p2 u32, p3 i32, p4 i32) u32 {
	return u32(0)
}

@[export: 'eglGetOutputPortsEXT']
pub fn mv_egl_stub_get_output_ports_ext(p0 voidptr, p1 u32, p2 u32, p3 i32, p4 i32) u32 {
	return u32(0)
}

@[export: 'eglGetStreamFileDescriptorKHR']
pub fn mv_egl_stub_get_stream_file_descriptor_khr(p0 voidptr, p1 voidptr) u32 {
	return u32(0)
}

@[export: 'eglGetSyncAttrib']
pub fn mv_egl_stub_get_sync_attrib(p0 voidptr, p1 voidptr, p2 i32, p3 u32) u32 {
	return u32(0)
}

@[export: 'eglGetSyncAttribKHR']
pub fn mv_egl_stub_get_sync_attrib_khr(p0 voidptr, p1 voidptr, p2 i32, p3 i32) u32 {
	return u32(0)
}

@[export: 'eglGetSyncAttribNV']
pub fn mv_egl_stub_get_sync_attrib_nv(p0 voidptr, p1 i32, p2 i32) u32 {
	return u32(0)
}

@[export: 'eglGetSystemTimeFrequencyNV']
pub fn mv_egl_stub_get_system_time_frequency_nv() u32 {
	return u32(0)
}

@[export: 'eglGetSystemTimeNV']
pub fn mv_egl_stub_get_system_time_nv() u32 {
	return u32(0)
}

@[export: 'eglLabelObjectKHR']
pub fn mv_egl_stub_label_object_khr(p0 voidptr, p1 u32, p2 voidptr, p3 voidptr) i32 {
	return i32(0)
}

@[export: 'eglLockSurfaceKHR']
pub fn mv_egl_stub_lock_surface_khr(p0 voidptr, p1 voidptr, p2 i32) u32 {
	return u32(0)
}

@[export: 'eglOutputLayerAttribEXT']
pub fn mv_egl_stub_output_layer_attrib_ext(p0 voidptr, p1 u32, p2 i32, p3 u32) u32 {
	return u32(0)
}

@[export: 'eglOutputPortAttribEXT']
pub fn mv_egl_stub_output_port_attrib_ext(p0 voidptr, p1 u32, p2 i32, p3 u32) u32 {
	return u32(0)
}

@[export: 'eglPostSubBufferNV']
pub fn mv_egl_stub_post_sub_buffer_nv(p0 voidptr, p1 voidptr, p2 i32, p3 i32, p4 i32, p5 i32) u32 {
	return u32(0)
}

@[export: 'eglPresentationTimeANDROID']
pub fn mv_egl_stub_presentation_time_android(p0 voidptr, p1 voidptr, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglGetCompositorTimingSupportedANDROID']
pub fn mv_egl_stub_get_compositor_timing_supported_android(p0 voidptr, p1 voidptr, p2 i32) u32 {
	return u32(0)
}

@[export: 'eglGetCompositorTimingANDROID']
pub fn mv_egl_stub_get_compositor_timing_android(p0 voidptr, p1 voidptr, p2 i32, p3 i32, p4 u32) u32 {
	return u32(0)
}

@[export: 'eglGetNextFrameIdANDROID']
pub fn mv_egl_stub_get_next_frame_id_android(p0 voidptr, p1 voidptr, p2 u64) u32 {
	return u32(0)
}

@[export: 'eglGetFrameTimestampSupportedANDROID']
pub fn mv_egl_stub_get_frame_timestamp_supported_android(p0 voidptr, p1 voidptr, p2 i32) u32 {
	return u32(0)
}

@[export: 'eglGetFrameTimestampsANDROID']
pub fn mv_egl_stub_get_frame_timestamps_android(p0 voidptr, p1 voidptr, p2 u64, p3 i32, p4 i32, p5 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryDebugKHR']
pub fn mv_egl_stub_query_debug_khr(p0 i32, p1 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryDeviceAttribEXT']
pub fn mv_egl_stub_query_device_attrib_ext(p0 u32, p1 i32, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryDeviceStringEXT']
pub fn mv_egl_stub_query_device_string_ext(p0 u32, p1 i32) {
}

@[export: 'eglQueryDevicesEXT']
pub fn mv_egl_stub_query_devices_ext(p0 i32, p1 u32, p2 i32) u32 {
	return u32(0)
}

@[export: 'eglQueryDisplayAttribEXT']
pub fn mv_egl_stub_query_display_attrib_ext(p0 voidptr, p1 i32, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryDisplayAttribKHR']
pub fn mv_egl_stub_query_display_attrib_khr(p0 voidptr, p1 i32, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryDisplayAttribNV']
pub fn mv_egl_stub_query_display_attrib_nv(p0 voidptr, p1 i32, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryDmaBufFormatsEXT']
pub fn mv_egl_stub_query_dma_buf_formats_ext(p0 voidptr, p1 i32, p2 i32, p3 i32) u32 {
	return u32(0)
}

@[export: 'eglQueryDmaBufModifiersEXT']
pub fn mv_egl_stub_query_dma_buf_modifiers_ext(p0 voidptr, p1 i32, p2 i32, p3 u64, p4 u32, p5 i32) u32 {
	return u32(0)
}

@[export: 'eglQueryNativeDisplayNV']
pub fn mv_egl_stub_query_native_display_nv(p0 voidptr, p1 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryNativePixmapNV']
pub fn mv_egl_stub_query_native_pixmap_nv(p0 voidptr, p1 voidptr, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryNativeWindowNV']
pub fn mv_egl_stub_query_native_window_nv(p0 voidptr, p1 voidptr, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryOutputLayerAttribEXT']
pub fn mv_egl_stub_query_output_layer_attrib_ext(p0 voidptr, p1 u32, p2 i32, p3 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryOutputLayerStringEXT']
pub fn mv_egl_stub_query_output_layer_string_ext(p0 voidptr, p1 u32, p2 i32) {
}

@[export: 'eglQueryOutputPortAttribEXT']
pub fn mv_egl_stub_query_output_port_attrib_ext(p0 voidptr, p1 u32, p2 i32, p3 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryOutputPortStringEXT']
pub fn mv_egl_stub_query_output_port_string_ext(p0 voidptr, p1 u32, p2 i32) {
}

@[export: 'eglQueryStreamKHR']
pub fn mv_egl_stub_query_stream_khr(p0 voidptr, p1 voidptr, p2 u32, p3 i32) u32 {
	return u32(0)
}

@[export: 'eglQueryStreamAttribKHR']
pub fn mv_egl_stub_query_stream_attrib_khr(p0 voidptr, p1 voidptr, p2 u32, p3 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryStreamMetadataNV']
pub fn mv_egl_stub_query_stream_metadata_nv(p0 voidptr, p1 voidptr, p2 u32, p3 i32, p4 i32, p5 i32, p6 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryStreamTimeKHR']
pub fn mv_egl_stub_query_stream_time_khr(p0 voidptr, p1 voidptr, p2 u32, p3 u64) u32 {
	return u32(0)
}

@[export: 'eglQueryStreamu64KHR']
pub fn mv_egl_stub_query_streamu64_khr(p0 voidptr, p1 voidptr, p2 u32, p3 u64) u32 {
	return u32(0)
}

@[export: 'eglQuerySupportedCompressionRatesEXT']
pub fn mv_egl_stub_query_supported_compression_rates_ext(p0 voidptr, p1 voidptr, p2 u32, p3 i32, p4 i32, p5 i32) u32 {
	return u32(0)
}

@[export: 'eglQuerySurface64KHR']
pub fn mv_egl_stub_query_surface64_khr(p0 voidptr, p1 voidptr, p2 i32, p3 u32) u32 {
	return u32(0)
}

@[export: 'eglQuerySurfacePointerANGLE']
pub fn mv_egl_stub_query_surface_pointer_angle(p0 voidptr, p1 voidptr, p2 i32, p3 u32) u32 {
	return u32(0)
}

@[export: 'eglReleaseTexImage']
pub fn mv_egl_stub_release_tex_image(p0 voidptr, p1 voidptr, p2 i32) u32 {
	return u32(0)
}

@[export: 'eglReleaseThread']
pub fn mv_egl_stub_release_thread() u32 {
	return u32(0)
}

@[export: 'eglResetStreamNV']
pub fn mv_egl_stub_reset_stream_nv(p0 voidptr, p1 voidptr) u32 {
	return u32(0)
}

@[export: 'eglSetBlobCacheFuncsANDROID']
pub fn mv_egl_stub_set_blob_cache_funcs_android(p0 voidptr, p1 voidptr, p2 voidptr) {
}

@[export: 'eglSetDamageRegionKHR']
pub fn mv_egl_stub_set_damage_region_khr(p0 voidptr, p1 voidptr, p2 i32, p3 i32) u32 {
	return u32(0)
}

@[export: 'eglSetStreamAttribKHR']
pub fn mv_egl_stub_set_stream_attrib_khr(p0 voidptr, p1 voidptr, p2 u32, p3 u32) u32 {
	return u32(0)
}

@[export: 'eglSetStreamMetadataNV']
pub fn mv_egl_stub_set_stream_metadata_nv(p0 voidptr, p1 voidptr, p2 i32, p3 i32, p4 i32, p5 u32) u32 {
	return u32(0)
}

@[export: 'eglSignalSyncKHR']
pub fn mv_egl_stub_signal_sync_khr(p0 voidptr, p1 voidptr, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglSignalSyncNV']
pub fn mv_egl_stub_signal_sync_nv(p0 voidptr, p1 u32) u32 {
	return u32(0)
}

@[export: 'eglStreamAttribKHR']
pub fn mv_egl_stub_stream_attrib_khr(p0 voidptr, p1 voidptr, p2 u32, p3 i32) u32 {
	return u32(0)
}

@[export: 'eglStreamConsumerAcquireKHR']
pub fn mv_egl_stub_stream_consumer_acquire_khr(p0 voidptr, p1 voidptr) u32 {
	return u32(0)
}

@[export: 'eglStreamConsumerAcquireAttribKHR']
pub fn mv_egl_stub_stream_consumer_acquire_attrib_khr(p0 voidptr, p1 voidptr, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglStreamConsumerGLTextureExternalKHR']
pub fn mv_egl_stub_stream_consumer_gltexture_external_khr(p0 voidptr, p1 voidptr) u32 {
	return u32(0)
}

@[export: 'eglStreamConsumerGLTextureExternalAttribsNV']
pub fn mv_egl_stub_stream_consumer_gltexture_external_attribs_nv(p0 voidptr, p1 voidptr, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglStreamConsumerOutputEXT']
pub fn mv_egl_stub_stream_consumer_output_ext(p0 voidptr, p1 voidptr, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglStreamConsumerReleaseKHR']
pub fn mv_egl_stub_stream_consumer_release_khr(p0 voidptr, p1 voidptr) u32 {
	return u32(0)
}

@[export: 'eglStreamConsumerReleaseAttribKHR']
pub fn mv_egl_stub_stream_consumer_release_attrib_khr(p0 voidptr, p1 voidptr, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglStreamFlushNV']
pub fn mv_egl_stub_stream_flush_nv(p0 voidptr, p1 voidptr) u32 {
	return u32(0)
}

@[export: 'eglSurfaceAttrib']
pub fn mv_egl_stub_surface_attrib(p0 voidptr, p1 voidptr, p2 i32, p3 i32) u32 {
	return u32(0)
}

@[export: 'eglSwapBuffersWithDamageEXT']
pub fn mv_egl_stub_swap_buffers_with_damage_ext(p0 voidptr, p1 voidptr, p2 i32, p3 i32) u32 {
	return u32(0)
}

@[export: 'eglSwapBuffersWithDamageKHR']
pub fn mv_egl_stub_swap_buffers_with_damage_khr(p0 voidptr, p1 voidptr, p2 i32, p3 i32) u32 {
	return u32(0)
}

@[export: 'eglSwapBuffersRegionNOK']
pub fn mv_egl_stub_swap_buffers_region_nok(p0 voidptr, p1 voidptr, p2 i32, p3 i32) u32 {
	return u32(0)
}

@[export: 'eglSwapBuffersRegion2NOK']
pub fn mv_egl_stub_swap_buffers_region2_nok(p0 voidptr, p1 voidptr, p2 i32, p3 i32) u32 {
	return u32(0)
}

@[export: 'eglSwapInterval']
pub fn mv_egl_stub_swap_interval(p0 voidptr, p1 i32) u32 {
	return u32(0)
}

@[export: 'eglUnlockSurfaceKHR']
pub fn mv_egl_stub_unlock_surface_khr(p0 voidptr, p1 voidptr) u32 {
	return u32(0)
}

@[export: 'eglUnsignalSyncEXT']
pub fn mv_egl_stub_unsignal_sync_ext(p0 voidptr, p1 voidptr, p2 u32) u32 {
	return u32(0)
}

@[export: 'eglWaitClient']
pub fn mv_egl_stub_wait_client() u32 {
	return u32(0)
}

@[export: 'eglWaitGL']
pub fn mv_egl_stub_wait_gl() u32 {
	return u32(0)
}

@[export: 'eglWaitNative']
pub fn mv_egl_stub_wait_native(p0 i32) u32 {
	return u32(0)
}

@[export: 'eglWaitSync']
pub fn mv_egl_stub_wait_sync(p0 voidptr, p1 voidptr, p2 i32) u32 {
	return u32(0)
}

@[export: 'eglWaitSyncKHR']
pub fn mv_egl_stub_wait_sync_khr(p0 voidptr, p1 voidptr, p2 i32) i32 {
	return i32(0)
}

@[export: 'eglCompositorSetContextListEXT']
pub fn mv_egl_stub_compositor_set_context_list_ext(p0 i32, p1 i32) u32 {
	return u32(0)
}

@[export: 'eglCompositorSetContextAttributesEXT']
pub fn mv_egl_stub_compositor_set_context_attributes_ext(p0 i32, p1 i32, p2 i32) u32 {
	return u32(0)
}

@[export: 'eglCompositorSetWindowListEXT']
pub fn mv_egl_stub_compositor_set_window_list_ext(p0 i32, p1 i32, p2 i32) u32 {
	return u32(0)
}

@[export: 'eglCompositorSetWindowAttributesEXT']
pub fn mv_egl_stub_compositor_set_window_attributes_ext(p0 i32, p1 i32, p2 i32) u32 {
	return u32(0)
}

@[export: 'eglCompositorBindTexWindowEXT']
pub fn mv_egl_stub_compositor_bind_tex_window_ext(p0 i32) u32 {
	return u32(0)
}

@[export: 'eglCompositorSetSizeEXT']
pub fn mv_egl_stub_compositor_set_size_ext(p0 i32, p1 i32, p2 i32) u32 {
	return u32(0)
}

@[export: 'eglCompositorSwapPolicyEXT']
pub fn mv_egl_stub_compositor_swap_policy_ext(p0 i32, p1 i32) u32 {
	return u32(0)
}

@[export: 'eglBindWaylandDisplayWL']
pub fn mv_egl_stub_bind_wayland_display_wl(p0 voidptr, p1 u32) u32 {
	return u32(0)
}

@[export: 'eglUnbindWaylandDisplayWL']
pub fn mv_egl_stub_unbind_wayland_display_wl(p0 voidptr, p1 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryWaylandBufferWL']
pub fn mv_egl_stub_query_wayland_buffer_wl(p0 voidptr, p1 u32, p2 i32, p3 i32) u32 {
	return u32(0)
}

@[export: 'eglCreateWaylandBufferFromImageWL']
pub fn mv_egl_stub_create_wayland_buffer_from_image_wl(p0 voidptr, p1 voidptr) u32 {
	return u32(0)
}

@[export: 'eglStreamImageConsumerConnectNV']
pub fn mv_egl_stub_stream_image_consumer_connect_nv(p0 voidptr, p1 voidptr, p2 i32, p3 u64, p4 u32) u32 {
	return u32(0)
}

@[export: 'eglQueryStreamConsumerEventNV']
pub fn mv_egl_stub_query_stream_consumer_event_nv(p0 voidptr, p1 voidptr, p2 u32, p3 u32, p4 u32) i32 {
	return i32(0)
}

@[export: 'eglStreamAcquireImageNV']
pub fn mv_egl_stub_stream_acquire_image_nv(p0 voidptr, p1 voidptr, p2 voidptr, p3 voidptr) u32 {
	return u32(0)
}

@[export: 'eglStreamReleaseImageNV']
pub fn mv_egl_stub_stream_release_image_nv(p0 voidptr, p1 voidptr, p2 voidptr, p3 voidptr) u32 {
	return u32(0)
}

@[export: 'eglQueryDeviceBinaryEXT']
pub fn mv_egl_stub_query_device_binary_ext(p0 u32, p1 i32, p2 i32, p3 u32, p4 u32) u32 {
	return u32(0)
}

@[export: 'eglDestroyDisplayEXT']
pub fn mv_egl_stub_destroy_display_ext(p0 voidptr) u32 {
	return u32(0)
}

// opt-in GL call tracer for debugging: MV_GL_TRACE=1 logs every 3D-relevant call
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <stdarg.h>
#include <pthread.h>
static int on = -1;
static pthread_mutex_t m = PTHREAD_MUTEX_INITIALIZER;
__attribute__((constructor)) static void mv_trace_init(void) {}
int mv_trace_enabled(void) {
    if (on < 0) { const char *e = getenv("MV_GL_TRACE"); on = (e && *e && *e != '0'); }
    return on;
}
void mv_trace(const char *fmt, ...) {
    if (!mv_trace_enabled()) return;
    pthread_mutex_lock(&m);
    fprintf(stderr, "[mvgl] ");
    va_list ap; va_start(ap, fmt); vfprintf(stderr, fmt, ap); va_end(ap);
    fputc('\n', stderr); fflush(stderr);
    pthread_mutex_unlock(&m);
}

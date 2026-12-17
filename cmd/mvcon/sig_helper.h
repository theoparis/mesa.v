#include <unistd.h>

static volatile int mvcon_sig_pipe_w = -1;

static void mvcon_set_sig_pipe(int fd) {
	mvcon_sig_pipe_w = fd;
}

static void mvcon_on_signal(int sig) {
	int fd = mvcon_sig_pipe_w;
	if (fd >= 0) {
		unsigned char b = (unsigned char)(sig & 0xff);
		(void)write(fd, &b, 1);
	}
}

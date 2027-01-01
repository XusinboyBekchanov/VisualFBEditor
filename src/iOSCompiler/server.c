/* server.c - the files of the compiler for its WebView: http://127.0.0.1:port, only for this device. A page of a file has
   no module workers and no streaming of WebAssembly, so a server is needed. The request of the IDE (the files of the
   project) has an address which only the page knows */
#include <arpa/inet.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>
#include "server.h"

static char dir[1024]; static int listener = -1, listener_port;
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER; static char request_path[80]; static char *request_data; static size_t request_size;

static void send_all(int s, const char *p, size_t n) { while (n) { ssize_t k = write(s, p, n); if (k <= 0) return; p += k; n -= (size_t)k; } }
static void head(int s, int found, const char *type, size_t size) {
	char h[256]; snprintf(h, sizeof h, "HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %zu\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n", found ? "200 OK" : "404 Not Found", type, size);
	send_all(s, h, strlen(h));
}
static void *client(void *a) {
	int s = (int)(long)a; char q[8192], path[512], f[1600]; size_t n = 0; q[0] = 0;
	while (n < sizeof q - 1 && !strstr(q, "\r\n\r\n")) { ssize_t k = read(s, q + n, sizeof q - 1 - n); if (k <= 0) break; n += (size_t)k; q[n] = 0; }
	if (sscanf(q, "GET %511[^ ?]", path) == 1 && !strstr(path, "..")) {
		pthread_mutex_lock(&lock);
		char *data = 0; size_t size = 0;
		if (*request_path && !strcmp(path, request_path)) { data = request_data; size = request_size; request_data = 0; *request_path = 0; }
		pthread_mutex_unlock(&lock);
		if (data) { head(s, 1, "application/octet-stream", size); send_all(s, data, size); free(data); close(s); return 0; }
		snprintf(f, sizeof f, "%s%s", dir, strcmp(path, "/") ? path : "/index.html");
		FILE *fp = fopen(f, "rb"); const char *e = strrchr(f, '.');
		const char *t = !e ? "" : !strcmp(e, ".html") ? "text/html" : !strcmp(e, ".js") ? "text/javascript" : !strcmp(e, ".wasm") ? "application/wasm" : "application/octet-stream";
		if (fp) {
			fseek(fp, 0, SEEK_END); long z = ftell(fp); rewind(fp); head(s, 1, t, (size_t)z);
			char *b = malloc(1 << 18); size_t k; while ((k = fread(b, 1, 1 << 18, fp)) > 0) send_all(s, b, k);
			free(b); fclose(fp);
		} else head(s, 0, "text/plain", 0);
	}
	close(s); return 0;
}
static void *loop(void *a) {
	int l = (int)(long)a;
	for (;;) {
		int s = accept(l, 0, 0);
		if (s < 0) return 0; /* iOS closed the socket while the app was in the background: server_start makes another */
		int on = 1; setsockopt(s, SOL_SOCKET, SO_NOSIGPIPE, &on, sizeof on);
		pthread_t t; if (pthread_create(&t, 0, client, (void *)(long)s)) close(s); else pthread_detach(t);
	}
}
/* Whether the server answers: after the app was in the background its socket can be dead without an error */
static int alive(void) {
	if (listener < 0) return 0;
	int s = socket(AF_INET, SOCK_STREAM, 0), ok = 0; if (s < 0) return 0;
	struct sockaddr_in a; memset(&a, 0, sizeof a); a.sin_family = AF_INET; a.sin_addr.s_addr = htonl(INADDR_LOOPBACK); a.sin_port = htons((unsigned short)listener_port);
	struct timeval t = { 2, 0 }; setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &t, sizeof t); int on = 1; setsockopt(s, SOL_SOCKET, SO_NOSIGPIPE, &on, sizeof on);
	char b[16]; const char *q = "GET /kit.json HTTP/1.1\r\n\r\n";
	if (!connect(s, (struct sockaddr *)&a, sizeof a) && write(s, q, strlen(q)) > 0 && read(s, b, sizeof b) > 12) ok = !strncmp(b, "HTTP/1.1 200", 12);
	close(s); return ok;
}
int server_start(const char *folder) {
	if (alive()) return listener_port;
	if (listener >= 0) { shutdown(listener, SHUT_RDWR); close(listener); listener = -1; }
	snprintf(dir, sizeof dir, "%s", folder);
	int l = socket(AF_INET, SOCK_STREAM, 0); if (l < 0) return 0;
	struct sockaddr_in a; memset(&a, 0, sizeof a); a.sin_family = AF_INET; a.sin_addr.s_addr = htonl(INADDR_LOOPBACK); socklen_t n = sizeof a;
	if (bind(l, (struct sockaddr *)&a, sizeof a) || listen(l, 64) || getsockname(l, (struct sockaddr *)&a, &n)) { close(l); return 0; }
	listener = l; listener_port = ntohs(a.sin_port);
	pthread_t t; if (pthread_create(&t, 0, loop, (void *)(long)l)) { close(l); listener = -1; return 0; }
	pthread_detach(t); return listener_port;
}
void server_request(const void *data, size_t size, char path[80]) {
	pthread_mutex_lock(&lock);
	free(request_data); request_data = malloc(size + 1); if (request_data) memcpy(request_data, data, size); request_size = size;
	snprintf(request_path, sizeof request_path, "/request-%08x%08x%08x%08x", arc4random(), arc4random(), arc4random(), arc4random());
	strcpy(path, request_path);
	pthread_mutex_unlock(&lock);
}

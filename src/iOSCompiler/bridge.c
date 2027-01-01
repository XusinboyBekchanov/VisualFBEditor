/* bridge.c - see bridge.h */
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>
#include "../../Controls/MyFbFramework/mff/Apple/mffApple.h"
#include "bridge.h"
/* Not in mffApple.h: only the printing of mff uses them */
void mffPageBeginDraw(void *page);
void mffPageEndDraw(void *page);

/* A pointer of the host is a number in the program (its pointers have 32 bits) */
static void *views[1 << 16]; static uint8_t owned[1 << 16]; static uint32_t nviews = 1;
static uint32_t timers[1024]; static int ntimers;
int program_runs, program_exit_code;
static char cwd[1024];

static uint32_t handle(void *v) {
	if (!v) return 0;
	uint32_t f = 0;
	for (uint32_t i = 1; i < nviews; i++) { if (views[i] == v) return i; if (!views[i] && !f) f = i; }
	if (!f) { if (nviews >= 1 << 16) { wasm_stop("Too many controls"); wasm_unwind(); } f = nviews++; }
	views[f] = v; owned[f] = 0;
	return f;
}
static uint32_t newview(void *v) { uint32_t h = handle(v); if (h) owned[h] = 1; return h; }
static void drop(uint32_t h) { if (h < nviews) { views[h] = 0; owned[h] = 0; } }
static void *view(uint32_t h) { if (h >= nviews) { wasm_stop("A control which does not exist was used"); wasm_unwind(); } return views[h]; }
/* The address n bytes long in the memory of the program */
static void *mem(uint32_t p, uint64_t n) { if (!wasm_mem || p + n > wasm_size()) { wasm_stop("Access to a wrong address of the memory"); wasm_unwind(); } return wasm_mem + p; }
static uint32_t newmem(uint32_t n) { wval v = { .u = n }; return wasm_call(wasm_export("malloc"), 1, &v); }
static uint32_t give(char *s, int own) {
	if (!s) return 0;
	uint32_t n = (uint32_t)strlen(s) + 1, p = newmem(n);
	if (p) memcpy(mem(p, n), s, n);
	if (own) free(s);
	return p;
}
/* A string is copied: the memory of the program can move while the function works (the events of a nested loop) */
typedef struct { char *s[8]; int n; } Strs;
static void freestrs(Strs *k) { while (k->n) free(k->s[--k->n]); }
static char *cstr(Strs *k, uint32_t p) { if (!p) return 0; mem(p, 1); return k->s[k->n++] = strndup((char *)wasm_mem + p, wasm_size() - p); }
static void **viewlist(uint32_t p, uint32_t n) { uint32_t *h = mem(p, (uint64_t)n * 4); void **v = calloc((size_t)n + 1, sizeof(void *)); for (uint32_t i = 0; i < n; i++) v[i] = h[i] < nviews ? views[h[i]] : 0; return v; }
static void timer(uint32_t id, int on) {
	int i = 0;
	while (i < ntimers && timers[i] != id) i++;
	if (on && i == ntimers && ntimers < 1024) timers[ntimers++] = id;
	else if (!on && i < ntimers) timers[i] = timers[--ntimers];
}
#define RET(T, X) { uint32_t r_ = (T)(X); a[0].u = r_; }
#define VIEW(i) view(a[i].u32)
#define RAW(i) (void *)(uintptr_t)a[i].u32
#define MEM(i) (void *)(a[i].u32 ? mem(a[i].u32, 1) : 0)
#define VIEWS(i) viewlist(a[i].u32, a[i + 1].u32)
#define STR(i) cstr(&k_, a[i].u32)
static void app_run(void) { program_runs = 1; wasm_unwind(); }
static void app_end(int code) { wval v = { .u = 0 }; program_exit_code = code; wasm_call(wasm_export("fflush"), 1, &v); wasm_stop(""); wasm_unwind(); }
#include "bridge_gen.h"

/* The files: the error numbers, the flags and the structures of Emscripten */
enum { WENOSYS = 52, WEBADF = 8, WEINVAL = 28, WENOTTY = 59 };
static int files[256];          /* the file of the device + 1 */
static DIR *folders[256];
static int werr(void) {
	static const int map[][2] = { {ENOENT, 44}, {EEXIST, 20}, {EACCES, 2}, {EPERM, 63}, {ENOTDIR, 54}, {EISDIR, 31}, {ENOTEMPTY, 55}, {EINVAL, WEINVAL}, {EBADF, WEBADF}, {ENOSPC, 51}, {EMFILE, 33}, {EROFS, 69}, {ENAMETOOLONG, 37}, {EXDEV, 75}, {ELOOP, 32} };
	for (size_t i = 0; i < sizeof map / sizeof *map; i++) if (map[i][0] == errno) return map[i][1];
	return 29; /* EIO */
}
#define R(x) { int r_ = (x); a[0].u = (uint32_t)r_; return; }
#define RE(x) { int r_ = (x); a[0].u = (uint32_t)(r_ < 0 ? -werr() : r_); return; }
static int file(uint32_t f) { return f < 256 && files[f] ? files[f] - 1 : -1; }
static int newfile(int fd) { for (int i = 3; i < 256; i++) if (!files[i]) { files[i] = fd + 1; return i; } close(fd); errno = EMFILE; return -1; }
/* The folder of the program is its own one, the one of the IDE does not change */
static const char *path(char *out, uint32_t p) {
	mem(p, 1); size_t n = strnlen((char *)wasm_mem + p, wasm_size() - p);
	if (!n || n > 1000) { *out = 0; return out; }
	if (wasm_mem[p] == '/') snprintf(out, 2100, "%.*s", (int)n, (char *)wasm_mem + p); else snprintf(out, 2100, "%s/%.*s", cwd, (int)n, (char *)wasm_mem + p);
	return out;
}
static void put32(uint32_t p, uint32_t v) { memcpy(mem(p, 4), &v, 4); }
static void put64(uint32_t p, uint64_t v) { memcpy(mem(p, 8), &v, 8); }
static uint32_t get32(uint32_t p) { uint32_t v; memcpy(&v, mem(p, 4), 4); return v; }
static void s_openat(wval *a) {
	static const int map[][2] = { {0100, O_CREAT}, {0200, O_EXCL}, {01000, O_TRUNC}, {02000, O_APPEND}, {0200000, O_DIRECTORY}, {02000000, O_CLOEXEC} };
	char p[2100]; int w = a[2].i32, f = w & 3;
	for (size_t i = 0; i < sizeof map / sizeof *map; i++) if (w & map[i][0]) f |= map[i][1];
	int mode = (w & 0100) && a[3].u32 ? (int)get32(a[3].u32) : 0, fd = open(path(p, a[1].u32), f, mode);
	RE(fd < 0 ? fd : newfile(fd))
}
static void s_close(wval *a) {
	uint32_t f = a[0].u32; int fd = file(f);
	if (f < 3) R(0)
	if (fd < 0) R(WEBADF)
	files[f] = 0;
	if (folders[f]) { closedir(folders[f]); folders[f] = 0; R(0) }
	R(close(fd) ? werr() : 0)
}
static void s_write(wval *a) {
	uint32_t f = a[0].u32, v = a[1].u32, n = a[2].u32, t = 0;
	for (; n; n--, v += 8) {
		uint32_t l = get32(v + 4); char *b = mem(get32(v), l);
		if (f == 1 || f == 2) program_print(b, l); else { ssize_t k = write(file(f), b, l); if (k < 0) R(werr()) t += (uint32_t)k; if ((uint32_t)k < l) break; continue; }
		t += l;
	}
	put32(a[3].u32, t); R(0)
}
static void s_read(wval *a) {
	uint32_t f = a[0].u32, v = a[1].u32, n = a[2].u32, t = 0;
	if (f == 0) { put32(a[3].u32, 0); R(0) }
	for (; n; n--, v += 8) { uint32_t l = get32(v + 4); ssize_t k = read(file(f), mem(get32(v), l), l); if (k < 0) R(werr()) t += (uint32_t)k; if ((uint32_t)k < l) break; }
	put32(a[3].u32, t); R(0)
}
static void s_seek(wval *a) { if (a[0].u32 < 3) R(70) off_t o = lseek(file(a[0].u32), (off_t)a[1].i, a[2].i32); if (o < 0) R(werr()) put64(a[3].u32, (uint64_t)o); R(0) }
static void s_dup3(wval *a) { int fd = dup(file(a[0].u32)); uint32_t t = a[1].u32; if (fd < 0 || t >= 256) RE(-1) if (files[t]) close(files[t] - 1); files[t] = fd + 1; R((int)t) }
static void s_fcntl(wval *a) { int fd = file(a[0].u32); if (a[1].i32 == 3 && fd >= 0) R(fcntl(fd, F_GETFL) & 3) R(a[1].i32 == 0 ? -WEINVAL : 0) }
static void s_ioctl(wval *a) R(-WENOTTY)
static void putstat(uint32_t p, const struct stat *s) {
	memset(mem(p, 112), 0, 112);
	put32(p, (uint32_t)s->st_dev); put32(p + 8, (uint32_t)s->st_ino); put32(p + 12, s->st_mode); put32(p + 16, (uint32_t)s->st_nlink); put64(p + 40, (uint64_t)s->st_size);
	put32(p + 48, 4096); put32(p + 52, (uint32_t)s->st_blocks); put64(p + 56, (uint64_t)s->st_atime); put64(p + 72, (uint64_t)s->st_mtime); put64(p + 88, (uint64_t)s->st_ctime); put64(p + 104, (uint64_t)s->st_ino);
}
static void s_stat(wval *a) { char p[2100]; struct stat s; if (stat(path(p, a[0].u32), &s)) RE(-1) putstat(a[1].u32, &s); R(0) }
static void s_lstat(wval *a) { char p[2100]; struct stat s; if (lstat(path(p, a[0].u32), &s)) RE(-1) putstat(a[1].u32, &s); R(0) }
static void s_statat(wval *a) { char p[2100]; struct stat s; if (stat(path(p, a[1].u32), &s)) RE(-1) putstat(a[2].u32, &s); R(0) }
static void s_fstat(wval *a) { struct stat s; memset(&s, 0, sizeof s); if (a[0].u32 < 3) s.st_mode = S_IFCHR; else if (fstat(file(a[0].u32), &s)) RE(-1) putstat(a[1].u32, &s); R(0) }
static void s_getdents(wval *a) {
	uint32_t f = a[0].u32, p = a[1].u32, n = a[2].u32, t = 0; int fd = file(f);
	if (fd < 0) R(-WEBADF)
	if (!folders[f] && !(folders[f] = fdopendir(fd))) RE(-1)
	for (struct dirent *e; t + 280 <= n && (e = readdir(folders[f])); t += 280) {
		memset(mem(p + t, 280), 0, 280); put64(p + t, e->d_ino ? e->d_ino : 1); put64(p + t + 8, t + 280);
		uint16_t l = 280; memcpy(wasm_mem + p + t + 16, &l, 2); wasm_mem[p + t + 18] = e->d_type; snprintf((char *)wasm_mem + p + t + 19, 256, "%s", e->d_name);
	}
	R((int)t)
}
static void s_unlinkat(wval *a) { char p[2100]; path(p, a[1].u32); RE(a[2].i32 & 0x200 ? rmdir(p) : unlink(p)) }
static void s_rmdir(wval *a) { char p[2100]; RE(rmdir(path(p, a[0].u32))) }
static void s_mkdirat(wval *a) { char p[2100]; RE(mkdir(path(p, a[1].u32), 0777)) }
static void s_renameat(wval *a) { char p[2100], q[2100]; path(p, a[1].u32); RE(rename(p, path(q, a[3].u32))) }
static void s_faccessat(wval *a) { char p[2100]; RE(access(path(p, a[1].u32), a[2].i32)) }
static void s_truncate(wval *a) { RE(ftruncate(file(a[0].u32), (off_t)a[1].i)) }
static void s_sync(wval *a) { RE(fsync(file(a[0].u32))) }
static void s_chdir(wval *a) { char p[2100], *q = realpath(path(p, a[0].u32), 0); struct stat s; if (!q || stat(q, &s)) { free(q); RE(-1) } if (!S_ISDIR(s.st_mode) || strlen(q) >= sizeof cwd) { free(q); R(-54) } strcpy(cwd, q); free(q); R(0) }
static void s_getcwd(wval *a) { uint32_t n = (uint32_t)strlen(cwd) + 1; if (n > a[1].u32) R(-68) memcpy(mem(a[0].u32, n), cwd, n); R((int)n) }
static void s_none(wval *a) R(-WENOSYS)

/* The time */
static void puttm(uint32_t p, const struct tm *t) { int v[11] = { t->tm_sec, t->tm_min, t->tm_hour, t->tm_mday, t->tm_mon, t->tm_year, t->tm_wday, t->tm_yday, t->tm_isdst, (int)t->tm_gmtoff, 0 }; memcpy(mem(p, 40), v, 40); }
static time_t gettime(uint32_t p) { int64_t v; memcpy(&v, mem(p, 8), 8); return (time_t)v; }
static void t_local(wval *a) { time_t v = gettime(a[0].u32); struct tm t; localtime_r(&v, &t); puttm(a[1].u32, &t); }
static void t_gm(wval *a) { time_t v = gettime(a[0].u32); struct tm t; gmtime_r(&v, &t); puttm(a[1].u32, &t); }
static void gettm(uint32_t p, struct tm *t) { int v[9]; memcpy(v, mem(p, 36), 36); memset(t, 0, sizeof *t); t->tm_sec = v[0]; t->tm_min = v[1]; t->tm_hour = v[2]; t->tm_mday = v[3]; t->tm_mon = v[4]; t->tm_year = v[5]; t->tm_isdst = v[8]; }
static void t_mk(wval *a) { struct tm t; gettm(a[0].u32, &t); time_t v = mktime(&t); puttm(a[0].u32, &t); R((int)v) }
static void t_timegm(wval *a) { struct tm t; gettm(a[0].u32, &t); time_t v = timegm(&t); puttm(a[0].u32, &t); R((int)v) }
static void t_zone(wval *a) { uint32_t z = a[0].u32, d = a[1].u32, n = a[2].u32; tzset(); put32(z, (uint32_t)timezone); put32(d, (uint32_t)daylight); uint32_t s = give(tzname[0], 0), t = give(tzname[1], 0); put32(n, s); put32(n + 4, t); }
static double milliseconds(void) { struct timeval t; gettimeofday(&t, 0); return (double)t.tv_sec * 1000.0 + t.tv_usec / 1000.0; }
static void t_now(wval *a) { a[0].d = milliseconds(); }
static void t_clock(wval *a) { put64(a[2].u32, (uint64_t)(milliseconds() * 1000000.0)); R(0) }

/* Print of a WString goes to stdout of the C library, a String directly to the console: the text stays in order */
static void flush(void) { wval v = { .u = 0 }; wasm_call(wasm_export("fflush"), 1, &v); if (wasm_stopped) wasm_unwind(); }
/* The runtime of FreeBASIC for the Web: its console is JavaScript (EM_ASM of src/rtlib/js), here it is known by its text */
static void c_js(wval *a) {
	flush();
	uint32_t c = a[0].u32, p = a[2].u32; const char *code = mem(c, 1); int columns, rows;
	if (strstr(code, "console.writeSubs")) { uint32_t s = get32(p), n = get32(p + 4); program_print(mem(s, n), n); R(0) }
	if (strstr(code, "console.clear")) { program_console(1, 0, 0); R(0) }
	if (strstr(code, "console.size_get")) { program_console(0, &columns, &rows); R((columns > 255 ? 255 : columns) | (rows > 255 ? 255 : rows) << 8) }
	if (strstr(code, "console.input")) {
		char *s = program_input(); uint32_t d = get32(p), n = get32(p + 4);
		if (n) { size_t l = s ? strlen(s) : 0; if (l + 2 > n) l = n > 1 ? n - 2 : 0; mem(d, n); if (l) memcpy(wasm_mem + d, s, l); if (n > 1) wasm_mem[d + l++] = '\n'; wasm_mem[d + l] = 0; }
		free(s); R(0)
	}
	R(strstr(code, "typeof window") != 0)
}
static int onkeypress = -1, onkeydown = -1; static uint32_t event;
/* The event is made here: program_key can come while malloc of the program works */
static void c_keypress(wval *a) { if (!event) event = newmem(176); onkeypress = wasm_table(a[3].u32); R(0) }
static void c_keydown(wval *a) { onkeydown = wasm_table(a[3].u32); R(0) }
void program_key(int code, int special) {
	int f = special ? onkeydown : onkeypress;
	if (f < 0 || wasm_stopped || !wasm_mem) return;
	if (!event) return;
	memset(mem(event, 176), 0, 176); put32(event + (special ? 36 : 32), (uint32_t)code);
	wval v[] = { { .u = special ? 2 : 1 }, { .u = event }, { .u = 0 } };
	wasm_call(f, 3, v);
}
static void c_sleep(wval *a) { flush(); program_sleep(a[0].i32); }
static void zero(wval *a) { a[0].u = 0; }
static void nothing(wval *a) { (void)a; }
static void m_copy(wval *a) { uint32_t d = a[0].u32, s = a[1].u32, n = a[2].u32; mem(d, n); mem(s, n); memmove(wasm_mem + d, wasm_mem + s, n); a[0].u = d; }
static void m_resize(wval *a) R(wasm_resize(a[0].u32))
static void e_exit(wval *a) { app_end(a[0].i32); }
static void e_abort(wval *a) { (void)a; wasm_stop("The program was stopped by its runtime"); wasm_unwind(); }
static void e_sizes(wval *a) { put32(a[0].u32, 1); put32(a[1].u32, (uint32_t)strlen(cwd) + 6); R(0) }
static void e_get(wval *a) { put32(a[0].u32, a[1].u32); char *s = mem(a[1].u32, strlen(cwd) + 6); snprintf(s, strlen(cwd) + 6, "HOME=%s", cwd); R(0) }
static const struct { const char *name; whost f; } other[] = {
	{"__syscall_openat", s_openat}, {"fd_close", s_close}, {"fd_write", s_write}, {"fd_read", s_read}, {"fd_seek", s_seek}, {"fd_sync", s_sync}, {"__syscall_dup3", s_dup3}, {"__syscall_fcntl64", s_fcntl}, {"__syscall_ioctl", s_ioctl},
	{"__syscall_stat64", s_stat}, {"__syscall_lstat64", s_lstat}, {"__syscall_newfstatat", s_statat}, {"__syscall_fstat64", s_fstat}, {"__syscall_getdents64", s_getdents}, {"__syscall_unlinkat", s_unlinkat}, {"__syscall_rmdir", s_rmdir},
	{"__syscall_mkdirat", s_mkdirat}, {"__syscall_renameat", s_renameat}, {"__syscall_faccessat", s_faccessat}, {"__syscall_ftruncate64", s_truncate}, {"__syscall_chdir", s_chdir}, {"__syscall_getcwd", s_getcwd},
	{"_localtime_js", t_local}, {"_gmtime_js", t_gm}, {"_mktime_js", t_mk}, {"_timegm_js", t_timegm}, {"_tzset_js", t_zone}, {"emscripten_date_now", t_now}, {"emscripten_get_now", t_now}, {"clock_time_get", t_clock},
	{"emscripten_asm_const_int", c_js}, {"emscripten_set_keypress_callback_on_thread", c_keypress}, {"emscripten_set_keydown_callback_on_thread", c_keydown}, {"emscripten_sleep", c_sleep},
	{"emscripten_memcpy_big", m_copy}, {"emscripten_resize_heap", m_resize}, {"emscripten_notify_memory_growth", nothing}, {"exit", e_exit}, {"proc_exit", e_exit}, {"abort", e_abort}, {"__assert_fail", e_abort},
	{"environ_sizes_get", e_sizes}, {"environ_get", e_get} };
whost host_find(const char *m, const char *s) {
	(void)m;
	for (size_t i = 0; i < sizeof mffHost / sizeof *mffHost; i++) if (!strcmp(mffHost[i].name, s)) return mffHost[i].f;
	for (size_t i = 0; i < sizeof other / sizeof *other; i++) if (!strcmp(other[i].name, s)) return other[i].f;
	if (!strncmp(s, "emscripten_set_", 15)) return zero;
	if (!strncmp(s, "__syscall_", 10)) return s_none;
	return 0;
}

/* The events of UIKit to the program */
#define P(x) { .u = (uint32_t)(uintptr_t)(x) }
#define I(x) { .u = (uint32_t)(x) }
#define EV(name, ...) wval v[] = { __VA_ARGS__ }; uint32_t r = wasm_call(wasm_export(name), sizeof v / sizeof *v, v); (void)r;
void program_OnClick(void *c) { EV("mffOnClick", P(c)) }
void program_OnChange(void *c, int w) { EV("mffOnChange", P(c), I(w)) }
void program_OnDblClick(void *c) { EV("mffOnDblClick", P(c)) }
int program_OnExpand(void *c, int i, int k) { EV("mffOnExpand", P(c), I(i), I(k)) return (int)r; }
void program_OnMouse(void *c, int k, int b, int x, int y, int s) { EV("mffOnMouse", P(c), I(k), I(b), I(x), I(y), I(s)) }
int program_OnKey(void *c, int k, int key, int s) { EV("mffOnKey", P(c), I(k), I(key), I(s)) return (int)r; }
void program_OnResize(void *c, int w, int h) { EV("mffOnResize", P(c), I(w), I(h)) }
void program_OnMove(void *c, int x, int y) { EV("mffOnMove", P(c), I(x), I(y)) }
void program_OnClose(void *c) { EV("mffOnClose", P(c)) }
void program_OnTimer(void *c) { EV("mffOnTimer", P(c)) }
void program_OnPaint(void *c) { EV("mffOnPaint", P(c)) }
void program_OnMenu(int i) { EV("mffOnMenu", I(i)) }

int program_start(const uint8_t *b, size_t n, const char *folder, const char *arguments) {
	if (!wasm_load(b, n)) { if (!*wasm_error) strcpy(wasm_error, "The program could not be loaded"); return 0; }
	onkeypress = onkeydown = -1; event = 0; program_runs = program_exit_code = 0;
	snprintf(cwd, sizeof cwd, "%s", folder); size_t l = strlen(cwd); while (l > 1 && cwd[l - 1] == '/') cwd[--l] = 0;
	wasm_call(wasm_export("__wasm_call_ctors"), 0, 0);
	/* argv: the name and the arguments */
	char *line = strdup(arguments ? arguments : ""), *at = line; uint32_t argc = 1, argv = newmem(4 * 66); if (!argv) { free(line); return 0; }
	put32(argv, give((char *)"program", 0));
	for (char *w; argc < 64 && (w = strsep(&at, " "));) if (*w) { uint32_t s = give(w, 0); put32(argv + 4 * argc++, s); }
	put32(argv + 4 * argc, 0); free(line);
	int f = wasm_export("__main_argc_argv"); if (f < 0) f = wasm_export("main");
	wval v[] = { { .u = argc }, { .u = argv } };
	int code = (int)wasm_call(f, 2, v);
	/* The main procedure is over and there is no App.Run: the end */
	if (!wasm_stopped && !program_runs) { program_exit_code = code; wval z = { .u = 0 }; wasm_call(wasm_export("fflush"), 1, &z); wasm_stop(""); }
	return 1;
}
void program_free(void) {
	while (ntimers) mffTimerStop((void *)(uintptr_t)timers[--ntimers]);
	for (uint32_t i = nviews; i-- > 1;) { if (views[i] && owned[i]) mffViewFree(views[i]); views[i] = 0; owned[i] = 0; }
	nviews = 1;
	for (int i = 0; i < 256; i++) { if (folders[i]) closedir(folders[i]); else if (files[i]) close(files[i] - 1); folders[i] = 0; files[i] = 0; }
	wasm_free(); program_runs = 0;
}

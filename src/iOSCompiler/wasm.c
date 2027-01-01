/* wasm.c - the interpreter of WebAssembly of the iOS IDE: iOS does not run machine code which is not signed, so a program
   which was compiled on the device (Compilers/iOS) is run by it. WebAssembly 1.0, the extension of the sign, memory.copy
   and memory.fill, the saturating conversions: all that clang makes for wasm32-unknown-emscripten */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <setjmp.h>
#include "wasm.h"
uint8_t *wasm_mem; int wasm_stopped, wasm_depth; char wasm_error[512]; char *wasm_stack_end;
static uint8_t *code; static jmp_buf *catcher; static uint32_t ticks;
static uint64_t memlen; static uint32_t pages, maxpages;
typedef struct { int np, nr; uint8_t p[32]; } Type;
typedef struct { int type; whost host; const char *name; uint32_t start, end; int nloc; uint32_t *jmp; } Func;
static Type *types; static Func *fn; static int nf, nimp, nt; static wval *gl; static int *tab; static uint32_t ntab;
typedef struct { char *name; int idx; } Exp; static Exp *ex; static int nex;
static const uint8_t *B;
static wval *stk; static uint32_t sp; enum { STK = 1 << 20 };
typedef struct { uint32_t pc, h; int ar; } Lab; static Lab *lbl; static uint32_t lsp; enum { LABS = 1 << 18 };
/* Back to the innermost wasm_call, no frame of UIKit is between them */
void wasm_unwind(void) { if (!catcher) abort(); longjmp(*catcher, 1); }
void wasm_stop(const char *s) { if (!wasm_stopped) { wasm_stopped = 1; snprintf(wasm_error, sizeof wasm_error, "%s", s); } }
static _Noreturn void trap(const char *s, uint32_t pc) { char t[512]; snprintf(t, sizeof t, "%s (%u)", s, pc); wasm_stop(t); wasm_unwind(); abort(); }
static uint64_t uleb(uint32_t *p) { uint64_t r = 0; int s = 0; uint8_t b; do { b = B[(*p)++]; r |= (uint64_t)(b & 127) << s; s += 7; } while (b & 128); return r; }
static int64_t sleb(uint32_t *p) { int64_t r = 0; int s = 0; uint8_t b; do { b = B[(*p)++]; r |= (int64_t)((uint64_t)(b & 127) << s); s += 7; } while (b & 128); if (s < 64 && (b & 64)) r |= -((int64_t)1 << s); return r; }
static char *str(uint32_t *p) { uint32_t n = uleb(p); char *s = malloc(n + 1); memcpy(s, B + *p, n); s[n] = 0; *p += n; return s; }
static wval constx(uint32_t *p) { wval v = {0}; for (;;) { uint8_t o = B[(*p)++]; switch (o) {
	case 0x0b: return v; case 0x41: v.u = (uint32_t)sleb(p); break; case 0x42: v.i = sleb(p); break;
	case 0x43: memcpy(&v.f, B + *p, 4); *p += 4; break; case 0x44: memcpy(&v.d, B + *p, 8); *p += 8; break;
	case 0x23: v = gl[uleb(p)]; break; default: trap("const", *p); } } }
/* jmp[pc of the block opcode - start] = its end (after the End), for If also jmp[+1] = the Else (after it), 0 - none */
static void scan(Func *f) {
	uint32_t n = f->end - f->start, p = f->start, st[1024]; int d = 0;
	f->jmp = calloc(n + 2, 4);
	while (p < f->end) { uint32_t at = p; uint8_t o = B[p++]; switch (o) {
		case 0x02: case 0x03: case 0x04: sleb(&p); if (d > 1022) trap("too many nested blocks", at); st[d++] = at; break;
		case 0x05: f->jmp[st[d - 1] - f->start + 1] = p; f->jmp[at - f->start] = 0; break;
		case 0x0b: if (d) { d--; f->jmp[st[d] - f->start] = p; } break;
		case 0x0c: case 0x0d: case 0x10: case 0x20: case 0x21: case 0x22: case 0x23: case 0x24: case 0x3f: case 0x40: uleb(&p); break;
		case 0x0e: { uint32_t k = uleb(&p); while (k-- + 1) uleb(&p); break; }
		case 0x11: uleb(&p); uleb(&p); break;
		case 0x41: case 0x42: sleb(&p); break; case 0x43: p += 4; break; case 0x44: p += 8; break;
		case 0xfc: { uint32_t k = uleb(&p); if (k == 10) p += 2; else if (k == 11) p++; else if (k > 7) trap("fc", at); break; }
		default: if (o >= 0x28 && o <= 0x3e) { uleb(&p); uleb(&p); } } } }
void wasm_free(void) {
	for (int i = 0; i < nf; i++) free(fn[i].jmp);
	for (int i = 0; i < nimp; i++) free((char *)fn[i].name);
	for (int i = 0; i < nex; i++) free(ex[i].name);
	free(fn); free(types); free(gl); free(tab); free(ex); free(stk); free(lbl); free(wasm_mem); free(code);
	fn = 0; types = 0; gl = 0; tab = 0; ex = 0; stk = 0; lbl = 0; wasm_mem = 0; code = 0; B = 0; nf = nimp = nt = nex = 0; ntab = 0; sp = lsp = 0; memlen = 0; pages = 0;
	wasm_stopped = wasm_depth = 0; wasm_error[0] = 0; catcher = 0; }
static int load(const uint8_t *b, size_t size) {
	if (size < 8 || memcmp(b, "\0asm\1\0\0", 8)) return 0;
	code = malloc(size); if (!code) return 0; memcpy(code, b, size); B = b = code; uint32_t p = 8; int nfun = 0, *ft = 0;
	stk = malloc(STK * sizeof(wval)); lbl = malloc(LABS * sizeof(Lab));
	while (p < size) { int id = B[p++]; uint32_t n = uleb(&p), e = p + n; switch (id) {
		case 1: nt = uleb(&p); types = calloc(nt, sizeof(Type)); for (int i = 0; i < nt; i++) { p++; types[i].np = uleb(&p); for (int k = 0; k < types[i].np; k++) types[i].p[k & 31] = B[p++]; types[i].nr = uleb(&p); p += types[i].nr; } break;
		case 2: { int k = uleb(&p); fn = calloc(k, sizeof(Func)); while (k--) { char *m = str(&p), *s = str(&p); if (B[p++]) return 0; fn[nimp].type = uleb(&p); fn[nimp].name = s; fn[nimp].host = host_find(m, s); free(m); nimp++; } break; }
		case 3: nfun = uleb(&p); ft = malloc(nfun * sizeof(int)); for (int i = 0; i < nfun; i++) ft[i] = uleb(&p); break;
		case 4: { uleb(&p); p++; int fl = uleb(&p); ntab = uleb(&p); if (fl & 1) uleb(&p); tab = malloc(ntab * sizeof(int)); for (uint32_t i = 0; i < ntab; i++) tab[i] = -1; break; }
		case 5: { uleb(&p); int fl = uleb(&p); pages = uleb(&p); maxpages = fl & 1 ? uleb(&p) : 65536; memlen = (uint64_t)pages << 16; wasm_mem = calloc(memlen, 1); break; }
		case 6: { int k = uleb(&p); gl = calloc(k, sizeof(wval)); for (int i = 0; i < k; i++) { p += 2; gl[i] = constx(&p); } break; }
		case 7: nex = uleb(&p); ex = calloc(nex, sizeof(Exp)); for (int i = 0; i < nex; i++) { ex[i].name = str(&p); int kind = B[p++]; int x = uleb(&p); ex[i].idx = kind ? -1 : x; } break;
		case 9: { int k = uleb(&p); while (k--) { if (uleb(&p)) return 0; uint32_t o = constx(&p).u32, c = uleb(&p); while (c--) tab[o++] = uleb(&p); } break; }
		case 10: { int k = uleb(&p); nf = nimp + k; fn = realloc(fn, nf * sizeof(Func)); for (int i = 0; i < k; i++) { Func *f = &fn[nimp + i]; memset(f, 0, sizeof *f); uint32_t sz = uleb(&p), e2 = p + sz; f->type = ft[i]; int g = uleb(&p); while (g--) { f->nloc += uleb(&p); p++; } f->start = p; f->end = e2; p = e2; } break; }
		case 11: { int k = uleb(&p); while (k--) { if (uleb(&p)) return 0; uint32_t o = constx(&p).u32, c = uleb(&p); memcpy(wasm_mem + o, B + p, c); p += c; } break; }
		} p = e; }
	free(ft); nf = nf ? nf : nimp; return wasm_mem != 0; }
int wasm_load(const uint8_t *b, size_t size) { jmp_buf here; wasm_free(); catcher = &here; int r = setjmp(here) ? 0 : load(b, size); catcher = 0; return r; }
int wasm_export(const char *s) { for (int i = 0; i < nex; i++) if (!strcmp(ex[i].name, s)) return ex[i].idx; return -1; }
static uint32_t grow(uint32_t n) { uint32_t old = pages; if ((uint64_t)old + n > maxpages || (uint64_t)old + n > 16384) return 0xffffffffu;
	uint8_t *m = realloc(wasm_mem, (uint64_t)(old + n) << 16); if (!m) return 0xffffffffu;
	memset(m + memlen, 0, (uint64_t)n << 16); wasm_mem = m; pages += n; memlen = (uint64_t)pages << 16; return old; }
static void run(int fi);
static inline uint8_t *ea(uint32_t *p, uint32_t base, int n) { uleb(p); uint64_t a = (uint64_t)base + uleb(p); if (a + n > memlen) trap("Access to a wrong address of the memory", *p); return wasm_mem + a; }
#define S stk[sp - 1]
#define S2 stk[sp - 2]
#define LOAD(T, D, F) { T v; memcpy(&v, ea(&p, S.u32, sizeof v), sizeof v); S.u = 0; S.F = (D)v; break; }
#define STORE(T, F) { T v = (T)S.F; memcpy(ea(&p, S2.u32, sizeof v), &v, sizeof v); sp -= 2; break; }
#define BIN(F, X) { __typeof__(S.F) y = S.F, x = S2.F; sp--; __typeof__(S.F) r = (X); S.u = 0; S.F = r; break; }
#define CMP(F, X) { __typeof__(S.F) y = S.F, x = S2.F; sp--; S.u = (X) ? 1 : 0; break; }
#define UN(A, F, X) { __typeof__(S.A) x = S.A; __typeof__(S.F) r = (X); S.u = 0; S.F = r; break; }
#define TRUNC(A, F, T, LO, HI) { double x = S.A; if (!(x > LO && x < HI)) trap("The number does not fit into the integer type", p); T r = (T)S.A; S.u = 0; S.F = r; break; }
#define SAT(A, F, T, MN, MX) { double x = S.A; T r = x != x ? 0 : x <= (double)MN ? MN : x >= (double)MX ? MX : (T)S.A; S.u = 0; S.F = r; break; }
static void run(int fi) {
	Func *f = &fn[fi]; Type *t = &types[f->type]; char here;
	if (sp + 64 > STK || &here < wasm_stack_end) trap("The stack is full", 0);
	if (fi < nimp) { if (!f->host) { char m[400]; snprintf(m, sizeof m, "The function %s is not available on iOS", f->name); trap(m, 0); }
		uint32_t b = sp - t->np; if (!t->np) stk[sp++].u = 0; f->host(&stk[b]); if (wasm_stopped) wasm_unwind(); sp = b + t->nr; return; }
	if (!f->jmp) scan(f);
	uint32_t L = sp - t->np, lb = lsp, p = f->start; memset(&stk[sp], 0, f->nloc * sizeof(wval)); sp += f->nloc;
	if (sp + 1024 > STK || lsp + 1024 > LABS) trap("The stack is full", p);
	lbl[lsp++] = (Lab){ f->end, sp, t->nr };
	for (;;) { uint32_t at = p; uint8_t o = B[p++]; switch (o) {
		case 0x00: trap("The program was stopped by its runtime", at); case 0x01: break;
		case 0x02: { int bt = (int)sleb(&p); lbl[lsp++] = (Lab){ f->jmp[at - f->start], sp, bt != -64 }; break; }
		/* Every round of a loop comes here: a long calculation lets UIKit work sometimes, the program can be closed */
		case 0x03: if (!(++ticks & 0xffff)) { wasm_tick(); if (wasm_stopped) wasm_unwind(); } sleb(&p); lbl[lsp++] = (Lab){ at, sp, 0 }; break;
		case 0x04: { int bt = (int)sleb(&p); uint32_t c = S.u32, e = f->jmp[at - f->start], el = f->jmp[at - f->start + 1]; sp--;
			if (c || el) { lbl[lsp++] = (Lab){ e, sp, bt != -64 }; if (!c) p = el; } else p = e; break; }
		case 0x05: p = lbl[--lsp].pc; break;
		case 0x0b: lsp--; if (lsp == lb) goto ret; break;
		{ uint32_t d;
		case 0x0c: d = uleb(&p); goto br;
		case 0x0d: d = uleb(&p); sp--; if (!stk[sp].u32) break; goto br;
		case 0x0e: { uint32_t n = uleb(&p), i = S.u32; sp--; if (i > n) i = n; while (i--) uleb(&p); d = uleb(&p); goto br; }
		br: { Lab *l = &lbl[lsp - 1 - d]; if (l->ar) stk[l->h] = S; sp = l->h + l->ar; p = l->pc; lsp = (uint32_t)(l - lbl); if (lsp == lb) goto ret; break; } }
		case 0x0f: goto ret;
		case 0x10: { uint32_t k = uleb(&p); run(k); break; }
		case 0x11: { uint32_t ty = uleb(&p); uleb(&p); uint32_t i = S.u32; sp--; if (i >= ntab || tab[i] < 0) trap("Call of a procedure with a wrong address", at); int k = tab[i];
			if (fn[k].type != (int)ty && (types[ty].np != types[fn[k].type].np || types[ty].nr != types[fn[k].type].nr)) trap("Call of a procedure with other parameters", at);
			run(k); break; }
		case 0x1a: sp--; break; case 0x1b: { uint32_t c = S.u32; sp -= 2; if (!c) S = stk[sp]; break; }
		case 0x20: stk[sp] = stk[L + uleb(&p)]; sp++; break; case 0x21: sp--; stk[L + uleb(&p)] = stk[sp]; break; case 0x22: stk[L + uleb(&p)] = S; break;
		case 0x23: stk[sp++] = gl[uleb(&p)]; break; case 0x24: gl[uleb(&p)] = S; sp--; break;
		case 0x28: LOAD(uint32_t, uint32_t, u32) case 0x29: LOAD(uint64_t, uint64_t, u) case 0x2a: LOAD(float, float, f) case 0x2b: LOAD(double, double, d)
		case 0x2c: LOAD(int8_t, int32_t, i32) case 0x2d: LOAD(uint8_t, uint32_t, u32) case 0x2e: LOAD(int16_t, int32_t, i32) case 0x2f: LOAD(uint16_t, uint32_t, u32)
		case 0x30: LOAD(int8_t, int64_t, i) case 0x31: LOAD(uint8_t, uint64_t, u) case 0x32: LOAD(int16_t, int64_t, i) case 0x33: LOAD(uint16_t, uint64_t, u) case 0x34: LOAD(int32_t, int64_t, i) case 0x35: LOAD(uint32_t, uint64_t, u)
		case 0x36: STORE(uint32_t, u32) case 0x37: STORE(uint64_t, u) case 0x38: STORE(float, f) case 0x39: STORE(double, d)
		case 0x3a: STORE(uint8_t, u32) case 0x3b: STORE(uint16_t, u32) case 0x3c: STORE(uint8_t, u) case 0x3d: STORE(uint16_t, u) case 0x3e: STORE(uint32_t, u)
		case 0x3f: p++; stk[sp++].u = pages; break;
		case 0x40: { p++; uint32_t old = grow(S.u32); S.u = old; break; }
		case 0x41: stk[sp++].u = (uint32_t)sleb(&p); break; case 0x42: stk[sp++].i = sleb(&p); break;
		case 0x43: stk[sp].u = 0; memcpy(&stk[sp++].f, B + p, 4); p += 4; break; case 0x44: memcpy(&stk[sp++].d, B + p, 8); p += 8; break;
		case 0x45: S.u = !S.u32; break;
		case 0x46: CMP(u32, x == y) case 0x47: CMP(u32, x != y) case 0x48: CMP(i32, x < y) case 0x49: CMP(u32, x < y) case 0x4a: CMP(i32, x > y) case 0x4b: CMP(u32, x > y) case 0x4c: CMP(i32, x <= y) case 0x4d: CMP(u32, x <= y) case 0x4e: CMP(i32, x >= y) case 0x4f: CMP(u32, x >= y)
		case 0x50: S.u = !S.u; break;
		case 0x51: CMP(u, x == y) case 0x52: CMP(u, x != y) case 0x53: CMP(i, x < y) case 0x54: CMP(u, x < y) case 0x55: CMP(i, x > y) case 0x56: CMP(u, x > y) case 0x57: CMP(i, x <= y) case 0x58: CMP(u, x <= y) case 0x59: CMP(i, x >= y) case 0x5a: CMP(u, x >= y)
		case 0x5b: CMP(f, x == y) case 0x5c: CMP(f, x != y) case 0x5d: CMP(f, x < y) case 0x5e: CMP(f, x > y) case 0x5f: CMP(f, x <= y) case 0x60: CMP(f, x >= y)
		case 0x61: CMP(d, x == y) case 0x62: CMP(d, x != y) case 0x63: CMP(d, x < y) case 0x64: CMP(d, x > y) case 0x65: CMP(d, x <= y) case 0x66: CMP(d, x >= y)
		case 0x67: UN(u32, u32, x ? __builtin_clz(x) : 32) case 0x68: UN(u32, u32, x ? __builtin_ctz(x) : 32) case 0x69: UN(u32, u32, __builtin_popcount(x))
		case 0x6a: BIN(u32, x + y) case 0x6b: BIN(u32, x - y) case 0x6c: BIN(u32, x * y)
		case 0x6d: if (!S.u32 || (S.i32 == -1 && S2.u32 == 0x80000000u)) trap("Division by zero", at); BIN(i32, x / y) case 0x6e: if (!S.u32) trap("Division by zero", at); BIN(u32, x / y)
		case 0x6f: if (!S.u32) trap("Division by zero", at); BIN(i32, y == -1 ? 0 : x % y) case 0x70: if (!S.u32) trap("Division by zero", at); BIN(u32, x % y)
		case 0x71: BIN(u32, x & y) case 0x72: BIN(u32, x | y) case 0x73: BIN(u32, x ^ y) case 0x74: BIN(u32, x << (y & 31)) case 0x75: BIN(i32, x >> (y & 31)) case 0x76: BIN(u32, x >> (y & 31))
		case 0x77: BIN(u32, (x << (y & 31)) | (x >> (-y & 31))) case 0x78: BIN(u32, (x >> (y & 31)) | (x << (-y & 31)))
		case 0x79: UN(u, u, x ? __builtin_clzll(x) : 64) case 0x7a: UN(u, u, x ? __builtin_ctzll(x) : 64) case 0x7b: UN(u, u, __builtin_popcountll(x))
		case 0x7c: BIN(u, x + y) case 0x7d: BIN(u, x - y) case 0x7e: BIN(u, x * y)
		case 0x7f: if (!S.u || (S.i == -1 && S2.u == 1ull << 63)) trap("Division by zero", at); BIN(i, x / y) case 0x80: if (!S.u) trap("Division by zero", at); BIN(u, x / y)
		case 0x81: if (!S.u) trap("Division by zero", at); BIN(i, y == -1 ? 0 : x % y) case 0x82: if (!S.u) trap("Division by zero", at); BIN(u, x % y)
		case 0x83: BIN(u, x & y) case 0x84: BIN(u, x | y) case 0x85: BIN(u, x ^ y) case 0x86: BIN(u, x << (y & 63)) case 0x87: BIN(i, x >> (y & 63)) case 0x88: BIN(u, x >> (y & 63))
		case 0x89: BIN(u, (x << (y & 63)) | (x >> (-y & 63))) case 0x8a: BIN(u, (x >> (y & 63)) | (x << (-y & 63)))
		case 0x8b: UN(f, f, fabsf(x)) case 0x8c: UN(f, f, -x) case 0x8d: UN(f, f, ceilf(x)) case 0x8e: UN(f, f, floorf(x)) case 0x8f: UN(f, f, truncf(x)) case 0x90: UN(f, f, rintf(x)) case 0x91: UN(f, f, sqrtf(x))
		case 0x92: BIN(f, x + y) case 0x93: BIN(f, x - y) case 0x94: BIN(f, x * y) case 0x95: BIN(f, x / y) case 0x96: BIN(f, x != x || y != y ? NAN : fminf(x, y)) case 0x97: BIN(f, x != x || y != y ? NAN : fmaxf(x, y)) case 0x98: BIN(f, copysignf(x, y))
		case 0x99: UN(d, d, fabs(x)) case 0x9a: UN(d, d, -x) case 0x9b: UN(d, d, ceil(x)) case 0x9c: UN(d, d, floor(x)) case 0x9d: UN(d, d, trunc(x)) case 0x9e: UN(d, d, rint(x)) case 0x9f: UN(d, d, sqrt(x))
		case 0xa0: BIN(d, x + y) case 0xa1: BIN(d, x - y) case 0xa2: BIN(d, x * y) case 0xa3: BIN(d, x / y) case 0xa4: BIN(d, x != x || y != y ? NAN : fmin(x, y)) case 0xa5: BIN(d, x != x || y != y ? NAN : fmax(x, y)) case 0xa6: BIN(d, copysign(x, y))
		case 0xa7: S.u = S.u32; break;
		case 0xa8: TRUNC(f, i32, int32_t, -2147483649.0, 2147483648.0) case 0xa9: TRUNC(f, u32, uint32_t, -1.0, 4294967296.0) case 0xaa: TRUNC(d, i32, int32_t, -2147483649.0, 2147483648.0) case 0xab: TRUNC(d, u32, uint32_t, -1.0, 4294967296.0)
		case 0xac: S.i = S.i32; break; case 0xad: S.u = S.u32; break;
		case 0xae: TRUNC(f, i, int64_t, -9223372036854777856.0, 9223372036854775808.0) case 0xaf: TRUNC(f, u, uint64_t, -1.0, 18446744073709551616.0) case 0xb0: TRUNC(d, i, int64_t, -9223372036854777856.0, 9223372036854775808.0) case 0xb1: TRUNC(d, u, uint64_t, -1.0, 18446744073709551616.0)
		case 0xb2: UN(i32, f, (float)x) case 0xb3: UN(u32, f, (float)x) case 0xb4: UN(i, f, (float)x) case 0xb5: UN(u, f, (float)x) case 0xb6: UN(d, f, (float)x)
		case 0xb7: UN(i32, d, (double)x) case 0xb8: UN(u32, d, (double)x) case 0xb9: UN(i, d, (double)x) case 0xba: UN(u, d, (double)x) case 0xbb: UN(f, d, (double)x)
		case 0xbc: S.u = S.u32; break; case 0xbd: case 0xbe: case 0xbf: break;
		case 0xc0: UN(u32, i32, (int8_t)x) case 0xc1: UN(u32, i32, (int16_t)x) case 0xc2: S.i = (int8_t)S.u; break; case 0xc3: S.i = (int16_t)S.u; break; case 0xc4: S.i = (int32_t)S.u; break;
		case 0xfc: { uint32_t k = uleb(&p); switch (k) {
			case 0: SAT(f, i32, int32_t, INT32_MIN, INT32_MAX) case 1: SAT(f, u32, uint32_t, 0u, UINT32_MAX) case 2: SAT(d, i32, int32_t, INT32_MIN, INT32_MAX) case 3: SAT(d, u32, uint32_t, 0u, UINT32_MAX)
			case 4: SAT(f, i, int64_t, INT64_MIN, INT64_MAX) case 5: SAT(f, u, uint64_t, 0ull, UINT64_MAX) case 6: SAT(d, i, int64_t, INT64_MIN, INT64_MAX) case 7: SAT(d, u, uint64_t, 0ull, UINT64_MAX)
			case 10: case 11: { p += k == 10 ? 2 : 1; uint64_t n = S.u32, b = S2.u32, d = stk[sp - 3].u32; sp -= 3; if (d + n > memlen || (k == 10 && b + n > memlen)) trap("Access to a wrong address of the memory", at); if (k == 10) memmove(wasm_mem + d, wasm_mem + b, n); else memset(wasm_mem + d, (int)b, n); break; }
			default: trap("opcode fc", at); } break; }
		default: { char m[64]; snprintf(m, sizeof m, "Unknown instruction %02x", o); trap(m, at); } } }
ret:
	if (t->nr) stk[L] = S;
	sp = L + t->nr; lsp = lb; }
int wasm_resize(uint32_t size) { uint32_t n = (size >> 16) + ((size & 0xffff) != 0); return n <= pages || grow(n - pages) != 0xffffffffu; }
uint64_t wasm_size(void) { return memlen; }
int wasm_table(uint32_t i) { return i < ntab ? tab[i] : -1; }
uint32_t wasm_call(int k, int n, const wval *a) {
	if (k < 0 || wasm_stopped) return 0;
	jmp_buf here, *before = catcher; uint32_t s0 = sp, l0 = lsp; volatile uint32_t r = 0;
	catcher = &here; wasm_depth++;
	if (!setjmp(here)) { if (n) memcpy(&stk[sp], a, n * sizeof(wval)); sp += n; run(k); if (types[fn[k].type].nr) r = S.u32; }
	wasm_depth--; catcher = before; sp = s0; lsp = l0; return r; }

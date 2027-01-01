/* wasm.h - the interpreter of WebAssembly (wasm.c) and what it needs from the bridge (bridge.c) */
#ifndef WASM_H
#define WASM_H
#include <stddef.h>
#include <stdint.h>
typedef union { uint64_t u; int64_t i; uint32_t u32; int32_t i32; float f; double d; } wval;
typedef void (*whost)(wval *a);                    /* a: the arguments, a[0]: the result */
int wasm_load(const uint8_t *bytes, size_t size);  /* 1 - ready, the program before it is freed */
void wasm_free(void);
int wasm_export(const char *name);                 /* the index of the function, -1 - none */
int wasm_table(uint32_t i);                        /* the function of a procedure pointer of the program */
/* A program which was stopped (wasm_stopped) runs no more, 0 is returned */
uint32_t wasm_call(int func, int nargs, const wval *args);
void wasm_stop(const char *error);                 /* "" - a usual end; the calls return at their next host function */
void wasm_unwind(void);                            /* leaves the innermost wasm_call, only from a host function */
int wasm_resize(uint32_t size);                    /* the memory grows to this size, 0 - impossible */
uint64_t wasm_size(void);
extern uint8_t *wasm_mem;                          /* moves when the memory grows */
extern int wasm_stopped, wasm_depth;
extern char wasm_error[512];
extern char *wasm_stack_end;                       /* the recursion stops here, before the end of the stack of the thread */
whost host_find(const char *module, const char *name);
void wasm_tick(void);                              /* called now and then while the program calculates */
#endif

/* bridge.h - a program of WebAssembly (wasm.c) in the app of the IDE: bridge.c gives it the functions of Apple/mffApple.h
   (bridge_gen.h, made by build.py) and the ones of its C library, ProgramHost.m the window, the console and the events */
#ifndef BRIDGE_H
#define BRIDGE_H
#include "wasm.h"
/* 1 - started (the program may have ended already), 0 - no program. arguments: separated by spaces */
int program_start(const uint8_t *bytes, size_t size, const char *folder, const char *arguments);
/* The main procedure waits in App.Run: the events go on, the program lives until mffAppTerminate */
extern int program_runs, program_exit_code;
/* Frees the views, the timers and the memory of the program */
void program_free(void);
/* The events of the controls and the keys of the console */
void program_OnClick(void *c); void program_OnChange(void *c, int what); void program_OnDblClick(void *c); int program_OnExpand(void *c, int i, int k);
void program_OnMouse(void *c, int k, int b, int x, int y, int s); int program_OnKey(void *c, int k, int key, int s); void program_OnResize(void *c, int w, int h);
void program_OnMove(void *c, int x, int y); void program_OnClose(void *c); void program_OnTimer(void *c); void program_OnPaint(void *c); void program_OnMenu(int i);
void program_key(int code, int special);
/* ProgramHost.m */
void program_print(const char *text, size_t length);
char *program_input(void);                         /* with malloc, NULL - nothing */
void program_console(int clear, int *columns, int *rows);
void program_sleep(int milliseconds);
#endif

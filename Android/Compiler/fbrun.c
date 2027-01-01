/* fbrun.c: compiles and runs the programs of the Android IDE on the device itself

   fbc (libfbc.so) writes the program as C code (-gen gcc -r). An app may not start files which it wrote itself
   (targetSdk 29 and newer), so there is no executable: this program (libfbrun.so, in the folder of the native
   libraries of the APK) has TinyCC and the runtime of FreeBASIC in it, compiles the C code to its own memory and
   calls it.

   libfbrun.so [-check] [-delete] program.c ... [-- arguments of the program]
   -check: only compiles, the exit code is 0 or 1
   -delete: the C files are deleted after they are read

   With FORM_LIBRARY it is a library (libfbform.so) for the programs with forms (fbc -dll): ProgramActivity.java loads
   it in a process of its own, the program runs in that process and its JNI functions (MyFbFramework) become the
   native methods of mffActivity. Built by build-compiler.bat */

#include "libtcc.c"
#include <signal.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#ifdef FORM_LIBRARY
#include <jni.h>
#include <pthread.h>
#include <sys/file.h>
#endif

/* tcc.h hides them */
#undef malloc
#undef free
#undef strdup

static char program_path[PATH_MAX];

/* The input and the output are pipes of the console: the runtime sees them as a terminal (Input shows its prompt).
   A program with forms has no console */
int isatty(int fd)
{
#ifdef FORM_LIBRARY
    return 0;
#else
    return fd >= 0 && fd <= 2;
#endif
}

#ifdef __i386__
/* The runtime of FreeBASIC for x86 was built for an older Android */
void (*bsd_signal(int number, void (*handler)(int)))(int)
{
    return signal(number, handler);
}
#endif

/* ExePath and Command(0) of the program: its folder, not the one of this file */
ssize_t readlink(const char *path, char *buffer, size_t size)
{
    size_t length = strlen(program_path);
    if (strcmp(path, "/proc/self/exe") || !length)
        return syscall(__NR_readlinkat, AT_FDCWD, path, buffer, size);
    if (length > size)
        length = size;
    memcpy(buffer, program_path, length);
    return length;
}

/* The builtins of gcc in the C code of fbc which TinyCC does not have */
static const char prologue[] =
#define F1(f) "#define __builtin_" #f " " #f "\n#define __builtin_" #f "f " #f "f\ndouble " #f "(double); float " #f "f(float);\n"
    F1(sqrt) F1(sin) F1(cos) F1(tan) F1(asin) F1(acos) F1(atan) F1(exp) F1(log) F1(floor) F1(fabs) F1(nearbyint)
    "#define __builtin_atan2 atan2\n#define __builtin_atan2f atan2f\n"
    "double atan2(double, double); float atan2f(float, float);\n"
    "#define __builtin_llabs llabs\n#define __builtin_abs abs\n"
    "long long llabs(long long); int abs(int);\n"
    "#define __builtin_inf() (1.0 / 0.0)\n#define __builtin_inff() (1.0f / 0.0f)\n"
    "#define __builtin_nan(s) (0.0 / 0.0)\n#define __builtin_nanf(s) (0.0f / 0.0f)\n";

static int errors;

static void on_error(void *opaque, const char *message)
{
    fprintf(stderr, "%s\n", message);
    errors++;
}

/* fbc -dll: the main code of the program is a constructor, and it is before the one of the shared objects. It becomes
   the function fb_program_main, which is called after all constructors. The text keeps its length */
static void patch_main(char *text)
{
    static const char declaration[] = "static void __fb_DllMain_ctor( void ) __attribute__(( constructor ));";
    static const char definition[] = "__attribute__(( constructor )) static void __fb_DllMain_ctor( void )";
    static const char name[] = "void fb_program_main( void )";
    char *found = strstr(text, declaration);
    if (found)
        memset(found, ' ', sizeof(declaration) - 1);
    found = strstr(text, definition);
    if (found) {
        memset(found, ' ', sizeof(definition) - 1);
        memcpy(found, name, sizeof(name) - 1);
    }
}

#ifdef __i386__
/* fbc for x86 converts floating point numbers to integers with inline assembler (fld, fistp) which TinyCC does not
   accept: nearbyint rounds the same way */
static void patch_conversions(char *text)
{
    static const char conversion[] = "result = nearbyint( value );";
    char *found = text, *last;
    while ((found = strstr(found, "__asm__("))) {
        /* only the ones of fbc: the Asm blocks of the program stay */
        last = found + strcspn(found, "\"");
        if (strncmp(last, "\"fld", 4) || last - found > 16 || !(last = strstr(last, ":\"st\"")) || !(last = strstr(last, ");"))) {
            found++;
            continue;
        }
        last += 2;
        memset(found, ' ', last - found);
        memcpy(found, conversion, sizeof(conversion) - 1);
        found = last;
    }
}
#endif

static int add_program(TCCState *s, const char *file_name)
{
    FILE *f = fopen(file_name, "rb");
    char *text, line[PATH_MAX + 16];
    long size;
    size_t length;
    int result;

    if (!f) {
        fprintf(stderr, "%s: %s\n", file_name, strerror(errno));
        return -1;
    }
    fseek(f, 0, SEEK_END);
    size = ftell(f);
    rewind(f);
    length = sprintf(line, "#line 1 \"%.*s\"\n", PATH_MAX - 1, file_name);
    text = malloc(sizeof(prologue) + length + size);
    memcpy(text, prologue, sizeof(prologue) - 1);
    memcpy(text + sizeof(prologue) - 1, line, length);
    length += sizeof(prologue) - 1;
    length += fread(text + length, 1, size, f);
    text[length] = 0;
    fclose(f);
    patch_main(text);
#ifdef __i386__
    patch_conversions(text);
#endif
    result = tcc_compile_string(s, text);
    free(text);
    return result;
}

/* The functions of the runtime, of this program and of the system which the program calls */
static void resolve_symbols(TCCState *s)
{
    void *library = RTLD_DEFAULT;
#ifdef FORM_LIBRARY
    /* the library of an app is not in the global scope: itself and the libraries which it needs */
    Dl_info info;
    if (dladdr((void *)resolve_symbols, &info))
        library = dlopen(info.dli_fname, RTLD_NOW);
#endif
    int i, count = s->symtab->data_offset / sizeof(ElfW(Sym));
    for (i = 1; i < count; i++) {
        ElfW(Sym) *sym = (ElfW(Sym) *)s->symtab->data + i;
        const char *name = (char *)s->symtab->link->data + sym->st_name;
        void *address;
        if (sym->st_shndx == SHN_UNDEF && *name && (address = dlsym(library, name)))
            tcc_add_symbol(s, name, address);
    }
}

/* tcc_relocate takes the memory with malloc: the addresses of malloc have a tag in the upper byte on ARM64 */
static int relocate_program(TCCState *s)
{
    int size = tcc_relocate_ex(s, NULL, 0);
    void *memory;
    if (size < 0)
        return -1;
    memory = mmap(NULL, size + PAGESIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (memory == MAP_FAILED) {
        fprintf(stderr, "mmap: %s\n", strerror(errno));
        return -1;
    }
    return tcc_relocate_ex(s, memory, 0);
}

/* The constructors and the destructors of the modules (the ones of a program with forms do not run: like in an APK its
   process is ended) */
#ifndef FORM_LIBRARY
static void (**destructors)(void);
static int destructor_count;
#endif

/* The functions between the symbols name_start and name_end, which TinyCC makes */
static int function_array(TCCState *s, const char *name, void *array)
{
    char symbol[64];
    char *start, *end;
    sprintf(symbol, "%s_start", name);
    start = tcc_get_symbol(s, symbol);
    sprintf(symbol, "%s_end", name);
    end = tcc_get_symbol(s, symbol);
    *(void **)array = start;
    return start && end ? (end - start) / sizeof(void *) : 0;
}

#ifndef FORM_LIBRARY
static void run_destructors(void)
{
    while (destructor_count)
        destructors[--destructor_count]();
}

int main(int argc, char **argv, char **envp)
{
    TCCState *s;
    int i = 1, j, count, result, check = 0, delete = 0;
    char *dot;
    int (*program)(int, char **, char **);
    void (**constructors)(int, char **, char **);

    for (; i < argc && argv[i][0] == '-'; i++) {
        if (!strcmp(argv[i], "-check"))
            check = 1;
        else if (!strcmp(argv[i], "-delete"))
            delete = 1;
        else
            break;
    }
    if (i >= argc) {
        fprintf(stderr, "libfbrun.so [-check] [-delete] program.c ... [-- arguments]\n");
        return 1;
    }
    s = tcc_new();
    tcc_set_error_func(s, NULL, on_error);
    tcc_set_options(s, "-w -nostdlib");
    tcc_set_output_type(s, TCC_OUTPUT_MEMORY);
    snprintf(program_path, sizeof(program_path), "%s", argv[i]);
    for (; i < argc && strcmp(argv[i], "--"); i++) {
        result = add_program(s, argv[i]);
        if (delete)
            unlink(argv[i]);
        if (result < 0)
            return 1;
    }
    resolve_symbols(s);
    if (relocate_program(s) < 0 || errors)
        return 1;
    program = tcc_get_symbol(s, "main");
    if (check && !program)
        program = tcc_get_symbol(s, "fb_program_main");
    if (!program) {
        fprintf(stderr, "main: not found\n");
        return 1;
    }
    if (check)
        return 0;

    if ((dot = strrchr(program_path, '.')) && !strcmp(dot, ".c"))
        *dot = 0;
    /* the arguments of the program after its name */
    if (i == argc)
        i--;
    argv += i;
    argc -= i;
    argv[0] = program_path;
    if ((destructor_count = function_array(s, "__fini_array", &destructors)))
        atexit(run_destructors);
    count = function_array(s, "__init_array", &constructors);
    for (j = 0; j < count; j++)
        constructors[j](argc, argv, envp);
    fflush(NULL);
    errno = 0;
    return program(argc, argv, envp);
}

#else

/* The functions of MyFbFramework (AddToPackage in its sources) for the native methods of the class */
static void register_natives(JNIEnv *env, TCCState *s, const char *class_name, const char *const (*methods)[2])
{
    char symbol[128];
    jclass class = (*env)->FindClass(env, class_name);
    const char *c;
    if (!class) {
        (*env)->ExceptionClear(env);
        return;
    }
    for (; (*methods)[0]; methods++) {
        JNINativeMethod method = { (char *)(*methods)[0], (char *)(*methods)[1], NULL };
        char *d = symbol + sprintf(symbol, "Java_");
        for (c = class_name; *c; c++)
            *d++ = *c == '/' ? '_' : *c;
        sprintf(d, "_%s", method.name);
        /* a program without a TextBox or a timer does not have their functions */
        if ((method.fnPtr = tcc_get_symbol(s, symbol)) && (*env)->RegisterNatives(env, class, &method, 1) < 0) {
            fprintf(stderr, "RegisterNatives: %s\n", symbol);
            (*env)->ExceptionClear(env);
        }
    }
}

#define VIEW "Landroid/view/View;"
static const char *const activity_methods[][2] = {
    { "onCreate", "(Ljava/lang/Object;)V" }, { "onPaint", "(" VIEW ")V" }, { "onViewTouch", "(" VIEW "III)V" },
    { "onViewKey", "(" VIEW "III)V" }, { "onTimer", "(J)V" }, { "onListChange", "(" VIEW "I)V" },
    { "onClick", "(" VIEW ")V" }, { "onLayoutChange", "(" VIEW "IIIIIIII)V" },
    { "onExternalEvent", "(Ljava/lang/String;)V" }, { "mainMenuCaptions", "()Ljava/lang/String;" },
    { "onMainMenu", "(I)V" }, { NULL, NULL }
};
static const char *const edit_methods[][2] = {
    { "onTextChanged", "(Ljava/lang/CharSequence;III)V" }, { NULL, NULL }
};

/* Print and the messages of the errors go to a file which the IDE shows in Output while the program runs. A thread
   writes it: only the first OUTPUT_SIZE bytes, the rest is lost, the program never waits for the IDE. The file is
   locked until the end of the process */
#define OUTPUT_SIZE 1000000
static int output_pipe[2], output_file;
static volatile int output_closed;

/* the OpenGL library of the Android emulator writes such lines to stdout too */
static const char emulator_line[] = "s_gl";

static void *write_output(void *unused)
{
    char buffer[4096], *line, *next;
    ssize_t count = 0, added, size = 0;
    int skip = 0, start = 1;
    /* the beginning of a line stays in the buffer until it is clear which one it is */
    while ((added = read(output_pipe[0], buffer + count, sizeof(buffer) - count)) > 0) {
        count += added;
        for (line = buffer; count > 0; line = next) {
            if (start) {
                size_t length = sizeof(emulator_line) - 1;
                if (!memcmp(line, emulator_line, (size_t)count < length ? (size_t)count : length)) {
                    if ((size_t)count < length)
                        break;
                    skip = 1;
                } else
                    skip = 0;
            }
            next = memchr(line, '\n', count);
            start = next != NULL;
            next = next ? next + 1 : line + count;
            if (!skip && size < OUTPUT_SIZE)
                size += write(output_file, line, next - line);
            count -= next - line;
        }
        memmove(buffer, line, count);
    }
    if (count > 0)
        write(output_file, buffer, count);
    output_closed = 1;
    return NULL;
}

/* the last lines before exit() (a run-time error) */
static void close_output(void)
{
    int i;
    fflush(stdout);
    close(1);
    close(2);
    /* not longer: a program started by Shell can have the pipe too */
    for (i = 0; i < 50 && !output_closed; i++)
        usleep(10000);
}

/* A crash: its name goes to the output, then Android ends the process as before */
static const struct { int number; const char *text; } crash_signals[] = {
    { SIGSEGV, "\nSegmentation fault\n" }, { SIGBUS, "\nBus error\n" }, { SIGFPE, "\nFloating point exception\n" },
    { SIGILL, "\nIllegal instruction\n" }
};
#define CRASH_COUNT (sizeof(crash_signals) / sizeof(crash_signals[0]))
static struct sigaction old_actions[CRASH_COUNT];

static void on_crash(int number, siginfo_t *info, void *context)
{
    size_t i;
    /* what was printed before it */
    usleep(50000);
    for (i = 0; i < CRASH_COUNT; i++)
        if (crash_signals[i].number == number) {
            write(output_file, crash_signals[i].text, strlen(crash_signals[i].text));
            /* the instruction fails again, now with the handler of Android */
            sigaction(number, &old_actions[i], NULL);
        }
}

static void catch_crashes(void)
{
    struct sigaction action;
    size_t i;
    memset(&action, 0, sizeof(action));
    action.sa_sigaction = on_crash;
    action.sa_flags = SA_SIGINFO | SA_ONSTACK;
    for (i = 0; i < CRASH_COUNT; i++)
        sigaction(crash_signals[i].number, &action, &old_actions[i]);
}

static void open_output(const char *name)
{
    char new_name[PATH_MAX];
    pthread_t thread;
    snprintf(new_name, sizeof(new_name), "%s.new", name);
    output_file = open(new_name, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
    if (output_file < 0 || pipe(output_pipe) < 0)
        return;
    flock(output_file, LOCK_EX);
    rename(new_name, name);
    fcntl(output_pipe[0], F_SETFD, FD_CLOEXEC);
    dup2(output_pipe[1], 1);
    dup2(output_pipe[1], 2);
    close(output_pipe[1]);
    setvbuf(stdout, NULL, _IOLBF, 1024);
    if (!pthread_create(&thread, NULL, write_output, NULL))
        atexit(close_output);
    catch_crashes();
}

/* files: the C files (deleted after they are read), a line for each. output: the file of the output. False - the program was not
   started */
JNIEXPORT jboolean JNICALL Java_com_visualfbeditor_ide_ProgramActivity_runProgram(JNIEnv *env, jclass activity, jstring files, jstring output)
{
    const char *text = (*env)->GetStringUTFChars(env, files, NULL), *output_name = (*env)->GetStringUTFChars(env, output, NULL);
    char *names = strdup(text), *name, *next;
    void (**constructors)(int, char **, char **), (*program)(void);
    static char *arguments[] = { program_path, NULL };
    int i, count, result = 0;
    TCCState *s = tcc_new();

    open_output(output_name);
    (*env)->ReleaseStringUTFChars(env, files, text);
    (*env)->ReleaseStringUTFChars(env, output, output_name);
    tcc_set_error_func(s, NULL, on_error);
    tcc_set_options(s, "-w -nostdlib");
    tcc_set_output_type(s, TCC_OUTPUT_MEMORY);
    for (name = names; name && *name; name = next) {
        if ((next = strchr(name, '\n')))
            *next++ = 0;
        if (!*program_path) {
            snprintf(program_path, sizeof(program_path), "%s", name);
            if (strlen(program_path) > 2)
                program_path[strlen(program_path) - 2] = 0;
        }
        if (add_program(s, name) < 0)
            result = -1;
        unlink(name);
    }
    if (result < 0)
        return JNI_FALSE;
    resolve_symbols(s);
    if (relocate_program(s) < 0 || errors)
        return JNI_FALSE;
    program = tcc_get_symbol(s, "fb_program_main");
    if (!program) {
        fprintf(stderr, "fb_program_main: not found\n");
        return JNI_FALSE;
    }
    register_natives(env, s, "com/visualfbeditor/ide/mffActivity", activity_methods);
    register_natives(env, s, "com/visualfbeditor/ide/mffEditText", edit_methods);
    count = function_array(s, "__init_array", &constructors);
    for (i = 0; i < count; i++)
        constructors[i](1, arguments, environ);
    errno = 0;
    program();
    return JNI_TRUE;
}
#endif

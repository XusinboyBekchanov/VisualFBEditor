#!/bin/bash
# Builds the packages of the targets for Settings/TargetPacks.ini (#689) on Linux (Ubuntu) or macOS.
#
#   build-target-packs.sh tools <sources> <work> <target>...   as, ld and gcc for this computer
#       <sources>: binutils-*.tar.xz, gcc-*.tar.xz, gmp-*.tar.xz, mpfr-*.tar.xz, mpc-*.tar.gz of ftp.gnu.org
#       <target>:  x86_64-linux-gnu arm-linux-gnueabihf aarch64-linux-gnu x86_64-w64-mingw32
#       x86_64-linux-gnu is used for linux-x86, linux-x86_64 and freebsd-x86_64, x86_64-w64-mingw32 for win32 and win64
#   build-target-packs.sh linux <fbc sources> <fbc> <work> <x86|x86_64|arm|aarch64>
#       the libraries of FreeBASIC and the files for the link; the development files of the target must be installed
#   build-target-packs.sh freebsd <fbc sources> <fbc> <work> <base.txz>
#       the libraries of FreeBASIC for freebsd-x86_64 (clang), base.txz is of download.freebsd.org
#
# The results are in <work>/out: bin/<target>/..., lib/<target>/... The shared libraries for the link have only the names of
# the functions (stubs), the program takes the real ones of the system where it runs.
set -e
JOBS=${JOBS:-$( (nproc || sysctl -n hw.ncpu) 2>/dev/null )}
LIBS="c m dl pthread tinfo ncurses X11 Xext Xpm Xrandr Xrender Xcursor Xi GL ffi gtk-x11-2.0 gdk-x11-2.0 gtk-3 gdk-3 gtk-4 gdk_pixbuf-2.0
  pango-1.0 pangocairo-1.0 pangoft2-1.0 atk-1.0 cairo cairo-gobject gio-2.0 gobject-2.0 glib-2.0 gmodule-2.0 gthread-2.0
  graphene-1.0 harfbuzz fontconfig freetype"

unpack() { # the directory of the sources $2-*, unpacked to $1
  set -e # it is not inherited by $(...)
  local d
  d=$(ls -d "$1"/$2-[0-9]*/ 2>/dev/null | head -1)
  if [ -z "$d" ]; then
    rm -rf "$1/.new"; mkdir "$1/.new"; tar -C "$1/.new" -xf "$(ls "$SOURCES"/$2-[0-9]*.tar.* | head -1)"
    mv "$1/.new"/* "$1/"; d=$(ls -d "$1"/$2-[0-9]*/ | head -1)
  fi
  echo "${d%/}"
}

ids() { # the targets of fbc which use the tools of $1
  case $1 in
    x86_64-linux-gnu) echo linux-x86 linux-x86_64 freebsd-x86_64;;
    arm-linux-gnueabihf) echo linux-arm;;
    aarch64-linux-gnu) echo linux-aarch64;;
    x86_64-w64-mingw32) echo win32 win64;;
  esac
}

tools() {
  SOURCES=$(cd "$1" && pwd); mkdir -p "$2/src" "$2/out"; local W T B G P L= more i zlib=
  W=$(cd "$2" && pwd); shift 2
  B=$(unpack "$W/src" binutils); G=$(unpack "$W/src" gcc)
  # Relative paths for configure: gcc of MinGW does not open #include "/d/..." of MSYS2 (gmp)
  local RB=../src/${B##*/} RG=../src/${G##*/}
  for i in gmp mpfr mpc; do [ -e "$G/$i" ] || ln -s "$(unpack "$W/src" $i)" "$G/$i"; done
  # Linux: static programs run in every distribution. Windows (MSYS2): they need no DLLs
  case $(uname) in
    Darwin) zlib=--with-system-zlib;; # the zlib of these sources does not compile with the new SDKs
    Linux) L=-static;;
    # The newest gcc of MSYS2 has C23 and C++20 by default, the sources of gcc 14 do not compile with them
    *) L=-static; export CC="gcc -std=gnu17" CXX="g++ -std=gnu++17";;
  esac
  for T in "$@"; do
    P=$W/inst/$T; more=
    case $T in arm-*) more="--with-arch=armv7-a --with-fpu=vfpv3-d16 --with-float=hard";;
      # The programs of 32 bits too, no libraries of them are needed here
      x86_64-linux-gnu) more=--enable-multilib;; esac
    mkdir -p "$W/b-$T" "$W/g-$T"
    ( cd "$W/b-$T" && { [ -f Makefile ] || "$RB/configure" --prefix="$P" --target=$T --disable-nls --disable-gdb --disable-gdbserver --disable-sim \
        $zlib --disable-gprofng --disable-werror --disable-shared --enable-static --disable-plugins --without-zstd --enable-new-dtags=no MAKEINFO=true
      # -all-static is an option of libtool only, configure needs the one of the compiler
      make -j$JOBS LDFLAGS="$L" configure-host MAKEINFO=true
      make -j$JOBS LDFLAGS="$( [ -n "$L" ] && echo -all-static )" all-gas all-binutils all-ld MAKEINFO=true
      make install-gas install-ld install-binutils MAKEINFO=true; } ) > "$W/binutils-$T.log" 2>&1
    export PATH="$P/bin:$PATH"
    # Only the compiler of C: fbc gives it -S and -nostdinc, it needs no headers and no libraries
    ( cd "$W/g-$T" && { [ -f Makefile ] || "$RG/configure" --prefix="$P" --target=$T --enable-languages=c --disable-nls --disable-shared \
        --disable-bootstrap --disable-libssp --disable-lto --disable-plugin --without-headers --with-newlib --without-zstd --without-isl $zlib $more MAKEINFO=true
      make -j$JOBS LDFLAGS="$L" all-gcc MAKEINFO=true; make install-gcc MAKEINFO=true; } ) > "$W/gcc-$T.log" 2>&1
    toolsout "$W" $T
  done
}

toolsout() { # copies the tools of target $2 to out/tools-<id> and out/gcc-<id>
  local W=$1 T=$2 id P=$1/inst/$2 V x= n O
  [ -f "$P/bin/$T-as.exe" ] && x=.exe
  V=$(ls "$P/libexec/gcc/$T" | head -1)
  for id in $(ids $T); do
    O=$W/out/tools-$id; mkdir -p "$O/bin/$id" "$O/share/licenses/binutils"
    for n in as ld ar; do cp "$P/bin/$T-$n$x" "$O/bin/$id/$n$x"; done
    case $id in win*) for n in dlltool windres; do cp "$P/bin/$T-$n$x" "$O/bin/$id/$n$x"; done;; esac
    strip "$O/bin/$id"/* 2>/dev/null || true
    cp "$(unpack "$W/src" binutils)"/COPYING* "$O/share/licenses/binutils/"
    # gcc finds cc1 from its own folder: bin/<id>/../libexec/gcc/<target>/<version>
    O=$W/out/gcc-$id; mkdir -p "$O/bin/$id" "$O/bin/libexec/gcc/$T/$V" "$O/share/licenses/gcc"
    cp "$P/bin/$T-gcc$x" "$O/bin/$id/gcc$x"; cp "$P/libexec/gcc/$T/$V/cc1$x" "$O/bin/libexec/gcc/$T/$V/"
    strip "$O/bin/$id/gcc$x" "$O/bin/libexec/gcc/$T/$V/cc1$x" 2>/dev/null || true
    cp "$(unpack "$W/src" gcc)"/COPYING* "$O/share/licenses/gcc/"
  done
}

crt1() { # the start of a program for glibc 2.17 and newer: crt1.o of a new glibc does not work with the ones before 2.34
  cat <<'E'
typedef void (*initfn)(int, char **, char **);
extern int main(int, char **, char **);
extern void _init(void);
extern initfn __init_array_start[] __attribute__((visibility("hidden"))), __init_array_end[] __attribute__((visibility("hidden")));
extern int __libc_start_main(int (*)(int, char **, char **), int, char **, initfn, void (*)(void), void (*)(void), void *);
static void init(int argc, char **argv, char **envp) {
  _init();
  long n = __init_array_end - __init_array_start;
  for (long i = 0; i < n; i++) __init_array_start[i](argc, argv, envp);
}
static void fini(void) {}
__attribute__((used, noreturn)) void __fb_start_c(long *sp, void (*rtld_fini)(void)) {
  __libc_start_main(main, (int)sp[0], (char **)(sp + 1), init, fini, rtld_fini, sp);
  for (;;) __builtin_trap();
}
int __data_start = 0;
extern int data_start __attribute__((weak, alias("__data_start")));
const int _IO_stdin_used = 0x20001;
#if defined(__x86_64__)
__asm__(".text\n.globl _start\n.type _start,@function\n_start:\n xorl %ebp,%ebp\n movq %rdx,%rsi\n movq %rsp,%rdi\n andq $-16,%rsp\n call __fb_start_c\n hlt\n");
#elif defined(__i386__)
__asm__(".text\n.globl _start\n.type _start,@function\n_start:\n xorl %ebp,%ebp\n movl %esp,%eax\n andl $-16,%esp\n subl $8,%esp\n pushl %edx\n pushl %eax\n call __fb_start_c\n hlt\n");
#elif defined(__aarch64__)
__asm__(".text\n.globl _start\n.type _start,%function\n_start:\n mov x29,#0\n mov x30,#0\n mov x1,x0\n mov x0,sp\n bl __fb_start_c\n brk #1\n");
#elif defined(__arm__)
__asm__(".text\n.arm\n.globl _start\n.type _start,%function\n_start:\n mov fp,#0\n mov lr,#0\n mov r1,r0\n mov r0,sp\n bic sp,sp,#7\n bl __fb_start_c\n udf #0\n");
#endif
E
}

join() { # adds the objects of the library $2 and the objects $4... to the library $1, $3 is ar
  local d=$(mktemp -d) to=$1 from=$2 ar=$3; shift 3
  ( cd "$d" && $ar x "$from" && for f in *; do mv "$f" "nonshared-$f"; done )
  $ar rs "$to" "$d"/* "$@"; rm -rf "$d"
}

compat() { # these functions were in libc_nonshared.a before glibc 2.33, the programs with them run in the older ones too
  cat <<'E'
#if defined(__x86_64__)
#define V 1
#elif defined(__aarch64__)
#define V 0
#else
#define V 3
#endif
#define W(n, x) extern int __##x(int, const char *, void *); __attribute__((visibility("hidden"))) int n(const char *f, void *b) { return __##x(V, f, b); }
#define F(n, x) extern int __##x(int, int, void *); __attribute__((visibility("hidden"))) int n(int f, void *b) { return __##x(V, f, b); }
#define A(n, x) extern int __##x(int, int, const char *, void *, int); __attribute__((visibility("hidden"))) int n(int d, const char *f, void *b, int l) { return __##x(V, d, f, b, l); }
W(stat, xstat) W(lstat, lxstat) F(fstat, fxstat) A(fstatat, fxstatat)
W(stat64, xstat64) W(lstat64, lxstat64) F(fstat64, fxstat64) A(fstatat64, fxstatat64)
E
}

# A shared library with the names of $2 only: stub <out> <library>[,<more libraries>] <compiler...>. The SONAME is of the first one
stub() {
  python3 - "$@" <<'E'
import os, re, subprocess, sys, tempfile
out, sources, cc = sys.argv[1], sys.argv[2].split(','), sys.argv[3:]
source = sources[0]
info = subprocess.check_output(['readelf', '-W', '-d', source], text=True)
soname = re.search(r'soname: \[(.*?)\]', info)
soname = soname.group(1) if soname else os.path.basename(source)
def number(version):
    m = re.fullmatch(r'GLIBC_(\d+)\.(\d+)(?:\.(\d+))?', version or '')
    return tuple(int(x or 0) for x in m.groups()) if m else None
# environ and __progname of crt1.o, which libc of FreeBSD takes from the program: ld exports them only when a library needs them
symbols, needed = {}, set()
for line in ''.join(subprocess.check_output(['readelf', '-W', '--dyn-syms', x], text=True) for x in sources).splitlines():
    p = line.split()
    if len(p) >= 8 and p[6] == 'UND' and p[4] == 'GLOBAL' and p[7] in ('environ', '__progname'): needed.add(p[7])
    if len(p) < 8 or p[6] in ('UND', 'ABS') or p[4] not in ('GLOBAL', 'WEAK', 'UNIQUE') or p[3] not in ('FUNC', 'OBJECT', 'IFUNC', 'NOTYPE', 'TLS'):
        continue
    name, _, version = p[7].partition('@')
    symbols.setdefault(name, []).append((version.lstrip('@'), version.startswith('@') or not version, p[3], int(p[2], 0)))
functions, data, tls, versions = [], [], [], {}
for name, found in sorted(symbols.items()):
    if name in ('stat', 'lstat', 'fstat', 'fstatat', 'stat64', 'lstat64', 'fstat64', 'fstatat64') and soname == 'libc.so.6': continue
    glibc = [x for x in found if number(x[0])]
    if glibc:
        # The newest version up to glibc 2.17: the program runs in the old distributions too. FreeBSD and others: the default one
        old = [x for x in glibc if number(x[0]) <= (2, 17, 0)]
        x = max(old, key=lambda x: number(x[0])) if old else ([y for y in glibc if y[1]] or glibc)[0]
    else:
        x = ([y for y in found if y[1]] or found)[0]
        if not x[1]: continue
    version, _, kind, size = x
    if version in (name, soname): continue
    if version.startswith('GLIBC_PRIVATE') or version.startswith('FBSDprivate'): continue
    keep = version if glibc or version.startswith('FBSD_') else ''
    if keep: versions.setdefault(keep, []).append(name)
    label = '"%s"' % name
    if kind in ('FUNC', 'IFUNC', 'NOTYPE'):
        functions.append('.globl %s\n.type %s,%%function\n%s:\n' % (label, label, label))
    elif kind == 'OBJECT':
        data.append('.balign 32\n.globl %s\n.type %s,%%object\n.size %s,%d\n%s: .zero %d\n' % (label, label, label, max(size, 1), label, max(size, 1)))
    elif kind == 'TLS':
        tls.append('.balign 16\n.globl %s\n.type %s,%%tls_object\n.size %s,%d\n%s: .zero %d\n' % (label, label, label, max(size, 1), label, max(size, 1)))
with tempfile.TemporaryDirectory() as d:
    open(d + '/s.s', 'w').write('.text\n' + ''.join(functions) + '.long 0\n.bss\n' + ''.join(data) + '.section .tbss,"awT",%nobits\n' + ''.join(tls) + ('.data\n' if needed else '') + ''.join('.quad "%s"\n' % n for n in sorted(needed)) + '.section .note.GNU-stack,"",%progbits\n')
    more = []
    if versions:
        open(d + '/s.map', 'w').write(''.join('%s { global: %s };\n' % (v, ' '.join('"%s";' % n for n in names)) for v, names in versions.items()))
        more = ['-Wl,--version-script=' + d + '/s.map']
    subprocess.check_call(cc + ['-shared', '-nostdlib', '-Wl,--build-id=none', '-Wl,-soname,' + soname] + more + ['-o', out, d + '/s.s'])
E
}

linux() {
  local F=$1 FBC=$2 W A=$4 ID=linux-$4 CC M S X O l f OC=objcopy AR=ar
  # Functions of glibc which are not everywhere are not needed
  local more="-fno-stack-protector -U_FORTIFY_SOURCE"
  mkdir -p "$3"; W=$(cd "$3" && pwd); O=$W/out/lib-$ID/lib/$ID; S=$W/fbc-$ID
  case $A in
    x86) CC="gcc -m32"; X=/usr/lib/i386-linux-gnu; M="MULTILIB=32";;
    x86_64) CC=gcc; X=/usr/lib/x86_64-linux-gnu; M=;;
    arm) CC=arm-linux-gnueabihf-gcc; X=/usr/lib/arm-linux-gnueabihf; M=TARGET=arm-linux-gnueabihf
      # time_t of 32 bits: the functions with 64 bits are only in glibc 2.34 and newer
      more="$more -U_TIME_BITS"; OC=arm-linux-gnueabihf-objcopy; AR=arm-linux-gnueabihf-ar;;
    aarch64) CC=aarch64-linux-gnu-gcc; X=/usr/lib/aarch64-linux-gnu; M=TARGET=aarch64-linux-gnu; OC=aarch64-linux-gnu-objcopy; AR=aarch64-linux-gnu-ar;;
  esac
  mkdir -p "$O"
  # A folder with ffi.h of the target
  [ -n "$TARGET_INCLUDE" ] && more="$more -I$TARGET_INCLUDE"
  if [ ! -f "$S/lib/freebasic/$ID/libfb.a" ]; then
    rm -rf "$S"; cp -r "$F" "$S"; mkdir -p "$S/include"; ln -sfn ../inc "$S/include/freebasic"
    # ffi.h of the 64-bit package has the 32-bit part too
    make -C "$S" -j$JOBS rtlib gfxlib2 FBC="$FBC -i $S/inc" $M CFLAGS="-O2 $more -idirafter /usr/include/x86_64-linux-gnu" > "$W/fbc-$ID.log" 2>&1
  fi
  cp "$S/lib/freebasic/$ID"/* "$O/"
  # The names of glibc 2.38 are not in the older ones
  for f in "$O"/libfb*.a; do $OC --redefine-sym fcntl64=fcntl --redefine-sym __isoc23_scanf=__isoc99_scanf --redefine-sym __isoc23_strtol=strtol --redefine-sym __isoc23_sscanf=__isoc99_sscanf \
    --redefine-sym __isoc23_strtoul=strtoul --redefine-sym __isoc23_strtoll=strtoll --redefine-sym __isoc23_strtoull=strtoull "$f" 2>/dev/null || true; done
  crt1 > "$W/crt1-$A.c"; $CC -O2 -fno-pic -fno-stack-protector -fno-asynchronous-unwind-tables -fcf-protection=none -c "$W/crt1-$A.c" -o "$O/crt1.o" 2>/dev/null ||
    $CC -O2 -fno-pic -fno-stack-protector -fno-asynchronous-unwind-tables -c "$W/crt1-$A.c" -o "$O/crt1.o"
  for f in crti.o crtn.o crtbegin.o crtbeginS.o crtend.o crtendS.o libgcc.a libgcc_eh.a; do cp "$($CC -print-file-name=$f)" "$O/"; done
  for l in $LIBS; do
    f=$X/lib$l.so
    case $l in c) f=$X/libc.so.6;; m) f=$X/libm.so.6;; dl) f=$X/libdl.so.2;; pthread) f=$X/libpthread.so.0;; esac
    case $l in c|m|dl|pthread) [ -e "$f" ] || f=$($CC -print-file-name=${f##*/});; esac
    # libncurses.so is a linker script in some distributions
    [ $l = ncurses ] && { f=$X/libncurses.so.6; [ -e "$f" ] || f=/usr/lib/x86_64-linux-gnu/libncurses.so.6; }
    # Other libraries have the same names for every processor
    [ -e "$f" ] || f=/usr/lib/x86_64-linux-gnu/lib$l.so
    [ -e "$f" ] || { echo "$ID: no $l"; continue; }
    f=$(readlink -f "$f")
    if [ $l = c ]; then
      # No linker script libc.so: ld 2.47 refuses the second -lc then ("appears multiple times"). The part of libc which is
      # linked into the program is added to libgcc.a, fbc always gives it
      stub "$O/libc.so" "$f" $CC
      compat > "$W/compat-$A.c"; $CC -O2 -fPIC -fno-builtin -fno-stack-protector -c "$W/compat-$A.c" -o "$W/compat-$A.o"; join "$O/libgcc.a" "$($CC -print-file-name=libc_nonshared.a)" $AR "$W/compat-$A.o"
    else
      stub "$O/lib$l.so" "$f" $CC
    fi
  done
  notes "$W/out/lib-$ID" "crti.o, crtn.o and the nonshared-* objects in libgcc.a are of glibc (GNU LGPL 2.1, with an exception for the link), crtbegin*.o, crtend*.o and libgcc*.a of GCC (GNU GPL 3 with the GCC Runtime Library Exception)."
}

freebsd() {
  local F=$1 FBC=$2 W BASE ID=freebsd-x86_64 O S CC R l f d
  BASE=$(readlink -f "$4"); mkdir -p "$3"; W=$(cd "$3" && pwd); O=$W/out/lib-$ID/lib/$ID; S=$W/fbc-$ID; R=$W/base
  mkdir -p "$O"
  [ -d "$R/usr/include" ] || { mkdir -p "$R"; tar -C "$R" -xf "$BASE" ./usr/include ./usr/lib ./lib ./COPYRIGHT; }
  # X11, OpenGL and ffi are not in the base system: the headers are the same ones
  mkdir -p "$W/inc"; for d in X11 GL KHR; do ln -sfn /usr/include/$d "$W/inc/$d"; done
  for f in ffi.h ffitarget.h; do cp "$(ls /usr/include/$f /usr/include/x86_64-linux-gnu/$f 2>/dev/null | head -1)" "$W/inc/$f"; done
  CC="clang --target=x86_64-unknown-freebsd14 --sysroot=$R"
  if [ ! -f "$S/lib/freebasic/$ID/libfb.a" ]; then
    rm -rf "$S"; cp -r "$F" "$S"; mkdir -p "$S/include"; ln -sfn ../inc "$S/include/freebasic"
    make -C "$S" -j$JOBS rtlib gfxlib2 TARGET_OS=freebsd TARGET_ARCH=x86_64 FBC="env AS=as $FBC -i $S/inc" FBRTCFLAGS="-target freebsd-x86_64 -gen gas64" \
      CC="$CC" AR=ar AS="$CC -c" CFLAGS="-O2 -isystem $W/inc" > "$W/fbc-$ID.log" 2>&1
  fi
  cp "$S/lib/freebasic/$ID"/* "$O/"
  for f in crt1.o crti.o crtn.o crtbegin.o crtbeginS.o crtend.o crtendS.o libgcc.a libgcc_eh.a; do cp -L "$R/usr/lib/$f" "$O/"; done
  chmod u+w "$O/libgcc.a"; stub "$O/libc.so" "$R/lib/libc.so.7" gcc; join "$O/libgcc.a" "$R/usr/lib/libc_nonshared.a" ar
  stub "$O/libm.so" "$R/lib/libm.so.5" gcc; stub "$O/libpthread.so" "$R/lib/libthr.so.3" gcc; cp "$O/libpthread.so" "$O/libthr.so"
  # libncursesw.so.9 loads libtinfow.so.9 itself (FreeBSD 14), before it had these functions in itself
  stub "$O/libncurses.so" "$R/lib/libncursesw.so.9,$R/lib/libtinfow.so.9" gcc; cp "$O/libncurses.so" "$O/libncursesw.so"
  stub "$O/libdl.so" "$R/usr/lib/libdl.so.1" gcc
  # These libraries of the ports are the same as on Linux for the linker: their names and versions (.so.N)
  for l in X11 Xext Xpm Xrandr Xrender Xcursor Xi GL gtk-x11-2.0 gdk-x11-2.0 gtk-3 gdk-3 gtk-4 gdk_pixbuf-2.0 pango-1.0 pangocairo-1.0 pangoft2-1.0 \
      atk-1.0 cairo cairo-gobject gio-2.0 gobject-2.0 glib-2.0 gmodule-2.0 gthread-2.0 graphene-1.0 harfbuzz fontconfig freetype ffi; do
    f=/usr/lib/x86_64-linux-gnu/lib$l.so; [ -e "$f" ] && stub "$O/lib$l.so" "$(readlink -f "$f")" gcc
  done
  notes "$W/out/lib-$ID" "crt*.o, libgcc*.a are of FreeBSD (base.txz, 2-clause BSD licence and Apache 2.0 with the LLVM exceptions): COPYRIGHT."
  cp "$R/COPYRIGHT" "$W/out/lib-$ID/share/licenses/target-pack/"
}

notes() { # the licences
  mkdir -p "$1/share/licenses/target-pack"
  { echo "The libraries of FreeBASIC (libfb*.a, fbrt*.o) are built from https://github.com/XusinboyBekchanov/fbc:"
    echo "GNU LGPL 2 or newer with an exception for the link."
    echo "The other lib*.so have only the names of the functions, there is no code of the libraries in them."
    echo "$2"; } > "$1/share/licenses/target-pack/README.txt"
}

"$@"

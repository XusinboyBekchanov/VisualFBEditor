#!/bin/bash
# Builds the standalone FreeBASIC compiler of the packages from the sources of
# https://github.com/XusinboyBekchanov/fbc with the gcc of MSYS2 (MINGW64 for win64, MINGW32 for win32).
#
#   build-fbc-windows.sh <win32|win64> <sources of fbc> <FreeBASIC-1.10.1-winlibs-gcc-9.3.0> <destination>
#
# FreeBASIC 1.10.1 compiles the first fbc and gives GoRC.exe (the compiler of the .rc files).
# The destination can be the same for both targets: fbc32.exe and fbc64.exe share the folder inc.
set -e
FBTARGET=$1
SRC=$(cd "$2" && pwd)
BOOT=$(cd "$3" && pwd)
mkdir -p "$4"
DEST=$(cd "$4" && pwd)
case $FBTARGET in
	win32) BITS=32; ARCH=x86 ;;
	win64) BITS=64; ARCH=x86_64 ;;
	*) echo "win32 or win64"; exit 1 ;;
esac
cd "$SRC"

GCC_TARGET=$(gcc -dumpmachine)
GCC_VERSION=$(gcc -dumpversion)
MINGW_BIN=$(dirname "$(command -v gcc)")
MINGW_PREFIX=$(dirname "$MINGW_BIN")

# bin/<target>: the assembler, the linker, gcc and their dlls
mkdir -p "bin/$FBTARGET" "lib/$FBTARGET"
for tool in ar as dlltool gprof ld gcc; do cp "$MINGW_BIN/$tool.exe" "bin/$FBTARGET/"; done
cp "$BOOT/bin/$FBTARGET/GoRC.exe" "bin/$FBTARGET/"

# gcc looks for cc1.exe in ../lib/gcc/<target>/<version>
CC1_DIR="bin/lib/gcc/$GCC_TARGET/$GCC_VERSION"
mkdir -p "$CC1_DIR"
CC1="$MINGW_PREFIX/lib/gcc/$GCC_TARGET/$GCC_VERSION/cc1.exe"
[ -f "$CC1" ] || CC1="$MINGW_PREFIX/libexec/gcc/$GCC_TARGET/$GCC_VERSION/cc1.exe"
cp "$CC1" "$CC1_DIR/"

# The dlls of MinGW that the programs need (objdump: ldd does not show the dlls of 32-bit programs)
copy_dlls() {
	local folder=$1 file dll
	shift
	for file in "$@"; do
		objdump -p "$file" | sed -n 's/^[[:space:]]*DLL Name: //p' | tr -d '\r' | while read -r dll; do
			if [ -f "$MINGW_BIN/$dll" ] && [ ! -f "$folder/$dll" ]; then
				cp "$MINGW_BIN/$dll" "$folder/"
				copy_dlls "$folder" "$MINGW_BIN/$dll"
			fi
		done
	done
}
copy_dlls "bin/$FBTARGET" "bin/$FBTARGET"/{ar,as,dlltool,gprof,ld,gcc}.exe
copy_dlls "$CC1_DIR" "$CC1"
# They must start without MSYS2 in PATH
for f in "bin/$FBTARGET"/{ar,as,dlltool,gprof,ld,gcc}.exe "$CC1_DIR/cc1.exe"; do
	if ! (PATH="$(cygpath -S)"; "$f" --version < /dev/null > /dev/null); then echo "$f does not start"; exit 1; fi
done

printf 'ENABLE_STANDALONE := 1\nTARGET_ARCH := %s\n' "$ARCH" > config.mk
JOBS=$(nproc)
make mingw-libs < /dev/null > /dev/null
cp "$(gcc -print-file-name=libffi.a)" "lib/$FBTARGET/"
# Pass 1 by FreeBASIC 1.10.1, pass 2 by itself
make -j"$JOBS" FBC="$BOOT/fbc$BITS.exe -i $BOOT/inc" < /dev/null
mv fbc.exe fbc_pass1.exe
make -j"$JOBS" clean-compiler
make -j"$JOBS" compiler FBC='./fbc_pass1.exe -i inc' < /dev/null
rm fbc_pass1.exe

mkdir -p "$DEST/bin" "$DEST/lib"
cp fbc.exe "$DEST/fbc$BITS.exe"
cp -r "bin/$FBTARGET" bin/lib "$DEST/bin/"
cp -r "lib/$FBTARGET" "$DEST/lib/"
cp -r inc "$DEST/"
cp readme.txt changelog.txt "$DEST/"
"$DEST/fbc$BITS.exe" -version

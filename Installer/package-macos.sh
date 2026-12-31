#!/bin/bash
# On a Mac: the runtime of FreeBASIC, fbc and the IDE of the C code of "package.sh macos", all in VisualFBEditor.app.
#
#   package-macos.sh <folder of the package> <sources of fbc> [<arm64|x86_64>]
#
# The result is <folder of the package>/VisualFBEditor.app for that processor, by default the one of this Mac. It needs the Command Line Tools
# (clang), also to compile programs with the IDE.
set -e
PACKAGE=$(cd "$1" && pwd)
FBCSRC=$(cd "$2" && pwd)
ROOT=$(cd "$(dirname "$0")/.." && pwd)
ARCH=${3:-$(uname -m)}
CPU=$ARCH
if [ "$CPU" = arm64 ]; then CPU=aarch64; fi
export MACOSX_DEPLOYMENT_TARGET=12.0
APP="$PACKAGE/VisualFBEditor.app"
C="$PACKAGE/c-code/$CPU"
F="$PACKAGE/Compilers/fbc"
MFF="$PACKAGE/Controls/MyFbFramework/mff"
LIB="$F/lib/freebasic/darwin-$CPU"

# clang for the processor of the package, also for mff/Cocoa/build.sh
mkdir -p "$PACKAGE/c-code/bin"
printf '#!/bin/sh\nexec /usr/bin/clang -arch %s "$@"\n' "$ARCH" > "$PACKAGE/c-code/bin/clang"
chmod +x "$PACKAGE/c-code/bin/clang"
export PATH="$PACKAGE/c-code/bin:$PATH"

# The runtime (no libffi: Homebrew is not needed)
make -C "$FBCSRC" rtlib -j4 TARGET_OS=darwin TARGET_ARCH=$CPU CC=clang CFLAGS="-O2 -DDISABLE_FFI" > "$PACKAGE/make.log" 2>&1 || { tail -n 40 "$PACKAGE/make.log"; exit 1; }
rm -f "$PACKAGE/make.log"
mkdir -p "$F/bin" "$F/lib/freebasic"
cp -R "$FBCSRC/lib/freebasic/darwin-$CPU" "$F/lib/freebasic/"

# fbc
sh "$MFF/Apple/fix-c-code.sh" "$C"/fbc/*.c
(cd "$C/fbc" && ls *.c | xargs -P 4 -n 4 clang -c -O1 -w -fno-strict-aliasing -fwrapv -fno-math-errno)
clang -o "$F/bin/fbc" "$LIB/fbrt0.o" "$C"/fbc/*.o -L"$LIB" -lfbmt -lpthread -lm -lncurses
codesign -s - -f "$F/bin/fbc"
if [ "$ARCH" = "$(uname -m)" ]; then "$F/bin/fbc" -version; fi
# The host of AppKit for the programs of -gen gas64 (Intel)
if [ $CPU = x86_64 ]; then sh "$MFF/Cocoa/build-lib.sh" "$F"; fi

# The IDE and its bundle
# (codesign does not read entitlements with \r)
tr -d '\r' < "$ROOT/src/VisualFBEditor.entitlements" > "$C/VisualFBEditor.entitlements"
sh "$MFF/Cocoa/build.sh" "$C/VisualFBEditor.c" "$C/VisualFBEditor" "$F"
rm -rf "${APP:?}"
mv "$C/VisualFBEditor.app" "$APP"
mkdir -p "$APP/Contents/Resources"
# The files are in Contents/Resources, the IDE finds them next to its program with links
for f in "$PACKAGE"/*; do
	n=$(basename "$f")
	if [ "$n" = VisualFBEditor.app ] || [ "$n" = c-code ]; then continue; fi
	mv "$f" "$APP/Contents/Resources/"
	ln -s "../Resources/$n" "$APP/Contents/MacOS/$n"
done
sips -s format icns -z 128 128 "$ROOT/Installer/VisualFBEditor.png" --out "$APP/Contents/Resources/VisualFBEditor.icns" > /dev/null
PLIST="$APP/Contents/Info.plist"
VERSION=$(sed -nE 's/^#define VER_FILEVERSION +([0-9,]+).*/\1/p' "$ROOT/src/VisualFBEditor.rc" | tr , .)
/usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string VisualFBEditor" -c "Set :CFBundleShortVersionString $VERSION" \
	-c "Add :LSMinimumSystemVersion string $MACOSX_DEPLOYMENT_TARGET" -c "Add :SecTaskAccess array" \
	-c "Add :SecTaskAccess:0 string allowed" -c "Add :SecTaskAccess:1 string debug" "$PLIST"
codesign -s - -f --entitlements "$C/VisualFBEditor.entitlements" "$APP"
codesign --verify --verbose "$APP"
F="$APP/Contents/Resources/Compilers/fbc"
for f in "$F/bin/fbc" "$F/lib/freebasic/darwin-$CPU/libfbmt.a" "$APP/Contents/MacOS/VisualFBEditor"; do
	if [ "$(lipo -archs "$f")" != "$ARCH" ]; then echo "$f is not for $ARCH"; exit 1; fi
done
rm -rf "${PACKAGE:?}/c-code"
echo "Ready: $APP"

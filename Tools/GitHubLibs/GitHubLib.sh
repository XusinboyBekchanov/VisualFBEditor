#!/bin/sh
set -eu

MODE=${1:-}
[ -n "$MODE" ] || { echo "Usage: GitHubLib.sh thorvg|md4c|nanosvg [options]" >&2; exit 1; }
shift

COMMON_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
IDE_DIR=$(CDPATH= cd -- "$COMMON_DIR/../.." && pwd)
TOOL_DIR=$(CDPATH= cd -- "$COMMON_DIR/../$MODE-main" && pwd)

BITS=auto
KEEP=0
NOCOPY=0
INSTALL=0
FBC=${FBC:-}
CC=${CC:-}
CXX=${CXX:-}
AR=${AR:-}
REPO_URL=
BRANCH=

case "$MODE" in
	thorvg)
		REPO_URL=https://github.com/thorvg/thorvg
		BRANCH=v1.1.4
		MARKER=meson.build
		;;
	md4c)
		REPO_URL=https://github.com/mity/md4c
		BRANCH=v0.6.0
		MARKER=src/md4c.c
		;;
	nanosvg)
		REPO_URL=https://github.com/memononen/nanosvg
		BRANCH=239e102ec2c691f2902e20ace2ed36ee4a35cfe6
		MARKER=src/nanosvg.h
		;;
	*)
		echo "Unknown library: $MODE" >&2
		exit 1
		;;
esac

usage() {
	cat <<'EOF'
Usage: GitHubLib.sh thorvg|md4c|nanosvg [-compiler path] [-cc path] [-cxx path] [-url url] [-ref tag|commit|branch] [-32|-64] [-keep] [-no-copy] [-install]

Builds a pinned version of the library into the lib/<target> and include folders of the tool.
-install puts the outputs into the library/include folders of the FreeBASIC compiler instead.
EOF
}

die() {
	echo "Error: $*" >&2
	exit 1
}

while [ $# -gt 0 ]; do
	case "$1" in
		-compiler) [ $# -ge 2 ] || die "-compiler requires a path"; FBC=$2; shift 2 ;;
		-cc) [ $# -ge 2 ] || die "-cc requires a path"; CC=$2; shift 2 ;;
		-cxx) [ $# -ge 2 ] || die "-cxx requires a path"; CXX=$2; shift 2 ;;
		-url) [ $# -ge 2 ] || die "-url requires a URL"; REPO_URL=$2; shift 2 ;;
		-branch|-ref) [ $# -ge 2 ] || die "$1 requires a name"; BRANCH=$2; shift 2 ;;
		-64) BITS=64; shift ;;
		-32) BITS=32; shift ;;
		-keep) KEEP=1; shift ;;
		-no-copy) NOCOPY=1; shift ;;
		-install) INSTALL=1; shift ;;
		-h|-help|--help) usage; exit 0 ;;
		*) die "unknown option: $1" ;;
	esac
done

try_fbc() {
	[ -n "$FBC" ] && return 0
	if command -v "$1" >/dev/null 2>&1; then
		FBC=$(command -v "$1")
	elif [ -x "$IDE_DIR/compiler/$1" ]; then
		FBC="$IDE_DIR/compiler/$1"
	fi
}

if [ "$BITS" = "32" ]; then
	try_fbc fbc32
	try_fbc fbc
	try_fbc fbc64
else
	try_fbc fbc64
	try_fbc fbc
	try_fbc fbc32
fi
[ -n "$FBC" ] || die "FreeBASIC compiler not found. Pass -compiler or set FBC."

LIB_DIR=$("$FBC" -print fblibdir 2>/dev/null | tail -n 1)
[ -n "$LIB_DIR" ] || die "failed to query FreeBASIC library directory"

case "$(uname -s)" in
	MINGW*|MSYS*|CYGWIN*) INC_DIR=$(cd "$LIB_DIR/../../inc" 2>/dev/null && pwd) || INC_DIR= ;;
	*) INC_DIR=$(cd "$LIB_DIR/../../../include/freebasic" 2>/dev/null && pwd) || INC_DIR=$(cd "$LIB_DIR/../../include/freebasic" 2>/dev/null && pwd) || INC_DIR= ;;
esac
if [ -z "$INC_DIR" ]; then
	INC_DIR="$TOOL_DIR/include"
	echo "Warning: compiler include directory not found; using $INC_DIR" >&2
fi

# The outputs go to the folder of the tool (lib/<target> and include); -install puts them into the compiler folders
if [ "$INSTALL" -eq 0 ]; then
	LIB_DIR="$TOOL_DIR/lib/$(basename "$LIB_DIR")"
	INC_DIR="$TOOL_DIR/include"
fi

echo "Library:   $MODE ($BITS)"
echo "Compiler:  $FBC"
echo "Lib dir:   $LIB_DIR"
echo "Inc dir:   $INC_DIR"

if [ "$MODE" != "nanosvg" ]; then
	if [ -z "$CC" ]; then
		CC=$(command -v cc 2>/dev/null || command -v gcc 2>/dev/null || true)
	fi
	[ -n "$CC" ] || die "C compiler not found. Pass -cc or set CC."

	if [ -z "$AR" ]; then
		CAND=$(dirname "$CC")/ar
		if [ -x "$CAND" ]; then AR=$CAND; else AR=$(command -v ar 2>/dev/null || true); fi
	fi
	[ -n "$AR" ] || die "ar not found. Pass AR in environment."

	echo "C compiler: $CC"
fi

if [ "$MODE" = "thorvg" ]; then
	if [ -z "$CXX" ]; then
		CXX=$(command -v c++ 2>/dev/null || command -v g++ 2>/dev/null || true)
	fi
	[ -n "$CXX" ] || die "C++ compiler not found. Pass -cxx or set CXX."
	echo "C++ compiler: $CXX"
fi

REPO_BASE=${REPO_URL%.git}
# The version is pinned (a tag or a commit); -ref takes another tag, commit or branch
ARCHIVE_URL="$REPO_BASE/archive/$BRANCH.zip"
REPO_NAME=$(printf '%s' "$REPO_BASE" | sed 's#.*/##')
BRANCH_DIR=$(printf '%s' "$BRANCH" | tr '/' '-')
WORK_DIR="$TOOL_DIR/workspace"
SOURCE_DIR="$WORK_DIR/$MODE"
EXTRACTED_DIR="$WORK_DIR/$REPO_NAME-$BRANCH_DIR"
ARCHIVE_FILE="$WORK_DIR/$MODE-source.zip"
BUILD_DIR="$SOURCE_DIR/build"
LOG_FILE="$BUILD_DIR/build.log"

echo "Repository: $ARCHIVE_URL"

if [ "$KEEP" -eq 1 ] && [ -f "$SOURCE_DIR/$MARKER" ]; then
	echo "Reusing source: $SOURCE_DIR"
else
	mkdir -p "$WORK_DIR"
	rm -rf "$SOURCE_DIR" "$EXTRACTED_DIR"

	echo "Downloading $ARCHIVE_URL"
	if command -v curl >/dev/null 2>&1; then
		curl -fL --retry 3 -o "$ARCHIVE_FILE" "$ARCHIVE_URL"
	elif command -v wget >/dev/null 2>&1; then
		wget -O "$ARCHIVE_FILE" "$ARCHIVE_URL"
	else
		die "curl or wget is required"
	fi

	echo "Extracting $ARCHIVE_FILE"
	rm -rf "$EXTRACTED_DIR"
	if command -v unzip >/dev/null 2>&1; then
		unzip -oq "$ARCHIVE_FILE" -d "$WORK_DIR"
	elif command -v python3 >/dev/null 2>&1; then
		python3 -m zipfile -e "$ARCHIVE_FILE" "$WORK_DIR"
	else
		die "unzip or python3 is required"
	fi

	if [ ! -f "$EXTRACTED_DIR/$MARKER" ]; then
		for candidate in "$WORK_DIR"/*; do
			[ -f "$candidate/$MARKER" ] && EXTRACTED_DIR=$candidate && break
		done
	fi
	[ -f "$EXTRACTED_DIR/$MARKER" ] || die "$MODE sources not found after extraction"
	rm -rf "$SOURCE_DIR"
	mv "$EXTRACTED_DIR" "$SOURCE_DIR"
fi

mkdir -p "$BUILD_DIR"
: >"$LOG_FILE"

case "$MODE" in
	md4c)
		echo "Building md4c..."
		"$CC" -O2 -I"$SOURCE_DIR/src" -c "$SOURCE_DIR/src/md4c.c" -o "$BUILD_DIR/md4c.o" >>"$LOG_FILE" 2>&1
		"$AR" rcs "$BUILD_DIR/libmd4c.a" "$BUILD_DIR/md4c.o" >>"$LOG_FILE" 2>&1
		"$CC" -O2 -I"$SOURCE_DIR/src" -c "$SOURCE_DIR/src/md4c-html.c" -o "$BUILD_DIR/md4c-html.o" >>"$LOG_FILE" 2>&1
		"$CC" -O2 -I"$SOURCE_DIR/src" -c "$SOURCE_DIR/src/entity.c" -o "$BUILD_DIR/entity.o" >>"$LOG_FILE" 2>&1
		"$AR" rcs "$BUILD_DIR/libmd4c-html.a" "$BUILD_DIR/md4c-html.o" "$BUILD_DIR/entity.o" >>"$LOG_FILE" 2>&1
		;;
	thorvg)
		TVG_VERSION=$(sed -n "s/^ *version : '\([^']*\)'.*/\1/p" "$SOURCE_DIR/meson.build" | head -n 1)
		[ -n "$TVG_VERSION" ] || TVG_VERSION=1.2.0
		cat >"$BUILD_DIR/config.h" <<EOF
#define THORVG_VERSION_STRING "$TVG_VERSION"
#define THORVG_THREAD_SUPPORT 1
#define THORVG_CPU_ENGINE_SUPPORT 1
#define THORVG_PARTIAL_RENDER_SUPPORT 1
#define THORVG_SVG_LOADER_SUPPORT 1
#define THORVG_LOTTIE_LOADER_SUPPORT 1
#define THORVG_SFNT_LOADER_SUPPORT 1
#define THORVG_TTF_LOADER_SUPPORT 1
#define THORVG_CAPI_BINDING_SUPPORT 1
#define THORVG_FILE_IO_SUPPORT 1
#define WIN32_LEAN_AND_MEAN 1
EOF
		INCFLAGS="-I$BUILD_DIR -I$SOURCE_DIR/inc -I$SOURCE_DIR/src/common -I$SOURCE_DIR/src/renderer -I$SOURCE_DIR/src/renderer/cpu_engine -I$SOURCE_DIR/src/modules -I$SOURCE_DIR/src/modules/raw -I$SOURCE_DIR/src/modules/svg -I$SOURCE_DIR/src/modules/sfnt -I$SOURCE_DIR/src/modules/lottie -I$SOURCE_DIR/src/bindings/capi"
		PTHREAD_FLAGS=
		case "$(uname -s)" in
			MINGW*|MSYS*|CYGWIN*) ;;
			*) PTHREAD_FLAGS=-pthread ;;
		esac
		OBJS=
		INDEX=0
		echo "Building thorvg..."
		for d in src/common src/renderer src/renderer/cpu_engine src/modules/raw src/modules/svg src/modules/sfnt src/modules/lottie src/bindings/capi; do
			for f in "$SOURCE_DIR/$d"/*.cpp; do
				[ -f "$f" ] || continue
				[ "$(basename "$f")" = "tvgSwRasterSimd.cpp" ] && continue
				INDEX=$((INDEX + 1))
				obj="$BUILD_DIR/obj_$INDEX.o"
				# shellcheck disable=SC2086
				"$CXX" -std=c++14 -O2 -DTVG_STATIC -DNOMINMAX $PTHREAD_FLAGS $INCFLAGS -c "$f" -o "$obj" >>"$LOG_FILE" 2>&1
				OBJS="$OBJS $obj"
			done
		done
		# shellcheck disable=SC2086
		"$AR" rcs "$BUILD_DIR/libthorvg.a" $OBJS >>"$LOG_FILE" 2>&1
		;;
	nanosvg)
		echo "nanosvg is header-only; no static library is needed."
		;;
esac

if [ -s "$LOG_FILE" ]; then cat "$LOG_FILE"; fi

if [ "$NOCOPY" -eq 0 ]; then
	mkdir -p "$INC_DIR"
	case "$MODE" in
		md4c)
			echo "Copying md4c outputs to $LIB_DIR and $INC_DIR..."
			mkdir -p "$LIB_DIR"
			cp -f "$BUILD_DIR/libmd4c.a" "$BUILD_DIR/libmd4c-html.a" "$LIB_DIR/"
			cp -f "$SOURCE_DIR/src/md4c.h" "$SOURCE_DIR/src/md4c-html.h" "$SOURCE_DIR/src/entity.h" "$INC_DIR/"
			;;
		thorvg)
			echo "Copying thorvg outputs to $LIB_DIR and $INC_DIR..."
			mkdir -p "$LIB_DIR"
			MAJOR=$(printf '%s' "$TVG_VERSION" | cut -d. -f1)
			mkdir -p "$INC_DIR/thorvg-$MAJOR"
			cp -f "$BUILD_DIR/libthorvg.a" "$LIB_DIR/"
			cp -f "$SOURCE_DIR/inc/thorvg.h" "$INC_DIR/"
			cp -f "$SOURCE_DIR/inc/thorvg.h" "$INC_DIR/thorvg-$MAJOR/"
			if [ -f "$SOURCE_DIR/src/bindings/capi/thorvg_capi.h" ]; then
				cp -f "$SOURCE_DIR/src/bindings/capi/thorvg_capi.h" "$INC_DIR/"
			fi
			if [ -f "$SOURCE_DIR/src/modules/lottie/thorvg_lottie.h" ]; then
				cp -f "$SOURCE_DIR/src/modules/lottie/thorvg_lottie.h" "$INC_DIR/"
				cp -f "$SOURCE_DIR/src/modules/lottie/thorvg_lottie.h" "$INC_DIR/thorvg-$MAJOR/"
			fi
			;;
		nanosvg)
			echo "Copying nanosvg headers to $INC_DIR..."
			cp -f "$SOURCE_DIR/src/nanosvg.h" "$SOURCE_DIR/src/nanosvgrast.h" "$INC_DIR/"
			[ -f "$SOURCE_DIR/LICENSE.txt" ] && cp -f "$SOURCE_DIR/LICENSE.txt" "$INC_DIR/nanosvg-LICENSE.txt"
			;;
	esac
fi

echo
echo "Finished $MODE: $SOURCE_DIR"
if [ "$NOCOPY" -eq 0 ] && [ "$INSTALL" -eq 0 ]; then
	echo "Library folder: $LIB_DIR"
	echo "Include folder: $INC_DIR"
	echo "Use them with fbc -p \"$LIB_DIR\" -i \"$INC_DIR\", or run again with -install to put them into the compiler folders."
fi

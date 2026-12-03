#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
IDE_DIR=$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)

REPO_URL=${C2FB_REPO_URL:-https://github.com/fbxl-sj0/c2fb}
# The version of c2fb is pinned (a commit); -ref takes another tag, commit or branch
BRANCH=${C2FB_BRANCH:-aa3274ecd3c2019f414527df18deac230895a9e3}
FBC=${FBC:-}
BITS=auto
BUILD_ALL=0
KEEP_SOURCE=0
COMPAT=1

usage() {
	cat <<'EOF'
Usage: DownloadAndBuild.sh [-compiler path] [-url repo_url] [-ref tag|commit|branch] [-32|-64] [-all] [-keep] [-no-compat]

Environment variables: FBC, C2FB_REPO_URL, C2FB_BRANCH
EOF
}

die() {
	echo "Error: $*" >&2
	exit 1
}

while [ $# -gt 0 ]; do
	case "$1" in
		-compiler)
			[ $# -ge 2 ] || die "-compiler requires a path"
			FBC=$2
			shift 2
			;;
		-url)
			[ $# -ge 2 ] || die "-url requires a URL"
			REPO_URL=$2
			shift 2
			;;
		-branch|-ref)
			[ $# -ge 2 ] || die "$1 requires a name"
			BRANCH=$2
			shift 2
			;;
		-64) BITS=64; shift ;;
		-32) BITS=32; shift ;;
		-all) BUILD_ALL=1; shift ;;
		-keep) KEEP_SOURCE=1; shift ;;
		-no-compat) COMPAT=0; shift ;;
		-h|-help|--help)
			usage
			exit 0
			;;
		*)
			die "unknown option: $1"
			;;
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

REPO_BASE=${REPO_URL%.git}
REPO_NAME=${REPO_BASE##*/}
BRANCH_DIR=$(printf '%s' "$BRANCH" | tr '/' '-')
ARCHIVE_URL="$REPO_BASE/archive/$BRANCH.zip"
WORK_DIR="$SCRIPT_DIR/workspace"
SOURCE_DIR="$WORK_DIR/c2fb"
EXTRACTED_DIR="$WORK_DIR/$REPO_NAME-$BRANCH_DIR"
ARCHIVE_FILE="$WORK_DIR/c2fb-source.zip"

echo "Repository: $ARCHIVE_URL"
echo "Compiler:   $FBC"

if [ "$KEEP_SOURCE" -eq 1 ] && [ -f "$SOURCE_DIR/c2fb.bas" ]; then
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
		die "curl or wget is required to download sources"
	fi

	echo "Extracting $ARCHIVE_FILE"
	rm -rf "$EXTRACTED_DIR"
	if command -v unzip >/dev/null 2>&1; then
		unzip -oq "$ARCHIVE_FILE" -d "$WORK_DIR"
	elif command -v python3 >/dev/null 2>&1; then
		python3 -m zipfile -e "$ARCHIVE_FILE" "$WORK_DIR"
	else
		die "unzip or python3 is required to extract sources"
	fi

	if [ ! -f "$EXTRACTED_DIR/c2fb.bas" ]; then
		for candidate in "$WORK_DIR"/*; do
			if [ -f "$candidate/c2fb.bas" ]; then
				EXTRACTED_DIR=$candidate
				break
			fi
		done
	fi
	[ -f "$EXTRACTED_DIR/c2fb.bas" ] || die "c2fb.bas not found after extraction"

	rm -rf "$SOURCE_DIR"
	mv "$EXTRACTED_DIR" "$SOURCE_DIR"
fi

if [ "$COMPAT" -eq 1 ]; then
	echo "Applying FreeBASIC compatibility patch..."
	find "$SOURCE_DIR" -type f \( -name '*.bas' -o -name '*.bi' \) -exec sh -c '
		for f do
			sed "s/Private Declare/Declare/g" "$f" >"$f.tmp" && mv "$f.tmp" "$f"
		done
	' sh {} +
fi

BUILD_DIR="$SOURCE_DIR/build"
LOG_FILE="$BUILD_DIR/build.log"
mkdir -p "$BUILD_DIR"

echo "Building c2fb..."
cd "$SOURCE_DIR"
{
	echo "$FBC -w all -x build/c2fb c2fb.bas"
	"$FBC" -w all -x build/c2fb c2fb.bas
} >"$LOG_FILE" 2>&1 || {
	cat "$LOG_FILE"
	die "build failed"
}

if [ "$BUILD_ALL" -eq 1 ] && [ -f api_routes.bas ]; then
	{
		echo "$FBC -w all -x build/api_routes api_routes.bas"
		"$FBC" -w all -x build/api_routes api_routes.bas
	} >>"$LOG_FILE" 2>&1 || {
		cat "$LOG_FILE"
		die "build failed"
	}
fi

cat "$LOG_FILE"
echo
echo "Build finished: $BUILD_DIR/c2fb"
echo "Log: $LOG_FILE"

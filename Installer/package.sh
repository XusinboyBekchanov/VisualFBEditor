#!/bin/bash
# Makes the folder of a ready package: the files of git of VisualFBEditor and MyFbFramework, the compiler and
# the debuggers, and compiles the IDE and the library of the controls there with that compiler.
#
#   package.sh <windows|linux> <folder of the package> <fbc> [<folder with the folders of gdb>]
#   package.sh macos <folder of the package> <fbc of linux> <sources of fbc>
#     (the C code of the IDE and of fbc for macOS is in c-code, package-macos.sh makes the program of it on a Mac)
#
# <fbc>: windows - fbc32.exe, fbc64.exe, bin, inc, lib (build-fbc-windows.sh);
#        linux   - bin/fbc, include/freebasic, lib/freebasic/linux-x86_64
# The variable GTK (Linux): 2, 3 (default) or 4
set -e
export LC_ALL=C.UTF-8
SYSTEM=$1
FBC=$(cd "$3" && pwd)
if [ "$SYSTEM" = macos ]; then FBCSRC=$(cd "$4" && pwd); elif [ -n "$4" ]; then GDB=$(cd "$4" && pwd); fi
ROOT=$(cd "$(dirname "$0")/.." && pwd)
if [ -e "$2" ]; then echo "$2 exists already"; exit 1; fi
mkdir -p "$2"
DEST=$(cd "$2" && pwd)

# The files of git (without the files that are only for the repository)
copy_git() {
	mkdir -p "$2"
	(cd "$1" && git ls-files -z --cached | grep -zvE "$3" | tar --null -T - -cf -) | tar -xf - -C "$2"
}
NOT_IDE='^(\.github|\.vscode|Installer|Temp)/|^\.git|^DownloadAndCompile|^VFBE-Download|^Compile\.|^Trace_tmp|^VisualFBEditor(32|64)|\.chw$|^Examples/FreeBASIC Examples$'
# The link to the examples of MyFbFramework: git for Windows makes a text file of it
if [ "$SYSTEM" = windows ]; then NOT_IDE="$NOT_IDE|^Examples/MyFbFramework Examples\$"; fi
NOT_MFF='^(\.github|\.vscode|Tests)/|^\.git|^mff[36]|^libmff'
copy_git "$ROOT" "$DEST" "$NOT_IDE"
copy_git "$ROOT/Controls/MyFbFramework" "$DEST/Controls/MyFbFramework" "$NOT_MFF"
mkdir -p "$DEST/Compilers/fbc" "$DEST/Projects"
if [ "$SYSTEM" = macos ]; then
	# The scripts of mff/Cocoa build the programs of the user too: no \r of a working copy of Windows
	find "$DEST/Controls/MyFbFramework/mff" -name '*.sh' -exec sed -i 's/\r$//' {} +
	mkdir -p "$DEST/Compilers/fbc/include"
	cp -a "$FBC/include/freebasic" "$DEST/Compilers/fbc/include/"
else
	cp -a "$FBC/." "$DEST/Compilers/fbc/"
fi

compile() {
	echo "$@"
	"$@"
}
ide() { (cd "$DEST/src" && compile "$@" -i ../Controls/MyFbFramework -i ../Controls/MariaDBBox -i ../Controls/SQLite3); }
control() { (cd "$DEST/Controls/$1" && compile "$F" -gen gas64 -b Main.bas -i ../MyFbFramework $DEFINES); }
mff() { (cd "$DEST/Controls/MyFbFramework/mff" && compile "$@"); }

# The IDE and the library at the same time (32-bit and 64-bit of one source share the names of the temporary files)
if [ "$SYSTEM" = windows ]; then
	F32="$DEST/Compilers/fbc/fbc32.exe"
	F64="$DEST/Compilers/fbc/fbc64.exe"
	{ ide "$F64" -gen gas64 -b VisualFBEditor.bas VisualFBEditor.rc -s gui && ide "$F32" -target win32 -b VisualFBEditor.bas VisualFBEditor.rc -s gui; } &
	P1=$!
	{ mff "$F64" -gen gas64 -b mff.bi mff.rc -dll && mff "$F32" -target win32 -b mff.bi mff.rc -dll; } &
	P2=$!
	RESULTS="VisualFBEditor32.exe VisualFBEditor64.exe Controls/MyFbFramework/mff32.dll Controls/MyFbFramework/mff64.dll"
elif [ "$SYSTEM" = macos ]; then
	# The .c files are next to the sources: a copy of the sources for each processor
	c_code() {
		mkdir -p "$DEST/c-code/$1/fbc"
		(cd "$FBCSRC" && mkdir "$DEST/c-code/$1/src" && cp -r src/compiler inc "$DEST/c-code/$1/src/")
		(cd "$DEST/c-code/$1/src" && compile "$FBC/bin/fbc" compiler/*.bas -m fbc -i inc -r -target darwin-$1 && mv compiler/*.c ../fbc/)
		rm -rf "$DEST/c-code/${1:?}/src"
		cp -r "$DEST/src" "$DEST/src_$1"
		(cd "$DEST/src_$1" && compile "$FBC/bin/fbc" -b VisualFBEditor.bas -target darwin-$1 -gen gcc -r -d __USE_COCOA__ -m VisualFBEditor \
			-i ../Controls/MyFbFramework -i ../Controls/MariaDBBox -i ../Controls/SQLite3 && mv VisualFBEditor.c "$DEST/c-code/$1/")
		rm -rf "$DEST/src_${1:?}"
	}
	c_code aarch64 &
	P1=$!
	c_code x86_64 &
	P2=$!
	RESULTS="c-code/aarch64/VisualFBEditor.c c-code/aarch64/fbc/fbc.c c-code/x86_64/VisualFBEditor.c c-code/x86_64/fbc/fbc.c"
else
	F="$DEST/Compilers/fbc/bin/fbc"
	GTK=${GTK:-3}
	DEFINES="-d __USE_GTK${GTK}__"
	if [ "$GTK" = 4 ]; then DEFINES="-d __USE_GTK__ $DEFINES"; fi
	ide "$F" -gen gas64 -b VisualFBEditor.bas $DEFINES &
	P1=$!
	# The library, then the libraries of the controls that are not in it
	{ mff "$F" -gen gas64 -b mff.bi -dll $DEFINES && control SQLite3 && control MariaDBBox; } &
	P2=$!
	RESULTS="VisualFBEditor64_gtk$GTK Controls/MyFbFramework/libmff64_gtk$GTK.so Controls/SQLite3/SQLite3Component_x64_gtk$GTK.so Controls/MariaDBBox/MariaDBBox_x64_gtk$GTK.so"
fi
wait $P1
wait $P2
for f in $RESULTS; do
	if [ ! -s "$DEST/$f" ]; then echo "$f was not made"; exit 1; fi
done

# The settings of the package: the compiler and the debuggers of its own folders.
# They are only the settings of the first start: the IDE keeps the settings of the user in the folder of the user.
set_compilers() {
	sed -b -i -E "/\[Compilers\]/,/\[MakeTools\]/{
		s/^DefaultCompiler32=[^\r]*/DefaultCompiler32=$2/
		s/^DefaultCompiler64=[^\r]*/DefaultCompiler64=$3/
		$4
	}" "$1"
	if ! grep -q "Compilers.fbc" "$1"; then echo "$1: the compiler is not set"; exit 1; fi
}
if [ "$SYSTEM" = windows ]; then
	for f in "$DEST"/Settings/VisualFBEditor{32,64}.ini; do
		set_compilers "$f" "FreeBASIC x32" "FreeBASIC x64" '
			s/^Version_2=[^\r]*/Version_2=FreeBASIC x32/
			s/^Path_2=[^\r]*/Path_2=.\\Compilers\\fbc\\fbc32.exe/
			s/^Version_3=[^\r]*/Version_3=FreeBASIC x64/
			s/^Path_3=[^\r]*/Path_3=.\\Compilers\\fbc\\fbc64.exe/'
		# The debuggers and the last files of the computer of the author
		sed -b -i -E -e '/\[Debuggers\]/,/\[Terminals\]/{/^(Version|Path|Command)_[456]=/d}' -e '/^Recent(Files|Session)=[A-Za-z]:/d' "$f"
		if sed '/\[Terminals\]/,$d' "$f" | grep -E '^Path_[0-9]+=[A-Za-z]:'; then echo "$f: a path of another computer"; exit 1; fi
	done
	if [ -n "$GDB" ]; then
		mkdir -p "$DEST/Debuggers"
		cp -a "$GDB/." "$DEST/Debuggers/"
	fi
elif [ "$SYSTEM" = macos ]; then
	# The IDE on macOS reads VisualFBEditor64.ini: the one of Linux (paths with /) without its fonts, terminals and debuggers.
	# No -gen gas64: a Mac with Apple silicon has only the C code
	INI="$DEST/Settings/VisualFBEditor64.ini"
	sed -b -E \
		-e '/\[Debuggers\]/,/\[Terminals\]/{/^(Version|Path|Command|DefaultDebugger|GDBDebugger)/d}' \
		-e '/\[Terminals\]/,/\[Helps\]/{/^(Version|Path|Command|DefaultTerminal)/d}' \
		-e 's/^(Compiler(32|64)Arguments)=[^\r]*/\1=-b {S}/' \
		-e 's/^EditorFontName=[^\r]*/EditorFontName=Menlo/' \
		-e 's/^InterfaceFontName=[^\r]*/InterfaceFontName=Helvetica Neue/' \
		"$DEST/Settings/VisualFBEditorX64_gtk3.ini" > "$INI"
	set_compilers "$INI" fbc fbc 's#^Path_0=[^\r]*#Path_0=./Compilers/fbc/bin/fbc#'
	rm -f "$DEST"/Settings/VisualFBEditor{32,X64_gtk2,X64_gtk3,X64_gtk4,Android,iOS}.ini
else
	set_compilers "$DEST/Settings/VisualFBEditorX64_gtk$GTK.ini" fbc fbc 's#^Path_0=[^\r]*#Path_0=./Compilers/fbc/bin/fbc#'
fi
echo "Ready: $DEST"

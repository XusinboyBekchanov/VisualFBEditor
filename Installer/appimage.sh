#!/bin/bash
# Makes the AppImage of a package of package.sh (Linux): the runtime of AppImage and a squashfs of the package after it.
#
#   appimage.sh <folder of the package> <gtk: 2, 3 or 4> <runtime-x86_64 of AppImage/type2-runtime> <file of the AppImage>
#
# The compiler of the package is in it too. An AppImage is read-only: the settings and the projects are in the folders of the user.
set -e
export LC_ALL=C.UTF-8
PACKAGE=$(cd "$1" && pwd)
GTK=$2
RUNTIME=$3
OUT=$4
IDE=VisualFBEditor64_gtk$GTK
if [ ! -x "$PACKAGE/$IDE" ]; then echo "$PACKAGE/$IDE is not there"; exit 1; fi
DIR=$(mktemp -d)
trap 'rm -rf "${DIR:?}"' EXIT

mkdir -p "$DIR/app/usr/share/visualfbeditor"
cp -a "$PACKAGE/." "$DIR/app/usr/share/visualfbeditor/"
cp "$(dirname "$0")/VisualFBEditor.png" "$DIR/app/VisualFBEditor.png"
ln -s VisualFBEditor.png "$DIR/app/.DirIcon"
cat > "$DIR/app/AppRun" <<EOF
#!/bin/bash
# no GTK_THEME: it would disable the dark mode of the IDE
APP="\$(dirname "\$(readlink -f "\$0")")/usr/share/visualfbeditor"
export LD_LIBRARY_PATH="\$APP/Controls/MyFbFramework\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
cd "\$APP"
exec ./$IDE "\$@"
EOF
chmod +x "$DIR/app/AppRun"
cat > "$DIR/app/VisualFBEditor.desktop" <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=Visual FB Editor (GTK$GTK)
Comment=IDE for FreeBASIC
Exec=$IDE
Icon=VisualFBEditor
Categories=Development;IDE;TextEditor;
Terminal=false
EOF
mksquashfs "$DIR/app" "$DIR/app.squashfs" -root-owned -noappend -comp zstd -no-progress > "$DIR/squashfs.log" || { cat "$DIR/squashfs.log"; exit 1; }
cat "$RUNTIME" "$DIR/app.squashfs" > "$OUT"
chmod +x "$OUT"
echo "Ready: $OUT"

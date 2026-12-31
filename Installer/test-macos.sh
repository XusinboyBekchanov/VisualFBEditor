#!/bin/bash
# On a Mac: the compiler of the bundle compiles a program, then the IDE starts, opens a program, compiles it and starts it.
#
#   test-macos.sh <VisualFBEditor.app> <folder for the pictures of the windows>
set -e
mkdir -p "$2"
SNAPSHOTS=$(cd "$2" && pwd)
T=$(mktemp -d)
# A copy: the IDE writes its log next to its program
cp -R "$1" "$T/VisualFBEditor.app"
APP="$T/VisualFBEditor.app"
IDE="$APP/Contents/MacOS/VisualFBEditor"
MFF="$APP/Contents/Resources/Controls/MyFbFramework"
F="$APP/Contents/Resources/Compilers/fbc"
CPU=$(uname -m)
if [ "$CPU" = arm64 ]; then CPU=aarch64; fi
# The settings of the first start
export HOME="$T/home"
mkdir -p "$HOME/Documents" "$T/program"
cp "$MFF/examples/Hello.bas" "$T/program/"
cd "$T"
# alarm: a program that hangs does not stop the job. On a crash lldb gives the place
run() {
	perl -e 'alarm shift; exec @ARGV' "$@" && return
	echo "Failed: $*"
	perl -e 'alarm 120; exec @ARGV' lldb --batch -o run -k "bt 25" -k "quit 1" -- "$2" 2>&1 | grep -E 'frame #|stop reason' | head -n 26 || true
	exit 1
}

"$F/bin/fbc" -d __USE_COCOA__ -target darwin-$CPU -gen gcc -r -m Hello -i "$MFF" program/Hello.bas
sh "$MFF/mff/Cocoa/build.sh" program/Hello.c Hello "$F"
MFF_SNAPSHOT="$SNAPSHOTS/Hello" run 60 ./Hello

# The IDE like from Finder, only its windows (open needs a user who is signed in on the screen: always so on GitHub)
if [ "$(stat -f %Su /dev/console)" = root ]; then echo "Nobody is signed in: the windows are not checked"; else
open -n -W --env HOME="$HOME" --env MFF_SNAPSHOT="$SNAPSHOTS/IDE" --env MFF_SNAPSHOT_DELAY=20 "$APP" &
OPEN=$!
for i in $(seq 90); do kill -0 $OPEN 2> /dev/null || break; sleep 1; done
pkill -f "$IDE" || true
if ! ls "$SNAPSHOTS"/IDE_*.png > /dev/null; then echo "The window of the IDE did not appear"; exit 1; fi
fi

export VFBE_TEST_LOG="$T/start.log" VFBE_TEST_FILE="$T/program/Hello.bas" VFBE_TEST_RUN_SNAPSHOT="$SNAPSHOTS/StartedByIDE"
MFF_SNAPSHOT="$SNAPSHOTS/IDECompile" MFF_SNAPSHOT_DELAY=60 run 180 "$IDE"
cat "$VFBE_TEST_LOG" || true
ls "$SNAPSHOTS"
if ! ls "$SNAPSHOTS"/StartedByIDE_* > /dev/null; then echo "Start of the IDE did not run the program"; exit 1; fi

#!/bin/sh
# Build the patched Godot 4.7.2 Linux x86_64 release template that the
# Linux export uses, and install it where build_app.sh looks for it.
#
# Why: Godot 4.5 to 4.7.x crash once a process has made about 2^31 RIDs
# (godotengine/godot#124509): the RID with validator 0x7FFFFFFF matches
# every other owner's free slot, and free_rid() dereferences NULL. NERViewer
# redraws ~120 polygons a frame and reached it after 20 h 51 m, day after
# day. rid-124819.patch is upstream's fix (godotengine/godot#124819, merged
# for 4.8), one line, on 4.7.2-stable; it drops out when we move to 4.8.
#
# Pinned: Godot 4.7.2-stable, commit GODOT_COMMIT below. Built with scons
# platform=linuxbsd target=template_release arch=x86_64 debug_symbols=yes;
# the installed template is the stripped copy, and the one with symbols is
# kept beside it (.debug) for reading a core.
#   GODOT_SRC   a 4.7.2-stable checkout to build in (default: cloned into
#               ${XDG_CACHE_HOME:-~/.cache}/grimoire/godot-4.7.2)
#   SCONS       scons to run (default: scons on PATH, else a venv beside
#               the source)
# A build on another toolchain gives another sha256: then update
# linux_release.x86_64.sha256 beside this script, in both repos.
set -e
GODOT_COMMIT=ed1daf0bf001b61586d9930840f2f1394092c079
HERE=$(cd "$(dirname "$0")" && pwd)
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/grimoire/godot-templates/4.7.2.stable-rid124819"
SRC=${GODOT_SRC:-${XDG_CACHE_HOME:-$HOME/.cache}/grimoire/godot-4.7.2}

if [ ! -d "$SRC/.git" ]; then
  git clone --depth 1 --branch 4.7.2-stable https://github.com/godotengine/godot.git "$SRC"
fi
cd "$SRC"
# The patch sits on the pinned commit or is it (applied by an earlier run).
if git merge-base --is-ancestor "$GODOT_COMMIT" HEAD 2>/dev/null && \
   git diff --quiet "$GODOT_COMMIT" HEAD -- . ':!core/templates/rid_owner.h' && \
   grep -q '_gen_id() % 0x7FFFFFFE' core/templates/rid_owner.h; then
  echo "-- $SRC has the patch on $GODOT_COMMIT"
elif [ "$(git rev-parse HEAD)" = "$GODOT_COMMIT" ]; then
  git apply "$HERE/rid-124819.patch"
else
  echo "$SRC is at $(git rev-parse HEAD), not 4.7.2-stable ($GODOT_COMMIT)"
  exit 1
fi
git diff "$GODOT_COMMIT" -- core/templates/rid_owner.h | grep -q '^+.*% 0x7FFFFFFE' \
  || { echo "the rid_owner.h fix isn't in $SRC"; exit 1; }

if [ -z "$SCONS" ]; then
  if command -v scons >/dev/null 2>&1; then SCONS=scons; else
    [ -x "$SRC/../scons-venv/bin/scons" ] || { python3 -m venv "$SRC/../scons-venv" && "$SRC/../scons-venv/bin/pip" install -q scons; }
    SCONS="$SRC/../scons-venv/bin/scons"
  fi
fi
"$SCONS" platform=linuxbsd target=template_release arch=x86_64 debug_symbols=yes

BIN=bin/godot.linuxbsd.template_release.x86_64
mkdir -p "$DEST"
cp "$BIN" "$DEST/linux_release.x86_64.debug.new"
strip --strip-debug -o "$DEST/linux_release.x86_64.new" "$BIN"
mv "$DEST/linux_release.x86_64.debug.new" "$DEST/linux_release.x86_64.debug"
mv "$DEST/linux_release.x86_64.new" "$DEST/linux_release.x86_64"
echo "-- $DEST/linux_release.x86_64"
( cd "$DEST" && sha256sum linux_release.x86_64 )
echo "   pinned: $(cat "$HERE/linux_release.x86_64.sha256")"

#!/bin/sh
# Check the patched Linux x86_64 release template (see build.sh) and link it
# where the Linux export preset reads it: res://.template/linux_release.x86_64
# (game/.template/, gitignored; Godot skips dot directories, so it is never
# packed). Exits non-zero, saying why, when the template is missing or is not
# the pinned build: the export must never fall back to the stock template,
# which crashes after 2^31 RIDs (godotengine/godot#124509).
#   link.sh <game dir>
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
GAME=${1:?usage: link.sh <game dir>}
TPL="${XDG_DATA_HOME:-$HOME/.local/share}/grimoire/godot-templates/4.7.2.stable-rid124819/linux_release.x86_64"
WANT=$(cut -d' ' -f1 "$HERE/linux_release.x86_64.sha256")

if [ ! -f "$TPL" ]; then
  echo "no patched Godot template at $TPL"
  echo "build it: $HERE/build.sh (Godot 4.7.2 with the RID fix, godotengine/godot#124819)"
  exit 1
fi
GOT=$(sha256sum "$TPL" | cut -d' ' -f1)
if [ "$GOT" != "$WANT" ]; then
  echo "the Godot template at $TPL is not the pinned build"
  echo "  sha256 $GOT"
  echo "  pinned $WANT ($HERE/linux_release.x86_64.sha256)"
  echo "rebuild it with $HERE/build.sh, or pin the new build if it was made on purpose"
  exit 1
fi
mkdir -p "$GAME/.template"
ln -sfn "$TPL" "$GAME/.template/linux_release.x86_64"
echo "-- template: patched 4.7.2 (rid-124819), sha256 ${GOT%"${GOT#????????????}"}…"

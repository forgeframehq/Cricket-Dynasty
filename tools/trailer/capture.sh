#!/bin/bash
# Records the scripted trailer tour (dev/trailer.gd) with Godot's Movie Maker: <out>/raw.avi + <out>/cues.json.
#   tools/trailer/capture.sh [out_dir] [club name]
# Runs with the lookalike star names switched off, so every name on screen is made up (safe for store videos).
# Env: GODOT (binary, default /tmp/Godot_v4.7.2-stable_linux.x86_64), W/H (default 1920x1080), FPS (default 30)
set -e
cd "$(dirname "$0")/../.."
GODOT=${GODOT:-/tmp/Godot_v4.7.2-stable_linux.x86_64}
OUT=${1:-/tmp/trailer}
CLUB=${2:-Bengaluru Royals}
EXTRA=${EXTRA:-}
W=${W:-1920}; H=${H:-1080}; FPS=${FPS:-30}
mkdir -p "$OUT"; rm -f "$OUT/raw.avi" "$OUT/cues.json"
[ -d .godot/imported ] || timeout 600 $GODOT --headless --path . --import > /dev/null 2>&1 || true
cp scripts/stars.gd /tmp/stars.gd.keep
trap 'cp /tmp/stars.gd.keep scripts/stars.gd; rm -f override.cfg' EXIT
# Movie Maker records the window, which otherwise opens at the project's base size (1340x620): open it at W x H
printf '[display]\nwindow/size/window_width_override=%s\nwindow/size/window_height_override=%s\n' $W $H > override.cfg
sed -i 's/^const ENABLED = true/const ENABLED = false/' scripts/stars.gd
timeout 3000 xvfb-run -a -s "-screen 0 ${W}x${H}x24" $GODOT --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution ${W}x${H} --fixed-fps $FPS --write-movie "$OUT/raw.avi" -- --trailer out="$OUT" "club=$CLUB" $EXTRA > "$OUT/capture.log" 2>&1 || true
grep -q "TRAILER DONE" "$OUT/capture.log" || { echo "capture failed, see $OUT/capture.log"; exit 1; }
echo "recorded $OUT/raw.avi ($(grep -c '^cue ' "$OUT/capture.log") shots)"

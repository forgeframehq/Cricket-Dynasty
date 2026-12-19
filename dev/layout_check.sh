#!/bin/bash
# Layout check before an APK ships: the screenshot walk at several phone shapes, every visible text audited
# (cut off, cut by a panel, off screen, under the camera). Prints a summary; exit code 1 if anything is wrong.
#   dev/layout_check.sh [godot binary]
GODOT=${1:-/tmp/Godot_v4.7.2-stable_linux.x86_64}
cd "$(dirname "$0")/.."
OUT=/tmp/layout
rm -rf $OUT; mkdir -p $OUT
fail=0
# name  width height  extra args
while read name w h extra; do
  rm -rf /tmp/shots
  timeout 900 xvfb-run -a -s "-screen 0 ${w}x${h}x24" $GODOT --path . --audio-driver Dummy --rendering-driver opengl3 \
    --resolution ${w}x${h} -- --shots $extra > $OUT/$name.log 2>&1
  mkdir -p $OUT/$name; cp /tmp/shots/*.png /tmp/shots/layout.txt $OUT/$name/ 2>/dev/null
  n=$(grep -c . $OUT/$name/layout.txt 2>/dev/null || echo "?")
  errs=$(grep -c "SCRIPT ERROR" $OUT/$name.log)
  echo "$name ${w}x${h} $extra: $n layout problems, $errs script errors"
  [ "$n" != "0" ] && fail=1
  [ "$errs" != "0" ] && fail=1
done <<SHAPES
phone_16x9 1920 1080
phone_19x9 2340 1080 notch=80
phone_20x9 2400 1080 notch=90
phone_21x9 2520 1080 notch=100
small_phone 1280 720
tablet 2000 1200
SHAPES
exit $fail

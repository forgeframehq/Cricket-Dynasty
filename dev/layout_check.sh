#!/bin/bash
# Fit check: the screenshot walk at the common phone and tablet shapes, every screen audited. A shape fails on any
# text cut off or smaller than 14 px or shortened with "…", any box pushed past the screen or its panel, anything in the 3% band along the
# edges (rounded corners, curved glass) or under the camera, or any script error. Exit code 1 if anything fails.
#   dev/layout_check.sh [shape names...]     (no names: all shapes, 3 at a time; pc_* = the Windows build: desktop UI size)
# Env: GODOT (binary), JOBS (parallel walks), OUT (results folder)
GODOT=${GODOT:-/tmp/Godot_v4.7.2-stable_linux.x86_64}
JOBS=${JOBS:-3}
OUT=${OUT:-/tmp/layout}
cd "$(dirname "$0")/.."
SHAPES="
small_16x9      1280 720
phone_16x9      1920 1080
phone_18x9      2160 1080
phone_19x9      2340 1080 notch=80
iphone_19x9     2532 1170 notch=110
phone_20x9      2400 1080 notch=90
phone_20x9_qhd  2670 1200 notch=90
phone_21x9      2520 1080 notch=100
fold_cover_23x9 2316 904 notch=70
tablet_16x10    1920 1200
tablet_4x3      2048 1536
fold_open_5x4   2208 1768
small_16x9_xl   1280 720 text=2
phone_21x9_xl   2520 1080 notch=100 text=2
pc_1080p        1920 1080 pc ui=1
pc_1080p_80     1920 1080 pc ui=2
pc_768p         1366 768 pc ui=1
pc_1440p_uw     3440 1440 pc ui=1
pc_16x10_xl     1680 1050 pc text=2
"
want="$*"
mkdir -p $OUT
run_one() {
  local name=$1 w=$2 h=$3 extra=$4
  extra="${extra#-}"
  rm -rf $OUT/$name; mkdir -p $OUT/$name
  timeout 2400 xvfb-run -a -s "-screen 0 ${w}x${h}x24" $GODOT --path . --audio-driver Dummy --rendering-driver opengl3 \
    --resolution ${w}x${h} -- --shots out=$OUT/$name $extra > $OUT/$name.log 2>&1
  local n errs
  if [ -f $OUT/$name/layout.txt ]; then n=$(grep -c . $OUT/$name/layout.txt); else n="no-result"; fi
  errs=$(grep -c "SCRIPT ERROR" $OUT/$name.log)
  echo "$name ${w}x${h} $extra: $n layout problems, $errs script errors" | tee $OUT/$name.summary
}
export -f run_one; export GODOT OUT
echo "$SHAPES" | while read name w h extra; do
  [ -z "$name" ] && continue
  if [ -n "$want" ] && ! [[ " $want " == *" $name "* ]]; then continue; fi
  echo "$name $w $h ${extra:--}"
done | xargs -P $JOBS -L 1 bash -c 'run_one "$0" "$1" "$2" "$3 $4"'
fail=0
for f in $OUT/*.summary; do
  grep -q ": 0 layout problems, 0 script errors" $f || fail=1
done
if [ $fail = 1 ]; then
  echo "FIT CHECK FAILED"
  for d in $OUT/*/; do [ -s $d/layout.txt ] && grep . $d/layout.txt | sed "s|^|$(basename $d): |" | head -40; done
fi
exit $fail

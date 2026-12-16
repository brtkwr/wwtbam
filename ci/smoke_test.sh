#!/usr/bin/env bash
# CI smoke test: boot the original WWTBAM.EXE headless in DOSBox and check
# that it actually draws the title screen (the spotlight logo), rather than
# crashing back to the DOS prompt or sitting on a black screen.
#
# DOSBox's own welcome banner and prompt are coloured text, so a plain
# "enough colours / enough non-black pixels" test passes even when the game
# never starts. Instead, count pixels of the logo's dark magenta ring (EGA
# attribute 5, #AA00AA), a colour the DOSBox shell never draws.
set -euo pipefail

WORK=$(mktemp -d)
XVFB_PID=""
DOSBOX_PID=""
cleanup() {
  [ -n "$DOSBOX_PID" ] && kill "$DOSBOX_PID" 2>/dev/null || true
  [ -n "$XVFB_PID" ] && kill "$XVFB_PID" 2>/dev/null || true
  rm -rf "$WORK"
}
trap cleanup EXIT

unzip -q WWTBAM.DAT -d "$WORK/c"

cat > "$WORK/dosbox.conf" <<EOF
[sdl]
output=surface
[autoexec]
mount c $WORK/c
c:
WWTBAM.EXE
EOF

Xvfb :99 -screen 0 1024x768x24 &
XVFB_PID=$!
sleep 2
DISPLAY=:99 dosbox -conf "$WORK/dosbox.conf" &> "$WORK/dosbox.log" &
DOSBOX_PID=$!

# wait for the DOSBox window
WIN=""
for _ in $(seq 1 30); do
  WIN=$(DISPLAY=:99 xdotool search --name "DOSBox" 2>/dev/null | head -1 || true)
  [ -n "$WIN" ] && break
  sleep 1
done
if [ -z "$WIN" ]; then
  echo "FAIL: DOSBox window never appeared"
  cat "$WORK/dosbox.log"
  exit 1
fi

# The intro is paced by CPU busy loops, so when the ring is on screen depends
# on DOSBox's cycle rate. Poll once a second for 30 s and pass as soon as one
# frame shows the ring. In docs/screenshots/01-title-animation.png it is
# 11,653 pixels.
BEST=0
for i in $(seq 1 30); do
  sleep 1
  if ! kill -0 "$DOSBOX_PID" 2>/dev/null; then
    echo "FAIL: DOSBox exited before the title logo appeared"
    cat "$WORK/dosbox.log"
    exit 1
  fi
  DISPLAY=:99 import -window "$WIN" "$WORK/shot.png"
  RING=$(convert "$WORK/shot.png" -fuzz 8% -fill black +opaque '#AA00AA' \
    -fill white -fuzz 8% -opaque '#AA00AA' -format "%[fx:int(mean*w*h)]" info:)
  [ "$RING" -gt "$BEST" ] && BEST=$RING
  if [ "$RING" -ge 5000 ]; then
    echo "ok: title logo ring on screen after ${i}s ($RING magenta pixels)"
    exit 0
  fi
done
echo "FAIL: the title logo never rendered (most magenta ring pixels in any frame: $BEST)"
exit 1

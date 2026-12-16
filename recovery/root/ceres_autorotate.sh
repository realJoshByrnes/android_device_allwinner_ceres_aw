#!/system/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Follow the mir3da accelerometer after boot. The boot-time orientation is decided earlier by
# ceres_early.sh (before the UI starts); this only reacts to the frame being turned afterwards.
#
# Two mounting positions are supported:
#   portrait                                gravity on +x (~+1000 counts = 1g)  -> rotation 270
#   landscape (frame turned 90 deg clockwise) gravity on +y                      -> rotation 180
# The z axis of this sensor reads 0, so only x and y are used.
#
# This only sets properties. The patched TWRP re-reads persist.twrp.rotation about once a
# second and reloads its theme in-process (normal recovery AND fastbootd mode); the touch code
# reads persist.twrp.touch_* on every touch. Nothing is restarted, so a running fastboot
# transfer is not interrupted. The switch is deferred while a recovery operation is running
# (reloading the theme returns the UI to its start page): TWRP logs operation_start/_end.

THRESH=500
SAMPLES=4        # x 0.5 s = the new orientation must hold for ~2 s

busy() {
  last=$(grep -E "operation_(start|end)" /tmp/recovery.log 2>/dev/null | tail -n 1)
  case "$last" in
    *operation_start*) return 0 ;;
  esac
  return 1
}

D=""
for e in /sys/class/input/event*; do
  [ "$(cat $e/device/name 2>/dev/null)" = mir3da ] && D=$e/device
done
[ -n "$D" ] || exit 1
echo 1 > $D/enable 2>/dev/null

cur=$(getprop ceres.orient)
[ -n "$cur" ] || cur=portrait
cand=""; n=0
while true; do
  v=$(cat $D/axis_data 2>/dev/null)
  x=${v#*x=}; x=${x%%;*}; x=${x// /}
  y=${v#*y=}; y=${y%%;*}; y=${y// /}
  new=""
  if [ -n "$x" ] && [ -n "$y" ]; then
    [ "$x" -gt $THRESH ] 2>/dev/null && new=portrait
    [ "$y" -gt $THRESH ] 2>/dev/null && new=landscape
  fi
  if [ -n "$new" ] && [ "$new" != "$cur" ]; then
    if [ "$new" = "$cand" ]; then n=$((n+1)); else cand=$new; n=1; fi
    if [ $n -ge $SAMPLES ] && ! busy; then
      if [ "$new" = landscape ]; then
        setprop persist.twrp.touch_swap 1; setprop persist.twrp.touch_flip_x 0; setprop persist.twrp.touch_flip_y 1
        setprop persist.twrp.rotation 180
      else
        setprop persist.twrp.touch_swap 0; setprop persist.twrp.touch_flip_x 1; setprop persist.twrp.touch_flip_y 1
        setprop persist.twrp.rotation 270
      fi
      setprop ceres.orient $new
      cur=$new; cand=""; n=0
    fi
  else
    cand=""; n=0
  fi
  sleep 0.5
done

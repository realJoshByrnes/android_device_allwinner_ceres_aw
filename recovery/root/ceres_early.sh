#!/system/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Runs synchronously from init (exec in "on init"), BEFORE the recovery UI starts, so the very
# first frame already has the right orientation and the right input devices:
#   1. read the mir3da accelerometer and set the rotation + touch-mapping properties
#   2. hide every input node except the touchscreen (gslX680) and the power key (axp803-pek);
#      TWRP treats any device with ABS axes as a touchscreen (accelerometer, light sensor and IR
#      receiver would otherwise generate phantom taps)
# Everything is time-bounded (the caller also wraps this in `timeout`) so boot can never hang here.

# ---- 1. orientation -------------------------------------------------------------------
D=""
for e in /sys/class/input/event*; do
  [ "$(cat $e/device/name 2>/dev/null)" = mir3da ] && D=$e/device
done

orient=portrait
if [ -n "$D" ]; then
  echo 1 > $D/enable 2>/dev/null
  i=0
  while [ $i -lt 30 ]; do
    i=$((i+1))
    v=$(cat $D/axis_data 2>/dev/null)
    x=${v#*x=}; x=${x%%;*}; x=${x// /}
    y=${v#*y=}; y=${y%%;*}; y=${y// /}
    if [ -n "$x" ] && [ -n "$y" ]; then
      if [ "$y" -gt 500 ] 2>/dev/null; then orient=landscape; break; fi
      if [ "$x" -gt 500 ] 2>/dev/null; then orient=portrait; break; fi
    fi
    sleep 0.05
  done
fi

if [ "$orient" = landscape ]; then
  setprop persist.twrp.touch_swap 1; setprop persist.twrp.touch_flip_x 0; setprop persist.twrp.touch_flip_y 1
  setprop persist.twrp.rotation 180
else
  setprop persist.twrp.touch_swap 0; setprop persist.twrp.touch_flip_x 1; setprop persist.twrp.touch_flip_y 1
  setprop persist.twrp.rotation 270
fi
setprop ceres.orient $orient

# ---- 2. input filter ------------------------------------------------------------------
mkdir -p /dev/input_hidden
for n in /sys/class/input/event*; do
  b=${n##*/}
  name=$(cat $n/device/name 2>/dev/null)
  if [ "$name" != "gslX680" ] && [ "$name" != "axp803-pek" ]; then
    # the node is created by ueventd; give it a moment to appear
    j=0
    while [ ! -e /dev/input/$b ] && [ $j -lt 40 ]; do j=$((j+1)); sleep 0.05; done
    [ -e /dev/input/$b ] && mv /dev/input/$b /dev/input_hidden/$b
  fi
done

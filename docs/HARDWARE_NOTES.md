# Hardware and boot-flow notes

Everything here was measured on one unit (model EB501322, stock Android 10 build). Treat it as
"observed on that unit", not as vendor documentation.

## Platform

| | |
|---|---|
| SoC | Allwinner A133 (`sun50iw10p1`), 4x Cortex-A53, PowerVR GE8300 |
| Product / board | `ceres-aw`, model `EB501322` |
| RAM / storage | 1 GB / 29 GB eMMC |
| Kernel | 64-bit, Linux 4.9.170, `CONFIG_ARM64` + `CONFIG_COMPAT` |
| Userspace | **32-bit only** (`zygote32`, `armeabi-v7a`), Treble (`ro.vndk.version=29`) |
| Display | 1920x1080, 32 bpp framebuffer (`/dev/graphics/fb0`), double buffered (virtual 1920x2160) |
| Touch | GSL X680 (`gslX680`), driver module `gslX680new.ko`, raw range x 0-1920, y 0-1200 |
| Sensors | `mir3da` accelerometer, `pt3r850-lsensor` light sensor, `MH248` hall sensor, IR receiver |
| Buttons | one power button (`axp803-pek`, KEY_POWER) and nothing else |
| Bootloader | Allwinner U-Boot, locked down: `fastboot boot` is a stub |

Partitions are **not A/B**: `boot` 64 MiB, `recovery` 32 MiB, `misc` 16 MiB, `super` 2 GiB
(`system`, `vendor`, `product` inside), `UDISK` (`/data`, f2fs, unencrypted).

The frame is mounted **portrait** on its stand and **landscape** (turned 90 degrees clockwise) on
its hooks. The panel is mounted so that the framebuffer's left edge is the portrait top.

## Getting into recovery

The frame has one button, so recovery is reached through the `misc` partition.

* `adb reboot recovery` does **not** boot the recovery partition on this frame.
* The bootloader boots `recovery` when `misc` contains a Bootloader Control Block (BCB) with the
  command `boot-recovery` at offset 0 and `recovery\n` at offset 64. It clears the BCB as it reads it,
  so the request is one-shot.
* Adding `--fastboot` to the recovery field (`recovery\n--fastboot\n`) starts TWRP in fastbootd mode.
* From the bootloader's fastboot mode, `fastboot flash misc bcb.bin` writes it with no Android boot
  in between. `tools/flash_recovery.py` does all of this.

### Android overwrites a custom recovery

Every normal Android boot runs `/system/bin/install-recovery.sh` (service `flash_recovery`). It
compares the SHA-1 of the **whole 32 MiB recovery partition** with the stock image and, if it differs,
rebuilds the stock recovery from the `boot` partition plus `/system/recovery-from-boot.p`.

So a custom recovery only survives until the next normal Android boot. Flash it and go straight
into it. A side effect is a free safety net: any normal boot restores the stock recovery.

### `fastboot boot` does not work

The bootloader accepts the image (`max-download-size` is 0x02000000, 32 MiB) and prints "Booting",
then does nothing. Use the flash route above.

## USB identities

| Mode | VID:PID |
|---|---|
| Normal Android | `1F3A:1001` (`1F3A:1007` composite) |
| Bootloader fastboot | `1F3A:1010` |
| `fastbootd` (stock recovery or TWRP) | `18D1:4EE0` |
| TWRP / recovery adb | `18D1:D001` |
| Allwinner FEL (boot ROM) | `1F3A:EFE8` |

On Windows, `fastbootd` (`18D1:4EE0`) needs a WinUSB driver bound to the device (Zadig works) before
`fastboot.exe` can see it.

## FEL mode

`1F3A:EFE8` is the SoC's boot ROM USB mode. It appeared after the first test image failed to boot
and once transiently during `adb reboot fastboot` from TWRP. A mains power-cycle returned the frame to
normal both times. If your frame shows up as `1F3A:EFE8` after a flash, unplug the power for a few seconds.
The recovery image header must match the stock one (`os_version`, cmdline, offsets). `BoardConfig.mk`
sets these so the build output needs no patching.

## Why the odd bits of this tree exist

| Item | Reason |
|---|---|
| `TW_EXCLUDE_MTP` | TWRP's `sys.usb.config=mtp,adb` has no configfs rule here, so the UDC stays unbound. |
| `BOARD_RAMDISK_USE_LZMA` | A gzip ramdisk makes the image ~35 MB; the partition is 32 MiB. LZMA gives ~31.6 MB. |
| Input filter (`ceres_early.sh`) | TWRP treats every device with ABS axes as a touchscreen. The accelerometer, light sensor and IR receiver generate phantom taps at the screen centre. The `TW_WHITELIST_INPUT` / `TW_INPUT_BLACKLIST` flags did not work, so the other nodes are moved out of `/dev/input` before the UI starts. |
| `persist.twrp.rotation` | The build-time `TW_ROTATION` flag had no effect on this device; the runtime property does. Portrait is 270, landscape is 180. |
| `patches/0001` | Touch swap/flip became runtime properties, so the touch mapping can follow the orientation. |
| `patches/0002` | Rotation is re-read at runtime. Restarting the recovery service to rotate drops fastbootd mode and interrupts running operations. |
| Accelerometer thresholds | Gravity reads about +1000 counts (1 g) on x in portrait and on y in landscape. The z axis always reads 0. A frame leaning back on a stand reads ~990. |

## Build pitfalls

* The prebuilt clang in the twrp-11 tree segfaults randomly on some hosts. Just re-run the build.
* The ramdisk staging directory (`out/target/product/ceres_aw/recovery/root/`) is not always refreshed by
  incremental builds. After changing C++ in `bootable/recovery`, check that the unpacked ramdisk
  contains your change (grep for a new string). Delete the stale file and the `ramdisk-recovery.*` files if not.
* A binary that is missing from the staging directory is **not** recreated automatically. An image without
  `libminuitwrp.so` will not start the UI.
* `BOARD_KERNEL_CMDLINE` must not contain `buildvariant=eng`; the build adds it (a duplicate was in the
  image that dropped the SoC into FEL).

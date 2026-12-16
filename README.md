# TWRP device tree: Anko 21.5" digital photo frame (Allwinner A133, `ceres_aw`)

Team Win Recovery Project (TWRP) 3.7.0_11 (Android 11 base, branch `twrp-11`) for the Anko (Kmart)
[21.5" Wi-Fi digital photo frame](https://www.kmart.com.au/product/21.5in.-wi-fi-digital-photo-frame-43758883/), a Frameo-platform device with an Allwinner A133 SoC.

> **Unofficial and experimental.** Tested on a single unit. You flash a recovery partition by
> following this; read [Warnings](#warnings) first. Not affiliated with or endorsed by Anko, Kmart,
> Allwinner, Frameo or Team Win. Product and company names are used only to identify the hardware.

| | |
|---|---|
| Model / codename | EB501322 / `ceres-aw` (`ceres_aw`) |
| SoC | Allwinner A133 (`sun50iw10p1`), 4x Cortex-A53, PowerVR GE8300 |
| Memory / storage | 1 GB / 29 GB eMMC |
| Display | 1920x1080, mountable portrait or landscape |
| Stock firmware | Android 10, 64-bit 4.9.170 kernel, **32-bit-only userspace** |
| Input | capacitive touch (GSL X680), one power button |

## Status

Verified on the test unit:

| Feature | Status |
|---|---|
| Boots from the `recovery` partition | works (via a `misc` boot request, see [How it boots](#how-it-boots)) |
| Display | works |
| Touch | works in portrait. Landscape uses a mapping derived from the panel geometry and has not been verified by tapping; please report |
| Orientation | works: decided from the accelerometer **before** the first frame (checked in portrait), and the UI follows the frame when it is turned |
| ADB | works, root, no authorisation prompt |
| `/data` (unencrypted f2fs) | mounts, internal storage visible |
| Power button | blanks / wakes the screen |
| fastbootd mode | starts and shows the fastboot page; rotation works there too |

Not tested (do not assume these work):

| Feature | Status |
|---|---|
| Backup / restore | untested |
| Flashing a zip, `adb sideload` | untested |
| Wipe / format | untested |
| `fastboot flash` over fastbootd (including logical partitions in `super`) | untested; stock fastbootd on this frame was unreliable |
| External storage, USB OTG | untested |

Not supported: MTP (excluded, see [notes](docs/HARDWARE_NOTES.md)), decryption (the device is not
encrypted), brightness control.

## Warnings

* **Only `recovery` and `misc` are written.** `boot`, `super` and the kernel are untouched, and a normal
  Android boot restores the stock recovery. Take a full partition backup first anyway.
* **FEL mode.** The first test image dropped the SoC into the Allwinner boot ROM's FEL mode
  (`1F3A:EFE8`). A mains power-cycle recovered it. That image had a different header (`os_version`, extra and duplicated
  command-line arguments) from the stock one. Every later image has matched the stock header and booted, but the
  cause was never confirmed. Have a way to cut the power.
* **There is no key to force recovery.** The only button is power. Recovery is reached through `misc`
  with the helper script below. If the frame bootloops in the *stock* system, this repository has no fix
  for that.
* **Android overwrites a custom recovery** at the next normal boot (`install-recovery.sh`). Go from
  fastboot straight into recovery.
* TWRP's `adbd` runs as root without authorisation, like the stock firmware. Anyone with USB access has
  a root shell in recovery.

## How it boots

The bootloader boots `recovery` only when `misc` holds a boot-recovery request; `adb reboot recovery`
does not do this on this frame, and `fastboot boot` is a stub. `tools/flash_recovery.py` flashes the image,
writes the request and reboots. Details and the other findings are in
[docs/HARDWARE_NOTES.md](docs/HARDWARE_NOTES.md).

## Install

Requirements: Python 3, `adb` and `fastboot` (platform-tools), the frame connected over USB with
adb enabled (the stock firmware has it on).

```sh
# 1. A recovery image built from this tree (see Building), then:
python3 tools/flash_recovery.py out/target/product/ceres_aw/recovery.img

# optional: start TWRP in fastbootd mode instead of the normal UI
python3 tools/flash_recovery.py --fastbootd out/target/product/ceres_aw/recovery.img
```

The script writes `recovery` and `misc` only, then reboots into TWRP. On Windows you also need the
bootloader's fastboot driver; for `fastbootd` (`18D1:4EE0`) bind WinUSB to it (for example with Zadig).

## Building

This tree is built inside a TWRP `twrp-11` source tree. Tested on Debian under WSL2.

```sh
repo init --depth=1 -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_aosp.git -b twrp-11
repo sync -c -j8 --force-sync --no-clone-bundle --no-tags

git clone https://github.com/realJoshByrnes/android_device_allwinner_ceres_aw device/allwinner/ceres_aw

# the TWRP source patches (patches/ are GPL-3.0, see Licensing)
device/allwinner/ceres_aw/tools/apply_patches.sh "$PWD"

# the vendor's kernel, DTB and touch module are not in this repository. Dump the recovery
# partition from your own frame and extract them:
adb exec-out "dd if=/dev/block/by-name/recovery bs=1M" > recovery_stock.img
python3 device/allwinner/ceres_aw/tools/extract_prebuilts.py recovery_stock.img

export ALLOW_MISSING_DEPENDENCIES=true LC_ALL=C
source build/envsetup.sh
lunch twrp_ceres_aw-eng
mka -j8 recoveryimage
```

Notes:

* The output is `out/target/product/ceres_aw/recovery.img`, about 31.6 MB; the partition is 32 MiB.
  It needs no header patching: `os_version` and the command line are set in `BoardConfig.mk`.
* The prebuilt clang can segfault randomly; re-run the build.
* After editing C++ in `bootable/recovery`, check the ramdisk really contains your change. See
  "Build pitfalls" in [docs/HARDWARE_NOTES.md](docs/HARDWARE_NOTES.md).
* To keep your username out of the image, build with `USER`, `BUILD_USERNAME` and `BUILD_HOSTNAME` set to
  neutral values.

## What is in this tree

| Path | Purpose |
|---|---|
| `BoardConfig.mk`, `twrp_ceres_aw.mk`, `AndroidProducts.mk` | board and product configuration |
| `recovery.fstab` | partitions (`system`/`vendor`/`product` are logical partitions in `super`) |
| `recovery/root/init.recovery.sun50iw10p1.rc` | loads the touch module, runs the orientation step before the UI |
| `recovery/root/ceres_early.sh` | before the first frame: reads the accelerometer, sets rotation and touch mapping, hides non-touch input devices |
| `recovery/root/ceres_autorotate.sh` | after boot: follows the frame being turned |
| `patches/` | TWRP source patches (runtime touch orientation, in-process rotation) |
| `tools/extract_prebuilts.py` | extracts the kernel, DTB and touch module from your own stock recovery image |
| `tools/flash_recovery.py` | flash `recovery` + `misc` and boot straight into TWRP |
| `tools/apply_patches.sh` | apply `patches/` to a TWRP tree |

## Orientation

The frame can be mounted in two positions (stand: portrait, hooks: landscape).
`ceres_early.sh` reads the `mir3da` accelerometer once, before the recovery UI starts, so the first frame is
already laid out correctly. `ceres_autorotate.sh` then watches for the frame being turned and changes
`persist.twrp.rotation` and the `persist.twrp.touch_*` properties; the patched TWRP applies them in-process
(no service restart, so fastbootd mode and running operations are not disturbed). A change is applied only
after it has held for about two seconds, and not while a recovery operation is running.

You can override it by hand:

```sh
adb shell setprop persist.twrp.rotation 180        # 270 = portrait, 180 = landscape
adb shell setprop persist.twrp.touch_swap 1        # touch: swap x/y
adb shell setprop persist.twrp.touch_flip_x 0      # touch: mirror x
adb shell setprop persist.twrp.touch_flip_y 1      # touch: mirror y
```

(`ceres_autorotate.sh` will overwrite these when the frame is next turned.)

## Licensing

* The device tree files and the scripts in `tools/` are licensed under the **Apache License 2.0**.
  See [LICENSE](LICENSE).
* The files in `patches/` modify TWRP's own source, which is **GPL-3.0-or-later** (see TWRP's `NOTICE`).
  The patches are therefore GPL-3.0-or-later, see [LICENSES/GPL-3.0.txt](LICENSES/GPL-3.0.txt).
* The vendor's kernel, device tree blob and the `gslX680new.ko` module are the vendor's GPLv2 material.
  They are **not** distributed here; `tools/extract_prebuilts.py` takes them from your own device. The
  frame's maker has not published the corresponding source.
* TWRP and the AOSP components it builds from keep their own licences.

## Credits

Device tree by JD Byrnes ([@realJoshByrnes](https://github.com/realJoshByrnes)). Team Win and the TWRP contributors; the AOSP project; the minimal-manifest-twrp maintainers.

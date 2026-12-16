#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""
Flash a TWRP image to the frame and boot straight into it.

Why this is more than `fastboot flash recovery`:

  * The bootloader only boots the recovery partition when the `misc` partition holds a
    "boot-recovery" request (a Bootloader Control Block). `adb reboot recovery` does not do this
    on this frame. The bootloader clears the request as it reads it, so it is needed every time.
  * Every normal Android boot runs install-recovery.sh, which notices that the recovery
    partition no longer matches the stock image and silently rewrites it. So you must go from
    fastboot straight into recovery with no Android boot in between. This script does that.

Steps: [adb reboot bootloader] -> fastboot flash recovery -> fastboot flash misc (BCB) -> fastboot reboot

    tools/flash_recovery.py out/recovery.img
    tools/flash_recovery.py --fastbootd out/recovery.img   # start TWRP in fastbootd mode instead

Nothing but the `recovery` and `misc` partitions is written. Requires adb and fastboot on PATH
(or pass --platform-tools DIR) and Python 3.6+.
"""
import argparse
import os
import shutil
import subprocess
import sys
import tempfile
import time

PART_LIMIT = 32 * 1024 * 1024      # size of the recovery partition
BCB_SIZE = 512                      # command[32] status[32] recovery[768]; the first 512 bytes suffice


def make_bcb(fastbootd):
    b = bytearray(BCB_SIZE)
    b[0:13] = b"boot-recovery"
    args = b"recovery\n--fastboot\n" if fastbootd else b"recovery\n"
    b[64:64 + len(args)] = args
    return bytes(b)


def tool(name, pt):
    if pt:
        for cand in (name, name + ".exe"):
            p = os.path.join(pt, cand)
            if os.path.isfile(p):
                return p
    p = shutil.which(name)
    if not p:
        sys.exit("error: %s not found on PATH (use --platform-tools DIR)" % name)
    return p


def run(cmd, check=True):
    print("+ " + " ".join(cmd))
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
    if r.stdout.strip():
        print(r.stdout.rstrip())
    if check and r.returncode != 0:
        sys.exit("error: command failed (exit %d); nothing further was done" % r.returncode)
    return r


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("image")
    ap.add_argument("--fastbootd", action="store_true", help="boot TWRP into fastbootd mode")
    ap.add_argument("--platform-tools", help="directory containing adb and fastboot")
    ap.add_argument("-y", "--yes", action="store_true", help="do not ask for confirmation")
    a = ap.parse_args()

    img = a.image
    if not os.path.isfile(img):
        sys.exit("error: %s not found" % img)
    size = os.path.getsize(img)
    with open(img, "rb") as f:
        magic = f.read(8)
    if magic != b"ANDROID!":
        sys.exit("error: %s is not an Android boot image" % img)
    if size > PART_LIMIT:
        sys.exit("error: image is %d bytes, larger than the 32 MiB recovery partition" % size)

    adb, fastboot = tool("adb", a.platform_tools), tool("fastboot", a.platform_tools)

    print("Image:     %s (%d bytes)" % (img, size))
    print("Will write the `recovery` and `misc` partitions and reboot into TWRP%s." %
          (" (fastbootd mode)" if a.fastbootd else ""))
    print("Do not let the frame boot normal Android before it reaches TWRP: it would restore the stock recovery.")
    if not a.yes and input("Continue? [y/N] ").strip().lower() != "y":
        sys.exit("aborted")

    # get into the bootloader's fastboot mode
    if "\tfastboot" not in run([fastboot, "devices"], check=False).stdout:
        run([adb, "reboot", "bootloader"])
        for _ in range(40):
            time.sleep(2)
            if "\tfastboot" in run([fastboot, "devices"], check=False).stdout:
                break
        else:
            sys.exit("error: frame did not appear in fastboot mode")

    run([fastboot, "flash", "recovery", img])
    with tempfile.TemporaryDirectory() as td:
        bcb = os.path.join(td, "bcb.bin")
        with open(bcb, "wb") as f:
            f.write(make_bcb(a.fastbootd))
        run([fastboot, "flash", "misc", bcb])
    run([fastboot, "reboot"])
    print("Rebooting into TWRP. With adb: `adb wait-for-recovery`.")


if __name__ == "__main__":
    main()

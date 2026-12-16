#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""
Extract the stock kernel, device tree blob and touch-screen module from a stock recovery image
of the Anko 21.5" frame (Allwinner A133 / ceres-aw) and place them where this device tree expects
them:

    prebuilt/Image                  stock arm64 kernel (raw Image, GPLv2)
    prebuilt/ceres.dtb              stock device tree blob
    recovery/root/gslX680new.ko     GSL X680 touch-screen module (GPLv2), needed at early init

These files are the vendor's GPLv2 kernel material and are deliberately NOT part of this
repository. Extract them from a recovery image dumped from your own frame:

    adb root   # the stock firmware allows it
    adb exec-out "dd if=/dev/block/by-name/recovery bs=1M" > recovery_stock.img

    tools/extract_prebuilts.py recovery_stock.img

Only boot image header version 2 (page size 2048) is supported, which is what this frame uses.
Python 3.6+, no third-party modules.
"""
import argparse
import gzip
import hashlib
import lzma
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def die(msg):
    sys.exit("error: " + msg)


def parse_header(d):
    if d[:8] != b"ANDROID!":
        die("not an Android boot image (missing ANDROID! magic)")
    ksize, kaddr, rsize, raddr, ssize, saddr, taddr, page, hver, osver = struct.unpack("<10I", d[8:48])
    if hver != 2:
        die("boot image header version %d is not supported (expected 2)" % hver)
    dtbo_size, = struct.unpack("<I", d[1632:1636])
    hdr_size, = struct.unpack("<I", d[1644:1648])
    dtb_size, = struct.unpack("<I", d[1648:1652])
    return dict(ksize=ksize, rsize=rsize, ssize=ssize, page=page, dtbo_size=dtbo_size,
                hdr_size=hdr_size, dtb_size=dtb_size, osver=osver)


def sections(d, h):
    page = h["page"]
    up = lambda n: (n + page - 1) // page * page
    off = page
    kernel = d[off:off + h["ksize"]]
    off += up(h["ksize"])
    ramdisk = d[off:off + h["rsize"]]
    off += up(h["rsize"])
    off += up(h["ssize"])
    off += up(h["dtbo_size"])
    dtb = d[off:off + h["dtb_size"]]
    return kernel, ramdisk, dtb


def decompress(r):
    if r[:2] == b"\x1f\x8b":
        return gzip.decompress(r)
    if r[:6] == b"\xfd7zXZ\x00" or r[:1] == b"\x5d":
        return lzma.decompress(r)
    if r[:6] == b"070701":
        return r
    die("unknown ramdisk compression (magic %s); gzip, xz/lzma and plain cpio are supported" % r[:4].hex())


def cpio_find(cpio, suffix):
    """Walk a 'newc' cpio archive and return the data of the first file whose name ends with suffix."""
    off = 0
    while off + 110 <= len(cpio):
        if cpio[off:off + 6] != b"070701":
            die("corrupt cpio archive")
        f = [int(cpio[off + 6 + 8 * i:off + 14 + 8 * i], 16) for i in range(13)]
        filesize, namesize = f[6], f[11]
        name = cpio[off + 110:off + 110 + namesize - 1].decode(errors="replace")
        data_off = (off + 110 + namesize + 3) & ~3
        if name == "TRAILER!!!":
            break
        if name.endswith(suffix):
            return cpio[data_off:data_off + filesize]
        off = (data_off + filesize + 3) & ~3
    return None


def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as fh:
        fh.write(data)
    print("  %-34s %9d bytes  sha256 %s" % (os.path.relpath(path, ROOT), len(data), hashlib.sha256(data).hexdigest()[:16]))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("image", help="stock recovery image dumped from the frame")
    ap.add_argument("--out", default=ROOT, help="device tree directory (default: this repository)")
    a = ap.parse_args()

    d = open(a.image, "rb").read()
    h = parse_header(d)
    kernel, ramdisk, dtb = sections(d, h)
    if len(kernel) != h["ksize"] or not kernel:
        die("kernel section is truncated; was the whole partition dumped?")
    if kernel[:4] == b"\x1f\x8b\x08\x00":
        die("kernel is gzip-compressed; this device tree expects a raw arm64 Image")
    if kernel[56:60] != b"ARMd":
        die("kernel does not look like an arm64 Image (no ARM64 magic at offset 56)")
    if not dtb:
        die("image has no dtb section")

    ko = cpio_find(decompress(ramdisk), "gslX680new.ko")
    if ko is None:
        die("gslX680new.ko not found in the ramdisk; use the recovery image, not the boot image")

    print("extracting from %s (os_version 0x%08x):" % (a.image, h["osver"]))
    write(os.path.join(a.out, "prebuilt", "Image"), kernel)
    write(os.path.join(a.out, "prebuilt", "ceres.dtb"), dtb)
    write(os.path.join(a.out, "recovery", "root", "gslX680new.ko"), ko)
    print("done.")


if __name__ == "__main__":
    main()

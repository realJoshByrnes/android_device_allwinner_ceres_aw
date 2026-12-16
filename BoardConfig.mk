#
# Copyright (C) 2026 JD Byrnes (@realJoshByrnes)
#
# SPDX-License-Identifier: Apache-2.0
#
# Board configuration for the Anko 21.5" digital photo frame (Frameo platform)
#   SoC       Allwinner A133 (sun50iw10p1), 4x Cortex-A53, PowerVR GE8300
#   Product   ceres-aw, model EB501322, shipped with Android 10 (API 29)
#   Userspace 32-bit only (zygote32) on a 64-bit (arm64) 4.9.170 kernel
#

DEVICE_PATH := device/allwinner/ceres_aw

# The vendor's kernel, device tree and touch module are GPLv2 material and are not shipped in
# this repository. Extract them from a recovery image dumped from your own frame.
ifeq ($(wildcard $(DEVICE_PATH)/prebuilt/Image),)
$(error $(DEVICE_PATH)/prebuilt/Image is missing: run tools/extract_prebuilts.py on a stock recovery image)
endif
ifeq ($(wildcard $(DEVICE_PATH)/recovery/root/gslX680new.ko),)
$(error $(DEVICE_PATH)/recovery/root/gslX680new.ko is missing: run tools/extract_prebuilts.py)
endif

# Platform
TARGET_BOARD_PLATFORM := sun50iw10
TARGET_BOOTLOADER_BOARD_NAME := ceres-aw
TARGET_NO_BOOTLOADER := true

# Architecture: the userspace is 32-bit, so TWRP is built 32-bit and runs under the 64-bit
# kernel's compat layer.
TARGET_ARCH := arm
TARGET_ARCH_VARIANT := armv8-a
TARGET_CPU_ABI := armeabi-v7a
TARGET_CPU_ABI2 := armeabi
TARGET_CPU_VARIANT := cortex-a53
TARGET_CPU_VARIANT_RUNTIME := cortex-a53

# Kernel: the stock arm64 Image and DTB, boot image header v2 (addresses from the stock image)
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/Image
BOARD_INCLUDE_DTB_IN_BOOTIMG := true
BOARD_PREBUILT_DTBIMAGE_DIR := $(DEVICE_PATH)/prebuilt
BOARD_BOOT_HEADER_VERSION := 2
BOARD_KERNEL_PAGESIZE := 2048
BOARD_KERNEL_BASE := 0x40000000
BOARD_KERNEL_OFFSET := 0x00080000
BOARD_RAMDISK_OFFSET := 0x03000000
BOARD_KERNEL_TAGS_OFFSET := 0x00000100
BOARD_DTB_OFFSET := 0x04000000
BOARD_MKBOOTIMG_ARGS := --header_version $(BOARD_BOOT_HEADER_VERSION)
BOARD_MKBOOTIMG_ARGS += --kernel_offset $(BOARD_KERNEL_OFFSET)
BOARD_MKBOOTIMG_ARGS += --ramdisk_offset $(BOARD_RAMDISK_OFFSET)
BOARD_MKBOOTIMG_ARGS += --tags_offset $(BOARD_KERNEL_TAGS_OFFSET)
BOARD_MKBOOTIMG_ARGS += --dtb_offset $(BOARD_DTB_OFFSET)

# Keep the header identical to the stock boot/recovery images (os_version and cmdline).
# The bootloader ignores extra_cmdline. The build appends buildvariant=eng itself, so it must not
# be listed here. The first test image had different header values plus a duplicated
# buildvariant=eng and dropped the SoC into FEL mode (cause never confirmed).
BOARD_KERNEL_CMDLINE := firmware_class.path=/vendor/etc/firmware selinux=1 androidboot.selinux=enforcing androidboot.dtbo_idx=0,1,2
BOARD_MKBOOTIMG_ARGS += --os_version 10.0.0 --os_patch_level 2020-11

# Partitions (not A/B). Logical partitions live in `super`.
BOARD_FLASH_BLOCK_SIZE := 131072
BOARD_BOOTIMAGE_PARTITION_SIZE := 67108864
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 33554432
BOARD_DTBOIMG_PARTITION_SIZE := 2097152

BOARD_SUPER_PARTITION_SIZE := 2147483648
BOARD_SUPER_PARTITION_GROUPS := ceres_dynamic_partitions
BOARD_CERES_DYNAMIC_PARTITIONS_PARTITION_LIST := system vendor product
BOARD_CERES_DYNAMIC_PARTITIONS_SIZE := 2143289344
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := ext4
TARGET_COPY_OUT_VENDOR := vendor
TARGET_COPY_OUT_PRODUCT := product
BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := f2fs
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true

# Recovery
BOARD_USES_RECOVERY_AS_BOOT := false
BOARD_BUILD_SYSTEM_ROOT_IMAGE := false
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery.fstab
TARGET_RECOVERY_PIXEL_FORMAT := BGRA_8888
TARGET_USES_LOGD := false
# The recovery partition is only 32 MiB; an LZMA ramdisk keeps the image at ~31.6 MB.
BOARD_RAMDISK_USE_LZMA := true

# TWRP
TW_THEME := landscape_hdpi
TW_DEFAULT_LANGUAGE := en
RECOVERY_SDCARD_ON_DATA := true
TW_NO_SCREEN_TIMEOUT := true
TW_USE_TOOLBOX := true
TW_INCLUDE_FASTBOOTD := true
TW_EXCLUDE_APEX := true
TW_EXCLUDE_TWRPAPP := true
TW_EXCLUDE_DEFAULT_USB_INIT := false
# /data is not encrypted on this device
TW_INCLUDE_CRYPTO := false
TW_HAS_DOWNLOAD_MODE := false
# TWRP's default sys.usb.config=mtp,adb has no configfs rule on this device and leaves the UDC
# unbound (no USB at all). Without MTP the gadget comes up as plain adb.
TW_EXCLUDE_MTP := true

# Touch panel orientation for the default (portrait) mounting. The frame can also be mounted in
# landscape: ceres_early.sh / ceres_autorotate.sh override these at runtime through
# persist.twrp.touch_swap / touch_flip_x / touch_flip_y (requires patches/0001).
RECOVERY_TOUCHSCREEN_FLIP_X := true
RECOVERY_TOUCHSCREEN_FLIP_Y := true

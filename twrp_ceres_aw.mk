#
# Copyright (C) 2026 JD Byrnes (@realJoshByrnes)
#
# SPDX-License-Identifier: Apache-2.0
#

# Inherit from the AOSP base and the TWRP common config
$(call inherit-product, $(SRC_TARGET_DIR)/product/aosp_arm.mk)
$(call inherit-product, vendor/twrp/config/common.mk)

# Device identifiers
PRODUCT_DEVICE := ceres_aw
PRODUCT_NAME := twrp_ceres_aw
PRODUCT_BRAND := Anko
PRODUCT_MODEL := EB501322
PRODUCT_MANUFACTURER := Allwinner
PRODUCT_RELEASE_NAME := ceres-aw

PRODUCT_USE_DYNAMIC_PARTITIONS := true

# adbd in recovery: no authorisation prompt (there is no way to confirm one without touch
# working). This matches the stock firmware, which also runs a root adbd without authorisation.
PRODUCT_DEFAULT_PROPERTY_OVERRIDES += ro.adb.secure=0

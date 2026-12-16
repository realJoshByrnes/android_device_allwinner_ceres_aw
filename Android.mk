#
# Copyright (C) 2026 JD Byrnes (@realJoshByrnes)
#
# SPDX-License-Identifier: Apache-2.0
#

LOCAL_PATH := $(call my-dir)

ifeq ($(TARGET_DEVICE),ceres_aw)
include $(call all-makefiles-under,$(LOCAL_PATH))
endif

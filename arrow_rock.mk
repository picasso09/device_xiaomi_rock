#
# Copyright (C) 2024 Android Open Source Project
#
# SPDX-License-Identifier: Apache-2.0
#

# Inherit from those products. Most specific first.
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)

# Inherit from device makefile
$(call inherit-product, device/xiaomi/rock/device.mk)

# Inherit some common ArrowOS stuff
$(call inherit-product, vendor/arrow/config/common.mk)

# Bootanimation Res
TARGET_BOOT_ANIMATION_RES := 1080

# ARROW flags
TARGET_SUPPORTS_QUICK_TAP := true
TARGET_FACE_UNLOCK_SUPPORTED := true
TARGET_INCLUDE_PIXEL_CHARGER := true

DEVICE_MAINTAINER := Asmodeus7999
DEVICE_MAINTAINER_LINK := t.me/Asmodeus7999

# Blur
TARGET_SUPPORTS_BLUR := true

# Dolby
TARGET_USE_DOLBY := true


# Device identifier. This must come after all inclusions
PRODUCT_DEVICE := rock
PRODUCT_NAME := arrow_rock
PRODUCT_BRAND := Redmi
PRODUCT_MODEL := 22071219AI
PRODUCT_MANUFACTURER := Xiaomi

BUILD_HOSTNAME := Asmodeus7999
BUILD_FINGERPRINT := Redmi/rock/rock:13/TP1A.220624.014/V14.0.9.0.TLUMIXM:user/release-keys
PRODUCT_BUILD_PROP_OVERRIDES += \
    PRIVATE_BUILD_DESC="rock-user 13 TP1A.220624.014 V14.0.9.0.TLUMIXM release-keys"

PRODUCT_GMS_CLIENTID_BASE := android-xiaomi

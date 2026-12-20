echo -e "\033[1;33mCloning Dependencies\033[0m"

# A stale $TOP / $ANDROID_BUILD_TOP from a previously sourced tree (e.g.
# switching between infinity and infinity17 in the same shell) makes
# envsetup's gettop() and the _AOSP_ROOT fallback below resolve to the
# wrong tree. Drop both so this script's tree root is detected from its own
# location and the next envsetup re-detects $TOP cleanly.
unset TOP ANDROID_BUILD_TOP

# Always resolve paths relative to the AOSP root, not wherever the shell is.
# $ANDROID_BUILD_TOP is set by envsetup.sh; fall back to the script's own location
# (device/xiaomi/rock) going up 3 levels if the var isn't set yet.
_AOSP_ROOT="${ANDROID_BUILD_TOP:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)}"
PATCHES_DIR="$_AOSP_ROOT/device/xiaomi/rock/patches"

clone_if_missing() {
    local url="$1"
    local branch="$2"
    local rel_path="$3"
    local dest="$_AOSP_ROOT/$rel_path"

    if [ ! -d "$dest" ]; then
        git clone "$url" -b "$branch" "$dest"
    fi
}

replace_if_foreign() {
    local rel_path="$1"
    local expected_pattern="$2"
    local dest="$_AOSP_ROOT/$rel_path"

    if [ -d "$dest" ]; then
        case "$(git -C "$dest" remote get-url origin 2>/dev/null)" in
            *"$expected_pattern"*) ;;
            *) rm -rf "$dest" ;;
        esac
    fi
}

# Kernel
clone_if_missing https://github.com/Asmodeus7999/kernel_xiaomi_rock 6.12 kernel/xiaomi/rock

# Vendor
clone_if_missing https://github.com/Asmodeus7999/proprietary_vendor_xiaomi_rock lineage-23.2 vendor/xiaomi/rock

# MiuiCamera
clone_if_missing https://github.com/Asmodeus7999/vendor_xiaomi_camera-rock lineage-23.2 vendor/xiaomi/camera
# Widevine blobs need protobuf 3.9.1 compat. Infinity excludes the original from bp scanning,
# so ship a copy inside the vendor tree (safe to run repeatedly)
if [ -d "$_AOSP_ROOT/prebuilts/misc/protobuf_vendorcompat" ] && [ ! -d "$_AOSP_ROOT/vendor/xiaomi/rock/protobuf_vendorcompat" ]; then
    cp -r "$_AOSP_ROOT/prebuilts/misc/protobuf_vendorcompat" "$_AOSP_ROOT/vendor/xiaomi/rock/protobuf_vendorcompat"
fi

# Hardware
replace_if_foreign hardware/mediatek "picasso09/android_hardware_mediatek"
clone_if_missing https://github.com/picasso09/android_hardware_mediatek lineage-23.2 hardware/mediatek
clone_if_missing https://github.com/LineageOS/android_hardware_xiaomi lineage-23.2 hardware/xiaomi
replace_if_foreign hardware/lineage/compat "Asmodeus7999/android_hardware_lineage_compat"
clone_if_missing https://github.com/Asmodeus7999/android_hardware_lineage_compat lineage-23.2 hardware/lineage/compat

# Sepolicy
clone_if_missing https://github.com/LineageOS/android_device_mediatek_sepolicy_vndr lineage-23.2 device/mediatek/sepolicy_vndr

# CellBroadcastService (Lineage fork, paired with CellBroadcastReceiver apps fork)
replace_if_foreign packages/modules/CellBroadcastService "LineageOS/android_packages_modules_CellBroadcastService"
clone_if_missing https://github.com/LineageOS/android_packages_modules_CellBroadcastService.git lineage-23.2 packages/modules/CellBroadcastService


# Common IMS
clone_if_missing https://github.com/MillenniumOSS/android_vendor_mediatek_ims.git sixteen-qpr2 vendor/mediatek/ims

# Lunaris Dolby
clone_if_missing https://github.com/Pong-Development/hardware_dolby.git 16 hardware/dolby

# Apply patches
echo -e "\033[1;33mApplying patches\033[0m"

apply_patch() {
    local repo_rel="$1"          # e.g. frameworks/av  (relative to AOSP root)
    local patch="$2"             # absolute path to .patch file
    local repo="$_AOSP_ROOT/$repo_rel"

    if [ ! -d "$repo" ]; then
        echo -e "  \033[31mMissing repo:\033[0m $repo_rel — skipping $(basename "$patch")"
        return
    fi
    if [ ! -f "$patch" ]; then
        echo -e "  \033[31mMissing patch file:\033[0m $patch"
        return
    fi

    # --check with --reverse tells us if the patch is already applied
    if git -C "$repo" apply --check --reverse "$patch" &>/dev/null; then
        echo -e "  \033[33mAlready applied:\033[0m $(basename "$patch")"
        return
    fi

    if git -C "$repo" apply --check "$patch" &>/dev/null; then
        git -C "$repo" apply "$patch"
        echo -e "  \033[32mApplied:\033[0m $(basename "$patch")"
    else
        echo -e "  \033[31mFailed (conflicts?):\033[0m $(basename "$patch")"
        git -C "$repo" apply "$patch" 2>&1 | sed 's/^/    /'
    fi
}

apply_patch frameworks/av \
    "$PATCHES_DIR/0001-APM-Remove-A2DP-audio-ports-from-the-primary-HAL.patch"

apply_patch frameworks/av \
    "$PATCHES_DIR/0007-Enable-Bluetooth-Variable-Latency-In-AudioFlinger.patch"

apply_patch packages/modules/Bluetooth \
    "$PATCHES_DIR/0002-Don-t-abort-when-failing-to-get-real-time-priority.patch"

apply_patch packages/modules/Bluetooth \
    "$PATCHES_DIR/0005-Connect-Audio-Profiles-on-ACL-Up.patch"

apply_patch packages/modules/Bluetooth \
    "$PATCHES_DIR/0006-Force-SBC-And-Low-Latency-For-Game-Audio.patch"

apply_patch hardware/interfaces \
    "$PATCHES_DIR/0008-Allow-Low-Latency-Mode-For-Software-A2DP-Sessions.patch"

apply_patch vendor/infinity \
    "$PATCHES_DIR/0003-Strip-arm64-generated-kernel-headers.patch"

apply_patch frameworks/opt/telephony \
    "$PATCHES_DIR/0004-Fix-UICC-apps-toggle-for-MTK-RIL.patch"

unset _AOSP_ROOT PATCHES_DIR
unset -f clone_if_missing replace_if_foreign apply_patch

echo -e "\033[32mDone go cook\033[0m"

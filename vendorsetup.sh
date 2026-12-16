echo -e "\033[1;33mCloning Dependencies\033[0m"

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

# Kernel
clone_if_missing https://github.com/Asmodeus7999/kernel_xiaomi_rock 6.12 kernel/xiaomi/rock

# Vendor
clone_if_missing https://github.com/Asmodeus7999/proprietary_vendor_xiaomi_rock lineage-24.0 vendor/xiaomi/rock
# Widevine blobs need protobuf 3.9.1 compat. Infinity excludes the original from bp scanning,
# so ship a copy inside the vendor tree (safe to run repeatedly)
if [ -d "$_AOSP_ROOT/prebuilts/misc/protobuf_vendorcompat" ] && [ ! -d "$_AOSP_ROOT/vendor/xiaomi/rock/protobuf_vendorcompat" ]; then
    cp -r "$_AOSP_ROOT/prebuilts/misc/protobuf_vendorcompat" "$_AOSP_ROOT/vendor/xiaomi/rock/protobuf_vendorcompat"
fi

# Hardware
if [ -d "$_AOSP_ROOT/hardware/mediatek" ]; then
    case "$(git -C "$_AOSP_ROOT/hardware/mediatek" remote get-url origin 2>/dev/null)" in
        *LineageOS/android_hardware_mediatek*) ;;
        *) rm -rf "$_AOSP_ROOT/hardware/mediatek" ;;
    esac
fi
clone_if_missing https://github.com/LineageOS/android_hardware_mediatek lineage-24.0 hardware/mediatek
clone_if_missing https://github.com/LineageOS/android_hardware_xiaomi lineage-24.0 hardware/xiaomi

# Sepolicy
clone_if_missing https://github.com/LineageOS/android_device_mediatek_sepolicy_vndr lineage-24.0 device/mediatek/sepolicy_vndr

# Common IMS
clone_if_missing https://github.com/MillenniumOSS/android_vendor_mediatek_ims.git seventeen vendor/mediatek/ims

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

apply_patch packages/modules/Bluetooth \
    "$PATCHES_DIR/0002-Don-t-abort-when-failing-to-get-real-time-priority.patch"

# Pick libcrypto-v32 compat commit onto ROM's hardware/lineage/compat
if [ -d "$_AOSP_ROOT/hardware/lineage/compat" ]; then
    if grep -q '"libcrypto-v32"' "$_AOSP_ROOT/hardware/lineage/compat/Android.bp" 2>/dev/null; then
        echo -e "  \033[33mAlready applied:\033[0m compat: add older libcrypto v32"
    elif git -C "$_AOSP_ROOT/hardware/lineage/compat" fetch \
            https://github.com/picasso09/android_hardware_lineage_compat \
            b8c05f8784c1c3dc0f5e41acb4ee503fb64e2656 && \
         git -C "$_AOSP_ROOT/hardware/lineage/compat" cherry-pick FETCH_HEAD; then
        echo -e "  \033[32mPicked:\033[0m compat: add older libcrypto v32"
    else
        echo -e "  \033[31mFailed to pick:\033[0m compat: add older libcrypto v32 (resolve conflicts or run: git -C hardware/lineage/compat cherry-pick --abort)"
    fi
else
    echo -e "  \033[31mMissing repo:\033[0m hardware/lineage/compat — skipping libcrypto-v32 pick"
fi

unset _AOSP_ROOT PATCHES_DIR
unset -f clone_if_missing apply_patch

echo -e "\033[32mDone go cook\033[0m"

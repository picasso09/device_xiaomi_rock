echo -e "\033[1;33mCloning Dependencies\033[0m"

# Kernel
[ -d kernel/xiaomi/rock ] || git clone https://github.com/Asmodeus7999/kernel_xiaomi_rock -b 6.12 kernel/xiaomi/rock

# Vendor
[ -d vendor/xiaomi/rock ] || git clone https://github.com/picasso09/proprietary_vendor_xiaomi_rock -b thirteen vendor/xiaomi/rock

# Hardware
[ -d hardware/mediatek ] || git clone https://github.com/LineageOS/android_hardware_mediatek -b lineage-20 hardware/mediatek
[ -d hardware/xiaomi ] || git clone https://github.com/LineageOS/android_hardware_xiaomi -b lineage-20 hardware/xiaomi
[ -d vendor/xiaomi/camera ] || git clone https://github.com/picasso09/vendor_xiaomi_camera-rock -b thirteen vendor/xiaomi/camera

# Sepolicy
[ -d device/mediatek/sepolicy_vndr ] || git clone https://github.com/LineageOS/android_device_mediatek_sepolicy_vndr -b lineage-20 device/mediatek/sepolicy_vndr

# Fix libc++fs missing vendor_available for hardware/xiaomi/vibrator/effect
if [ -f external/libcxx/Android.bp ] && ! grep -A5 'name: "libc++fs"' external/libcxx/Android.bp | grep -q 'vendor_available: true'; then
    python3 -c '
p = "external/libcxx/Android.bp"
s = open(p).read()
t = "    name: \"libc++fs\",\n"
r = "    name: \"libc++fs\",\n    vendor_available: true,\n"
if t in s and r not in s:
    open(p, "w").write(s.replace(t, r, 1))
'
fi

# Fix libmegface conflict between hardware/xiaomi/megvii and packages/apps/ParanoidSense
if [ -f hardware/xiaomi/megvii/Android.bp ]; then
    mv hardware/xiaomi/megvii/Android.bp hardware/xiaomi/megvii/Android.bp.disabled
fi

# Strip arm64 usr/include/asm, linux/signal.h, and asm-generic/signal-defs.h from generated_kernel_includes so 32-bit arm targets use bionic headers
if [ -f vendor/arrow/build/soong/Android.bp ] && ! grep -q 'asm-generic/signal-defs.h' vendor/arrow/build/soong/Android.bp; then
    python3 -c '
p = "vendor/arrow/build/soong/Android.bp"
s = open(p).read()
t = "headers_install\","
r = "headers_install && rm -rf $(KERNEL_BUILD_OUT_PREFIX)$(genDir)/usr/include/asm $(KERNEL_BUILD_OUT_PREFIX)$(genDir)/usr/include/linux/signal.h $(KERNEL_BUILD_OUT_PREFIX)$(genDir)/usr/include/asm-generic/signal-defs.h\","
t2 = "usr/include/asm\","
r2 = "usr/include/asm $(KERNEL_BUILD_OUT_PREFIX)$(genDir)/usr/include/linux/signal.h $(KERNEL_BUILD_OUT_PREFIX)$(genDir)/usr/include/asm-generic/signal-defs.h\","
t3 = "usr/include/linux/signal.h\","
r3 = "usr/include/linux/signal.h $(KERNEL_BUILD_OUT_PREFIX)$(genDir)/usr/include/asm-generic/signal-defs.h\","
if t in s:
    open(p, "w").write(s.replace(t, r, 1))
elif t2 in s:
    open(p, "w").write(s.replace(t2, r2, 1))
elif t3 in s:
    open(p, "w").write(s.replace(t3, r3, 1))
'
fi

# Remove duplicate libmpbase.so file_contexts entry from vendor/xiaomi/camera (already in sepolicy_vndr)
if [ -f vendor/xiaomi/camera/sepolicy/vendor/file_contexts ] && grep -q 'libmpbase\\.so' vendor/xiaomi/camera/sepolicy/vendor/file_contexts; then
    sed -i '/libmpbase\\\.so/d' vendor/xiaomi/camera/sepolicy/vendor/file_contexts
fi

# Deduplicate hwservice_contexts across rock sepolicy and device/mediatek/sepolicy_vndr
if [ -f device/xiaomi/rock/sepolicy/vendor/hwservice_contexts ] && [ -f device/mediatek/sepolicy_vndr/basic/non_plat/hwservice_contexts ]; then
    python3 -c '
rock_p = "device/xiaomi/rock/sepolicy/vendor/hwservice_contexts"
basic_p = "device/mediatek/sepolicy_vndr/basic/non_plat/hwservice_contexts"
bsp_p = "device/mediatek/sepolicy_vndr/bsp/non_plat/hwservice_contexts"
seen = {l.strip().split()[0] for l in open(rock_p) if l.strip() and not l.strip().startswith("#")}
for path in (basic_p, bsp_p):
    try:
        lines = open(path).readlines()
    except FileNotFoundError:
        continue
    out = []
    changed = False
    for l in lines:
        st = l.strip()
        if st and not st.startswith("#"):
            k = st.split()[0]
            if k in seen:
                changed = True
                continue
            seen.add(k)
        out.append(l)
    if changed:
        open(path, "w").writelines(out)
'
fi

# Remove SimpleCalendar/SimpleGallery bloatware from Arrow packages (GalleryGo replaces SimpleGallery)
if [ -f vendor/arrow/config/packages.mk ] && grep -q 'SimpleCalendar' vendor/arrow/config/packages.mk; then
    sed -i '/SimpleCalendar/d; /SimpleGallery/d' vendor/arrow/config/packages.mk
fi

# Remove duplicate Dolby DMS hwservice label from sepolicy_vndr (lunaris/dolby owns hal_dms_hwservice)
if [ -f device/mediatek/sepolicy_vndr/basic/non_plat/hwservice_contexts ] && grep -q 'vendor\.dolby\.hardware\.dms::IDms.*dms_hwservice' device/mediatek/sepolicy_vndr/basic/non_plat/hwservice_contexts; then
    sed -i '/vendor\.dolby\.hardware\.dms::IDms/d' device/mediatek/sepolicy_vndr/basic/non_plat/hwservice_contexts
fi

# Apply rock patches (backported from Infinity-X for A13)
PATCHES_DIR="$(pwd)/device/xiaomi/rock/patches"
apply_patch() {
    local repo_rel="$1"
    local patch="$2"
    local repo="$(pwd)/$repo_rel"
    if [ ! -d "$repo" ]; then
        echo -e "  \033[31mMissing repo:\033[0m $repo_rel — skipping $(basename "$patch")"
        return
    fi
    if [ ! -f "$patch" ]; then
        echo -e "  \033[31mMissing patch file:\033[0m $patch"
        return
    fi
    if git -C "$repo" apply --check --reverse "$patch" &>/dev/null; then
        echo -e "  \033[33mAlready applied:\033[0m $(basename "$patch")"
    elif git -C "$repo" apply --check "$patch" &>/dev/null; then
        git -C "$repo" apply "$patch"
        echo -e "  \033[32mApplied:\033[0m $(basename "$patch")"
    else
        echo -e "  \033[31mFailed (conflicts?):\033[0m $(basename "$patch")"
        git -C "$repo" apply "$patch" 2>&1 | sed 's/^/    /'
    fi
}
apply_patch frameworks/opt/telephony "$PATCHES_DIR/0001-Fix-UICC-apps-toggle-for-MTK-RIL.patch"

echo -e "\033[32mDone go cook\033[0m"

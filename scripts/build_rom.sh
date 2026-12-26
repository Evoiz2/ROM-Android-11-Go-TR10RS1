#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="$ROOT_DIR/work/rom"
KERNEL_OUT="${KERNEL_OUT:-$ROOT_DIR/out/kernel_out}"
OVERLAY_OUT="${OVERLAY_OUT:-$ROOT_DIR/out/overlay_out}"
RELEASE_DIR="$ROOT_DIR/out/ROM_ANDROID_11_GO_TR10RS1"

# Base: Pure AOSP Android-x86 11 (r-x86) native 32-bit x86 (zygote32 only, zero lib64/Bliss bloat)
ISO_URL="${ISO_URL:-https://archive.org/download/androidx86-11-isos/Android%2011%20x86%20%28Userdebug%29.iso}"
HOUDINI11_URL="${HOUDINI11_URL:-https://github.com/supremegamers/vendor_intel_proprietary_houdini/archive/81f2a51ef539a35aead396ab7fce2adf89f46e88.zip}"
BASE_ZIP_URL="${BASE_ZIP_URL:-https://github.com/PotatoCharge/ROM-Android-6.0-TR10RS1/releases/download/v1.1/ROM.ANDROID.6.0.TR10RS1.zip}"
WEBVIEW_URL="${WEBVIEW_URL:-https://github.com/JonaNorman/WebViewPackage/releases/download/google/122.0.6261.64_min26_x86.apk}"
AURORA_URL="${AURORA_URL:-https://f-droid.org/repo/com.aurora.store_77.apk}"
VIA_URL="${VIA_URL:-https://res.viayoo.com/v1/via-release.apk}"
VIA_FALLBACK_URL="${VIA_FALLBACK_URL:-https://web.archive.org/web/2026id_/https://res.viayoo.com/v1/via-release.apk}"
NEWPIPE_URL="${NEWPIPE_URL:-https://github.com/TeamNewPipe/NewPipe/releases/download/v0.29.3/NewPipe_v0.29.3.apk}"
SIMPLEKB_URL="${SIMPLEKB_URL:-https://f-droid.org/repo/rkr.simplekeyboard.inputmethod_150.apk}"
MICROG_GMS_URL="${MICROG_GMS_URL:-https://github.com/microg/GmsCore/releases/download/v0.3.18.252432/com.google.android.gms-252432036.apk}"
MICROG_COMPANION_URL="${MICROG_COMPANION_URL:-https://github.com/microg/GmsCore/releases/download/v0.3.18.252432/com.android.vending-84022636.apk}"
MICROG_GSF_URL="${MICROG_GSF_URL:-https://github.com/microg/GsfProxy/releases/download/v0.1.0/GsfProxy.apk}"
BAKSMALI_URL="${BAKSMALI_URL:-https://github.com/baksmali/smali/releases/download/3.0.10/baksmali-3.0.10-fat-release.jar}"
SMALI_URL="${SMALI_URL:-https://github.com/baksmali/smali/releases/download/3.0.10/smali-3.0.10-fat-release.jar}"

cleanup() {
  if mountpoint -q "$WORK_DIR/mnt_sys" 2>/dev/null; then
    sudo umount "$WORK_DIR/mnt_sys" || true
  fi
}
trap cleanup EXIT

rm -rf "$WORK_DIR" "$RELEASE_DIR"
mkdir -p "$WORK_DIR/iso" "$WORK_DIR/mnt_sys" "$WORK_DIR/sys_stage" "$RELEASE_DIR"

echo "[1/7] Checking kernel & overlay artifacts..."
test -s "$KERNEL_OUT/bzImage"
test -s "$KERNEL_OUT/acpi_override.cpio"
test -s "$OVERLAY_OUT/TR10RS1GoFrameworkOverlay.apk"
test -s "$OVERLAY_OUT/TR10RS1SystemUIOverlay.apk"
test -s "$OVERLAY_OUT/TR10RS1SettingsOverlay.apk"
test -s "$OVERLAY_OUT/TR10RS1LauncherOverlay.apk"

echo "[2/7] Downloading Android-x86 11 (r-x86 32-bit), Houdini 11, Google WebView 122 x86, TR10RS1 base & FOSS apps..."
DL_DIR="${DL_DIR:-$ROOT_DIR/work/downloads}"
mkdir -p "$DL_DIR"
if [ ! -s "$DL_DIR/android11-x86-userdebug.iso" ]; then
  if command -v aria2c >/dev/null 2>&1; then
    aria2c -x 16 -s 16 -k 1M --file-allocation=none --max-tries=5 --retry-wait=5 \
      -U "Mozilla/5.0" -d "$DL_DIR" -o "android11-x86-userdebug.iso" "$ISO_URL" \
      || curl -fL --retry 5 --retry-delay 5 --retry-all-errors -A "Mozilla/5.0" -o "$DL_DIR/android11-x86-userdebug.iso" "$ISO_URL"
  else
    curl -fL --retry 5 --retry-delay 5 --retry-all-errors -A "Mozilla/5.0" -o "$DL_DIR/android11-x86-userdebug.iso" "$ISO_URL"
  fi
fi
if [ ! -s "$DL_DIR/houdini11.zip" ]; then
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors -o "$DL_DIR/houdini11.zip" "$HOUDINI11_URL"
  unzip -tq "$DL_DIR/houdini11.zip" >/dev/null
fi
if [ ! -s "$DL_DIR/base60.zip" ]; then
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors -o "$DL_DIR/base60.zip" "$BASE_ZIP_URL"
fi
if [ ! -s "$DL_DIR/GoogleWebView_x86.apk" ]; then
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors -o "$DL_DIR/GoogleWebView_x86.apk" "$WEBVIEW_URL"
  unzip -tq "$DL_DIR/GoogleWebView_x86.apk" >/dev/null
fi
if [ ! -s "$DL_DIR/AuroraStore.apk" ]; then
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors -o "$DL_DIR/AuroraStore.apk" "$AURORA_URL"
fi
if [ ! -s "$DL_DIR/ViaBrowser.apk" ]; then
  curl -fL --retry 3 --retry-delay 3 --retry-all-errors --connect-timeout 15 --max-time 60 -A "Mozilla/5.0" -o "$DL_DIR/ViaBrowser.apk" "$VIA_URL" \
    || curl -fL --retry 5 --retry-delay 5 --retry-all-errors --connect-timeout 20 --max-time 180 -A "Mozilla/5.0" -o "$DL_DIR/ViaBrowser.apk" "$VIA_FALLBACK_URL"
  unzip -tq "$DL_DIR/ViaBrowser.apk" >/dev/null
fi
if [ ! -s "$DL_DIR/NewPipe.apk" ]; then
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors -o "$DL_DIR/NewPipe.apk" "$NEWPIPE_URL"
fi
if [ ! -s "$DL_DIR/SimpleKeyboard.apk" ]; then
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors -o "$DL_DIR/SimpleKeyboard.apk" "$SIMPLEKB_URL"
  unzip -tq "$DL_DIR/SimpleKeyboard.apk" >/dev/null
fi
if [ ! -s "$DL_DIR/GmsCore.apk" ]; then
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors -o "$DL_DIR/GmsCore.apk" "$MICROG_GMS_URL"
fi
if [ ! -s "$DL_DIR/Phonesky.apk" ]; then
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors -o "$DL_DIR/Phonesky.apk" "$MICROG_COMPANION_URL"
fi
if [ ! -s "$DL_DIR/GsfProxy.apk" ]; then
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors -o "$DL_DIR/GsfProxy.apk" "$MICROG_GSF_URL"
fi
if [ ! -s "$DL_DIR/baksmali.jar" ]; then
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors -o "$DL_DIR/baksmali.jar" "$BAKSMALI_URL"
fi
if [ ! -s "$DL_DIR/smali.jar" ]; then
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors -o "$DL_DIR/smali.jar" "$SMALI_URL"
fi

echo "[3/7] Extracting Android-x86 11 (x86 32-bit) initrd.img & system image..."
7z l "$DL_DIR/android11-x86-userdebug.iso" | grep -E "initrd|system|ramdisk" || true
7z x -y -o"$WORK_DIR/iso" "$DL_DIR/android11-x86-userdebug.iso" initrd.img system.sfs system.efs system.img >/dev/null 2>&1 || true
test -s "$WORK_DIR/iso/initrd.img" || { echo "Error: initrd.img missing from ISO" >&2; exit 1; }

ROOTFS_MODE="dir"
if [ -s "$WORK_DIR/iso/system.sfs" ]; then
  echo "Unpacking system.sfs..."
  sudo unsquashfs -d "$WORK_DIR/sfs" "$WORK_DIR/iso/system.sfs" >/dev/null
  if sudo test -s "$WORK_DIR/sfs/system.img"; then
    sudo mv "$WORK_DIR/sfs/system.img" "$WORK_DIR/system_raw.img"
    sudo rm -rf "$WORK_DIR/sfs"
    ROOTFS_MODE="ext4"
  else
    ROOTFS_MODE="dir"
    ROOTFS="$WORK_DIR/sfs"
  fi
elif [ -s "$WORK_DIR/iso/system.img" ]; then
  mv "$WORK_DIR/iso/system.img" "$WORK_DIR/system_raw.img"
  ROOTFS_MODE="ext4"
else
  echo "Error: Neither system.sfs nor system.img found inside Android-x86 11 ISO!" >&2
  ls -la "$WORK_DIR/iso" >&2
  exit 1
fi
rm -f "$WORK_DIR/iso/system.sfs" "$WORK_DIR/iso/system.efs"

if [ "$ROOTFS_MODE" = "ext4" ]; then
  # Expand ext4 loop image by +512 MiB so injecting Houdini 11 + WebView 122 + apps + firmware never hits ENOSPC
  sudo chmod 0666 "$WORK_DIR/system_raw.img"
  sudo e2fsck -fy "$WORK_DIR/system_raw.img" || true
  sudo truncate -s +512M "$WORK_DIR/system_raw.img"
  sudo resize2fs "$WORK_DIR/system_raw.img"
  sudo mount -o loop,rw "$WORK_DIR/system_raw.img" "$WORK_DIR/mnt_sys"
  ROOTFS="$WORK_DIR/mnt_sys"
fi

echo "=== RootFS top-level layout (ROOTFS_MODE=$ROOTFS_MODE) ==="
sudo ls -la "$ROOTFS" | head -n 45

echo "[4/7] Extracting TR10RS1 esp.img, fastboot.img, recovery.img, config.img..."
unzip -q -j "$DL_DIR/base60.zip" \
  "ROM ANDROID 6.0 TR10RS1 SINGAPPS/esp.img" \
  "ROM ANDROID 6.0 TR10RS1 SINGAPPS/fastboot.img" \
  "ROM ANDROID 6.0 TR10RS1 SINGAPPS/recovery.img" \
  "ROM ANDROID 6.0 TR10RS1 SINGAPPS/config.img" \
  -d "$RELEASE_DIR"
rm -f "$DL_DIR/base60.zip"

echo "[5/7] Customizing Android-x86 11 Go (32-bit x86) System-as-Root for TR10RS1..."
SYS_PREFIX="$ROOTFS/system"
if ! sudo test -f "$SYS_PREFIX/build.prop" && sudo test -f "$ROOTFS/build.prop"; then
  SYS_PREFIX="$ROOTFS"
fi
sudo test -f "$SYS_PREFIX/build.prop" || { echo "Error: build.prop not found in Android 11 rootfs" >&2; exit 1; }

# Resolve real vendor / product / system_ext directories inside System-as-Root
resolve_part() {
  local name="$1"
  if sudo test -d "$SYS_PREFIX/$name" && ! sudo test -L "$SYS_PREFIX/$name"; then
    echo "$SYS_PREFIX/$name"
  elif sudo test -d "$ROOTFS/$name" && ! sudo test -L "$ROOTFS/$name"; then
    echo "$ROOTFS/$name"
  else
    sudo mkdir -p "$SYS_PREFIX/$name"
    echo "$SYS_PREFIX/$name"
  fi
}
VENDOR_PREFIX="$(resolve_part vendor)"
PRODUCT_PREFIX="$(resolve_part product)"
SYSEXT_PREFIX="$(resolve_part system_ext)"
echo "SYS_PREFIX=$SYS_PREFIX"
echo "VENDOR_PREFIX=$VENDOR_PREFIX"
echo "PRODUCT_PREFIX=$PRODUCT_PREFIX"
echo "SYSEXT_PREFIX=$SYSEXT_PREFIX"

# Log preinstalled base build.prop ABI, DRI drivers, Launchers, and WebView for full build transparency
echo "=== Base ISO ABI / DRI / Launchers / WebView ==="
sudo grep -E "ro\.product\.cpu\.|ro\.build\.fingerprint|ro\.treble|ro\.zygote|native\.bridge" "$SYS_PREFIX/build.prop" "$VENDOR_PREFIX/build.prop" 2>/dev/null || true
sudo ls -la "$VENDOR_PREFIX/lib/dri" "$SYS_PREFIX/lib/dri" 2>/dev/null || true
sudo find "$ROOTFS" -maxdepth 4 \( -iname "*webview*" -o -iname "*launcher*" -o -iname "*taskbar*" \) 2>/dev/null || true

# Debloat heavy/unwanted system apps across system, product, and system_ext
while IFS= read -r line; do
  pkg="$(printf '%s' "$line" | sed 's/#.*//' | xargs)"
  [ -z "$pkg" ] && continue
  for pfx in "$SYS_PREFIX" "$PRODUCT_PREFIX" "$SYSEXT_PREFIX" "$VENDOR_PREFIX"; do
    sudo rm -rf "$pfx/app/$pkg" "$pfx/priv-app/$pkg"
  done
done < "$ROOT_DIR/system_mods/debloat_list.txt"

# Guaranteed removal by EXACT AndroidManifest <manifest package="..."> attribute across all partitions.
# Uses binary AXML parsing (zero substring false positives!).
# Keep com.android.launcher3 (AOSP Launcher3QuickStep) as Android 11 Recents provider if present,
# while Rootless Launcher3 Go stays the default Home launcher!
sudo python3 - "$SYS_PREFIX" "$PRODUCT_PREFIX" "$SYSEXT_PREFIX" <<'PY'
import glob, os, shutil, struct, sys, zipfile

prefixes = [p for p in sys.argv[1:] if os.path.isdir(p)]
ban_pkgs = {
    "jackpal.androidterm",
    "com.android.terminal",
    "com.termoneplus",
    "com.android.development",
    "org.zeroxlab.util.tscal",
    "com.android.browser",
    "org.chromium.webview_shell",
    "org.lineageos.jelly",
    "net.sourceforge.opencamera",
    "com.farmerbb.taskbar",
    "com.farmerbb.taskbar.support",
    "cu.axel.smartdock",
    "com.boringdroid.systemui",
    "com.boringdroid.settings",
    "org.blissroms.aboutbliss",
    "org.blissroms.blissify",
    "eu.faircode.email",
    "com.stevesoltys.seedvault",
    "com.googlecode.eyesfree.setorientation",
    "com.reecedunn.espeak",
    "com.android.talkback",
    "com.android.se",
    "com.android.musicfx",
    "com.android.messaging",
    "com.android.ons",
    "com.android.cellbroadcastservice",
    "com.android.cellbroadcastreceiver",
    "com.android.dynsystem",
    "com.android.settings.intelligence",
    "com.android.systemui.plugin.globalactions.wallet",
    "com.android.bookmarkprovider",
    "com.android.inputmethod.latin",
    "com.android.webview",
    "com.google.android.webview",
}

protected_pkgs = {
    "com.android.systemui",
    "com.android.settings",
    "com.android.networkstack",
    "com.android.networkstack.inprocess",
    "com.android.networkstack.permissionconfig",
    "com.android.packageinstaller",
    "com.android.documentsui",
    "com.android.launcher3",
    "amirz.rootless.nexuslauncher",
}

def get_apk_package(apk_path):
    try:
        with zipfile.ZipFile(apk_path) as z:
            if "AndroidManifest.xml" not in z.namelist():
                return None
            data = z.read("AndroidManifest.xml")
    except Exception:
        return None
    if len(data) < 8 or struct.unpack_from("<H", data, 0)[0] != 0x0003:
        return None
    pos = 8
    strings = []
    while pos + 8 <= len(data):
        ctype, hdr_sz, csz = struct.unpack_from("<HHI", data, pos)
        if csz < 8 or pos + csz > len(data):
            break
        if ctype == 0x0001:
            scount, _, flags, str_start, _ = struct.unpack_from("<5I", data, pos + 8)
            is_utf8 = bool(flags & (1 << 8))
            offsets_base = pos + hdr_sz
            strings_base = pos + str_start
            for i in range(scount):
                rel = struct.unpack_from("<I", data, offsets_base + i * 4)[0]
                sp = strings_base + rel
                if is_utf8:
                    b = data[sp]
                    sp += 2 if (b & 0x80) else 1
                    b = data[sp]
                    if b & 0x80:
                        slen = ((b & 0x7F) << 8) | data[sp + 1]
                        sp += 2
                    else:
                        slen = b
                        sp += 1
                    strings.append(data[sp : sp + slen].decode("utf-8", "replace"))
                else:
                    u = struct.unpack_from("<H", data, sp)[0]
                    if u & 0x8000:
                        ulen = ((u & 0x7FFF) << 16) | struct.unpack_from("<H", data, sp + 2)[0]
                        sp += 4
                    else:
                        ulen = u
                        sp += 2
                    strings.append(data[sp : sp + ulen * 2].decode("utf-16le", "replace"))
        elif ctype == 0x0102:
            name_idx = struct.unpack_from("<I", data, pos + 20)[0]
            elem_name = strings[name_idx] if name_idx < len(strings) else ""
            if elem_name == "manifest":
                attr_start, attr_size, attr_count = struct.unpack_from("<HHH", data, pos + 24)
                abase = pos + 16 + attr_start
                for i in range(attr_count):
                    ap = abase + i * attr_size
                    _, aname_idx, araw_idx, _, adata = struct.unpack_from("<5I", data, ap)
                    aname = strings[aname_idx] if aname_idx < len(strings) else ""
                    if aname == "package":
                        if araw_idx < len(strings):
                            return strings[araw_idx]
                        if adata < len(strings):
                            return strings[adata]
                return None
        pos += csz
    return None

for pfx in prefixes:
    for base in ("app", "priv-app"):
        root = os.path.join(pfx, base)
        if not os.path.isdir(root):
            continue
        for entry in sorted(os.listdir(root)):
            full = os.path.join(root, entry)
            apks = [full] if full.endswith(".apk") and os.path.isfile(full) else glob.glob(os.path.join(full, "*.apk"))
            for apk in apks:
                pkg = get_apk_package(apk)
                if not pkg or pkg in protected_pkgs:
                    continue
                if pkg in ban_pkgs:
                    print(f"Debloat exact-pkg: removing {pfx}/{base}/{entry} ({pkg})")
                    if os.path.isdir(full):
                        shutil.rmtree(full)
                    else:
                        os.remove(full)
                    break
PY

# Clean any older WebView/microG/Aurora/Via/NewPipe/Launcher folders before installing our exact versions
for pfx in "$SYS_PREFIX" "$PRODUCT_PREFIX" "$SYSEXT_PREFIX"; do
  sudo rm -rf \
    "$pfx/app/webview" "$pfx/app/WebViewGoogle" "$pfx/app/BromiteWebView" \
    "$pfx/priv-app/GmsCore" "$pfx/priv-app/MicroGGmsCore" "$pfx/priv-app/PrebuiltGmsCore" \
    "$pfx/priv-app/FakeStore" "$pfx/priv-app/Phonesky" "$pfx/priv-app/MicroGFakeStore" \
    "$pfx/priv-app/GsfProxy" "$pfx/priv-app/MicroGGsfProxy" \
    "$pfx/app/AuroraStore" "$pfx/priv-app/AuroraStore" \
    "$pfx/app/ViaBrowser" "$pfx/app/NewPipe" "$pfx/app/Launcher3Go"
done

# Install Google Android System WebView 122 (x86 32-bit), Aurora Store 4.8.5, Via Browser, NewPipe, Simple Keyboard 6.9 & microG (3 modules)
# Single launcher: keep AOSP Launcher3QuickStep (com.android.launcher3) for both Home & Recents (saves ~30-36 MB RAM vs dual launcher)
sudo mkdir -p "$SYS_PREFIX/app/webview" "$SYS_PREFIX/app/AuroraStore" "$SYS_PREFIX/app/ViaBrowser" \
              "$SYS_PREFIX/app/NewPipe" "$SYS_PREFIX/app/SimpleKeyboard" \
              "$SYS_PREFIX/priv-app/GmsCore" "$SYS_PREFIX/priv-app/Phonesky" "$SYS_PREFIX/priv-app/GsfProxy" \
              "$SYS_PREFIX/etc/permissions" "$SYS_PREFIX/etc/sysconfig"
sudo cp "$DL_DIR/GoogleWebView_x86.apk" "$SYS_PREFIX/app/webview/webview.apk"
sudo cp "$DL_DIR/AuroraStore.apk" "$SYS_PREFIX/app/AuroraStore/AuroraStore.apk"
sudo cp "$DL_DIR/ViaBrowser.apk" "$SYS_PREFIX/app/ViaBrowser/ViaBrowser.apk"
sudo cp "$DL_DIR/NewPipe.apk" "$SYS_PREFIX/app/NewPipe/NewPipe.apk"
sudo cp "$DL_DIR/SimpleKeyboard.apk" "$SYS_PREFIX/app/SimpleKeyboard/SimpleKeyboard.apk"
sudo cp "$DL_DIR/GmsCore.apk" "$SYS_PREFIX/priv-app/GmsCore/GmsCore.apk"
sudo cp "$DL_DIR/Phonesky.apk" "$SYS_PREFIX/priv-app/Phonesky/Phonesky.apk"
sudo cp "$DL_DIR/GsfProxy.apk" "$SYS_PREFIX/priv-app/GsfProxy/GsfProxy.apk"
sudo cp "$ROOT_DIR/system_mods/etc/permissions/privapp-permissions-microg.xml" "$SYS_PREFIX/etc/permissions/privapp-permissions-microg.xml"
sudo cp "$ROOT_DIR/system_mods/etc/sysconfig/microg.xml" "$SYS_PREFIX/etc/sysconfig/microg.xml"
sudo chmod 0755 "$SYS_PREFIX/app/webview" "$SYS_PREFIX/app/AuroraStore" "$SYS_PREFIX/app/ViaBrowser" \
                "$SYS_PREFIX/app/NewPipe" "$SYS_PREFIX/app/SimpleKeyboard" \
                "$SYS_PREFIX/priv-app/GmsCore" "$SYS_PREFIX/priv-app/Phonesky" "$SYS_PREFIX/priv-app/GsfProxy"
sudo chmod 0644 "$SYS_PREFIX/app/webview/webview.apk" \
                "$SYS_PREFIX/app/AuroraStore/AuroraStore.apk" \
                "$SYS_PREFIX/app/ViaBrowser/ViaBrowser.apk" \
                "$SYS_PREFIX/app/NewPipe/NewPipe.apk" \
                "$SYS_PREFIX/app/SimpleKeyboard/SimpleKeyboard.apk" \
                "$SYS_PREFIX/priv-app/GmsCore/GmsCore.apk" \
                "$SYS_PREFIX/priv-app/Phonesky/Phonesky.apk" \
                "$SYS_PREFIX/priv-app/GsfProxy/GsfProxy.apk" \
                "$SYS_PREFIX/etc/permissions/privapp-permissions-microg.xml" \
                "$SYS_PREFIX/etc/sysconfig/microg.xml"

# Patch services.jar for native Android 11 microG Signature Spoofing (strictly com.google.android.gms & com.android.vending)
echo "Patching services.jar for microG Signature Spoofing (Android 11 API 30)..."
sudo python3 "$ROOT_DIR/scripts/patch_sigspoof.py" \
  "$SYS_PREFIX/framework/services.jar" \
  "$DL_DIR/baksmali.jar" \
  "$DL_DIR/smali.jar"
# Remove pre-existing unpatched services.{art,odex,vdex} so ART compiles/runs our patched services.jar cleanly
sudo rm -f "$SYS_PREFIX/framework/oat/x86/services."* "$SYS_PREFIX/framework/oat/x86_64/services."*

# Install Intel Houdini 11 (armeabi-v7a 32-bit ONLY — native 32-bit x86 bridge, SSE4.2 compatible)
echo "Installing Intel Houdini 11 (armeabi-v7a 32-bit, SSE4.2 compatible)..."
rm -rf "$WORK_DIR/houdini11_unpacked"
mkdir -p "$WORK_DIR/houdini11_unpacked"
unzip -q "$DL_DIR/houdini11.zip" -d "$WORK_DIR/houdini11_unpacked"
HOUDINI_PREBUILTS="$(find "$WORK_DIR/houdini11_unpacked" -maxdepth 2 -type d -name prebuilts | head -n 1)"
[ -n "$HOUDINI_PREBUILTS" ] && [ -d "$HOUDINI_PREBUILTS" ] || { echo "Error: prebuilts/ missing in houdini11.zip" >&2; exit 1; }

# Remove conflicting libndk_translation, any old/0-byte houdini, & dangling binfmt_misc symlinks
sudo rm -rf \
  "$SYS_PREFIX/bin/arm" "$SYS_PREFIX/bin/arm64" \
  "$SYS_PREFIX/bin/houdini" "$SYS_PREFIX/bin/houdini64" \
  "$SYS_PREFIX/lib/libhoudini.so" "$SYS_PREFIX/lib64/libhoudini.so" \
  "$SYS_PREFIX/lib/libndk_translation"*.so "$SYS_PREFIX/lib64/libndk_translation"*.so \
  "$SYS_PREFIX/lib/arm" "$SYS_PREFIX/lib64/arm64" \
  "$SYS_PREFIX/etc/init/ndk_translation.rc" "$VENDOR_PREFIX/etc/init/ndk_translation.rc" \
  "$SYS_PREFIX/etc/init/houdini.rc" "$VENDOR_PREFIX/etc/init/houdini.rc" \
  "$SYS_PREFIX/etc/binfmt_misc" "$VENDOR_PREFIX/etc/binfmt_misc"

sudo mkdir -p "$SYS_PREFIX/bin" "$SYS_PREFIX/lib" \
              "$SYS_PREFIX/etc/binfmt_misc" "$VENDOR_PREFIX/etc/binfmt_misc" "$SYS_PREFIX/etc/init"
sudo cp -a --remove-destination "$HOUDINI_PREBUILTS/bin/houdini" "$SYS_PREFIX/bin/houdini"
sudo cp -a --remove-destination "$HOUDINI_PREBUILTS/bin/arm" "$SYS_PREFIX/bin/arm"
sudo cp -a --remove-destination "$HOUDINI_PREBUILTS/lib/libhoudini.so" "$SYS_PREFIX/lib/libhoudini.so"
sudo cp -a --remove-destination "$HOUDINI_PREBUILTS/lib/arm" "$SYS_PREFIX/lib/arm"
sudo cp -a --remove-destination "$HOUDINI_PREBUILTS/etc/binfmt_misc/arm_exe" "$SYS_PREFIX/etc/binfmt_misc/arm_exe"
sudo cp -a --remove-destination "$HOUDINI_PREBUILTS/etc/binfmt_misc/arm_dyn" "$SYS_PREFIX/etc/binfmt_misc/arm_dyn"
sudo cp -a --remove-destination "$HOUDINI_PREBUILTS/etc/binfmt_misc/arm_exe" "$VENDOR_PREFIX/etc/binfmt_misc/arm_exe"
sudo cp -a --remove-destination "$HOUDINI_PREBUILTS/etc/binfmt_misc/arm_dyn" "$VENDOR_PREFIX/etc/binfmt_misc/arm_dyn"
cat <<'RC' | sudo tee "$SYS_PREFIX/etc/init/houdini.rc" >/dev/null
# Intel Houdini 11 (ARMv7 32-bit only) binfmt_misc registration for TR10RS1
on early-init
    mount binfmt_misc binfmt_misc /proc/sys/fs/binfmt_misc

on property:ro.enable.native.bridge.exec=1
    copy /system/etc/binfmt_misc/arm_exe /proc/sys/fs/binfmt_misc/register
    copy /system/etc/binfmt_misc/arm_dyn /proc/sys/fs/binfmt_misc/register
RC
# Replace stock Android-x86 enable_nativebridge (which tries to wget old houdini) with local binfmt_misc registration
cat <<'NB' | sudo tee "$SYS_PREFIX/bin/enable_nativebridge" >/dev/null
#!/system/bin/sh
# TR10RS1: Houdini 11 (armeabi-v7a 32-bit) is preinstalled in /system; only register binfmt_misc locally.
[ -d /proc/sys/fs/binfmt_misc ] || mount -t binfmt_misc binfmt_misc /proc/sys/fs/binfmt_misc 2>/dev/null || true
if [ ! -e /proc/sys/fs/binfmt_misc/arm_exe ] && [ -r /system/etc/binfmt_misc/arm_exe ]; then
    cat /system/etc/binfmt_misc/arm_exe > /proc/sys/fs/binfmt_misc/register 2>/dev/null || true
fi
if [ ! -e /proc/sys/fs/binfmt_misc/arm_dyn ] && [ -r /system/etc/binfmt_misc/arm_dyn ]; then
    cat /system/etc/binfmt_misc/arm_dyn > /proc/sys/fs/binfmt_misc/register 2>/dev/null || true
fi
exit 0
NB
sudo chmod 0755 "$SYS_PREFIX/bin/houdini" "$SYS_PREFIX/bin/arm/linker" "$SYS_PREFIX/bin/enable_nativebridge"
sudo chmod 0644 "$SYS_PREFIX/lib/libhoudini.so" \
                "$SYS_PREFIX/etc/init/houdini.rc" \
                "$SYS_PREFIX/etc/binfmt_misc/"* "$VENDOR_PREFIX/etc/binfmt_misc/"*
sudo find "$SYS_PREFIX/lib/arm" -type d -exec chmod 0755 {} +
sudo find "$SYS_PREFIX/lib/arm" -type f -exec chmod 0644 {} +
sudo chown -R root:root "$SYS_PREFIX/bin/houdini" "$SYS_PREFIX/bin/arm" "$SYS_PREFIX/bin/enable_nativebridge" \
  "$SYS_PREFIX/lib/libhoudini.so" "$SYS_PREFIX/lib/arm" \
  "$SYS_PREFIX/etc/binfmt_misc" "$VENDOR_PREFIX/etc/binfmt_misc" "$SYS_PREFIX/etc/init/houdini.rc"
ls -lh "$SYS_PREFIX/lib/libhoudini.so" "$SYS_PREFIX/bin/houdini"
rm -rf "$WORK_DIR/houdini11_unpacked" "$DL_DIR/houdini11.zip"

# Merge build.prop cleanly (system/build.prop + ABI & Go heap props in vendor/odm build.prop & vendor/default.prop)
sudo python3 - "$SYS_PREFIX/build.prop" "$ROOT_DIR/system_mods/build_a11_append.prop" "$WORK_DIR/build.prop.new" \
  "$VENDOR_PREFIX/build.prop" "$VENDOR_PREFIX/default.prop" "$VENDOR_PREFIX/odm/etc/build.prop" <<'PY'
import os, sys

orig_path, add_path, out_path = sys.argv[1:4]
extra_props = sys.argv[4:]

overrides = {}
order_add = []
with open(add_path, "r", encoding="utf-8") as f:
    for line in f:
        s = line.strip()
        if not s or s.startswith("#") or "=" not in s:
            continue
        k, v = s.split("=", 1)
        if k not in overrides:
            order_add.append(k)
        overrides[k] = v

def merge_prop(src, dst, ov, order, header):
    seen = set()
    out_lines = []
    with open(src, "r", encoding="utf-8", errors="replace") as f:
        for line in f:
            s = line.rstrip("\n")
            if s and not s.startswith("#") and "=" in s:
                k, _ = s.split("=", 1)
                if k in ov:
                    out_lines.append(f"{k}={ov[k]}")
                    seen.add(k)
                    continue
            out_lines.append(s)
    if order:
        out_lines.append("")
        out_lines.append(header)
        for k in order:
            if k not in seen:
                out_lines.append(f"{k}={ov[k]}")
    with open(dst, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out_lines) + "\n")

merge_prop(orig_path, out_path, overrides, order_add, "# --- TR10RS1 Android 11 Go 32-bit additions ---")

# Override 32-bit ABI + Houdini + Go ART heap limits in vendor/odm prop files so vendor never overrides Go tuning!
vendor_overrides = {
    "ro.zygote": "zygote32",
    "ro.product.cpu.abi": "x86",
    "ro.product.cpu.abilist": "x86,armeabi-v7a,armeabi",
    "ro.product.cpu.abilist32": "x86,armeabi-v7a,armeabi",
    "ro.product.cpu.abilist64": "",
    "ro.vendor.product.cpu.abilist": "x86,armeabi-v7a,armeabi",
    "ro.vendor.product.cpu.abilist32": "x86,armeabi-v7a,armeabi",
    "ro.vendor.product.cpu.abilist64": "",
    "ro.odm.product.cpu.abilist": "x86,armeabi-v7a,armeabi",
    "ro.odm.product.cpu.abilist32": "x86,armeabi-v7a,armeabi",
    "ro.odm.product.cpu.abilist64": "",
    "ro.dalvik.vm.native.bridge": "libhoudini.so",
    "ro.enable.native.bridge.exec": "1",
    "ro.dalvik.vm.isa.arm": "x86",
    "ro.config.low_ram": "true",
    "dalvik.vm.heapstartsize": "4m",
    "dalvik.vm.heapgrowthlimit": "64m",
    "dalvik.vm.heapsize": "192m",
    "dalvik.vm.heaptargetutilization": "0.80",
    "dalvik.vm.heapminfree": "512k",
    "dalvik.vm.heapmaxfree": "2m",
}
for ep in extra_props:
    if os.path.isfile(ep) and not os.path.islink(ep):
        tmp = ep + ".new"
        st_mode = os.stat(ep).st_mode & 0o777
        merge_prop(ep, tmp, vendor_overrides, [], "# --- TR10RS1 32-bit & Go heap overrides ---")
        os.replace(tmp, ep)
        os.chmod(ep, st_mode)
        print(f"Updated 32-bit ABI & Go heap props in {ep}")
PY
sudo cp "$WORK_DIR/build.prop.new" "$SYS_PREFIX/build.prop"
sudo chmod 0644 "$SYS_PREFIX/build.prop"

# Clean ~57 unused Accent/Cutout/Font/IconPack/IconShape overlays from /product/overlay (saves SystemUI/system_server .apk mmap RAM)
if sudo test -d "$PRODUCT_PREFIX/overlay"; then
  echo "Cleaning unused theme/icon/cutout overlays in $PRODUCT_PREFIX/overlay..."
  sudo find "$PRODUCT_PREFIX/overlay" -mindepth 1 -maxdepth 1 \
    ! -name 'NavigationBarMode3Button' \
    ! -name 'NavigationBarModeGestural' \
    ! -name 'GesturalNavigationOverlayHidden.apk' \
    ! -name 'TR10RS1GoFrameworkOverlay' \
    ! -name 'TR10RS1SystemUIOverlay' \
    ! -name 'TR10RS1SettingsOverlay' \
    ! -name 'TR10RS1LauncherOverlay' \
    -exec rm -rf {} +
fi

# Install RRO overlays (both in /product/overlay so they apply cleanly in both Treble & non-Treble Android 11)
for d in "$VENDOR_PREFIX/overlay" "$VENDOR_PREFIX/etc" "$VENDOR_PREFIX/firmware" "$SYS_PREFIX/lib/firmware" "$SYS_PREFIX/etc/firmware" "$SYS_PREFIX/usr/idc" "$SYS_PREFIX/lib/modules"; do
  if sudo test -L "$d"; then
    sudo rm -f "$d"
  fi
done
sudo mkdir -p "$VENDOR_PREFIX/etc" "$VENDOR_PREFIX/firmware/rtl_bt" \
              "$SYS_PREFIX/lib/firmware/rtl_bt" "$SYS_PREFIX/etc/firmware/rtl_bt" \
              "$SYS_PREFIX/usr/idc" "$SYS_PREFIX/lib/modules" \
              "$SYS_PREFIX/etc/default-permissions" \
              "$PRODUCT_PREFIX/overlay/TR10RS1GoFrameworkOverlay" \
              "$PRODUCT_PREFIX/overlay/TR10RS1SystemUIOverlay" \
              "$PRODUCT_PREFIX/overlay/TR10RS1SettingsOverlay" \
              "$PRODUCT_PREFIX/overlay/TR10RS1LauncherOverlay"
sudo rm -f "$VENDOR_PREFIX/overlay/TR10RS1GoFrameworkOverlay.apk" \
           "$VENDOR_PREFIX/overlay/TR10RS1SystemUIOverlay.apk" \
           "$VENDOR_PREFIX/overlay/TR10RS1SettingsOverlay.apk" \
           "$VENDOR_PREFIX/overlay/TR10RS1LauncherOverlay.apk"
sudo cp "$OVERLAY_OUT/TR10RS1GoFrameworkOverlay.apk" "$PRODUCT_PREFIX/overlay/TR10RS1GoFrameworkOverlay/TR10RS1GoFrameworkOverlay.apk"
sudo cp "$OVERLAY_OUT/TR10RS1SystemUIOverlay.apk" "$PRODUCT_PREFIX/overlay/TR10RS1SystemUIOverlay/TR10RS1SystemUIOverlay.apk"
sudo cp "$OVERLAY_OUT/TR10RS1SettingsOverlay.apk" "$PRODUCT_PREFIX/overlay/TR10RS1SettingsOverlay/TR10RS1SettingsOverlay.apk"
sudo cp "$OVERLAY_OUT/TR10RS1LauncherOverlay.apk" "$PRODUCT_PREFIX/overlay/TR10RS1LauncherOverlay/TR10RS1LauncherOverlay.apk"
sudo cp "$ROOT_DIR/system_mods/etc/default-permissions/default-permissions-tr10rs1.xml" \
        "$SYS_PREFIX/etc/default-permissions/default-permissions-tr10rs1.xml"
sudo chmod 0755 "$PRODUCT_PREFIX/overlay/TR10RS1GoFrameworkOverlay" \
                "$PRODUCT_PREFIX/overlay/TR10RS1SystemUIOverlay" \
                "$PRODUCT_PREFIX/overlay/TR10RS1SettingsOverlay" \
                "$PRODUCT_PREFIX/overlay/TR10RS1LauncherOverlay"
sudo chmod 0644 "$PRODUCT_PREFIX/overlay/TR10RS1GoFrameworkOverlay/TR10RS1GoFrameworkOverlay.apk" \
                "$PRODUCT_PREFIX/overlay/TR10RS1SystemUIOverlay/TR10RS1SystemUIOverlay.apk" \
                "$PRODUCT_PREFIX/overlay/TR10RS1SettingsOverlay/TR10RS1SettingsOverlay.apk" \
                "$PRODUCT_PREFIX/overlay/TR10RS1LauncherOverlay/TR10RS1LauncherOverlay.apk" \
                "$SYS_PREFIX/etc/default-permissions/default-permissions-tr10rs1.xml"

sudo cp "$ROOT_DIR/system_mods/vendor/etc/init.sh" "$VENDOR_PREFIX/etc/init.sh"
sudo cp "$ROOT_DIR/system_mods/vendor/etc/mixer_paths.xml" "$VENDOR_PREFIX/etc/mixer_paths.xml"
sudo cp "$ROOT_DIR/system_mods/vendor/etc/mixer_paths.xml" "$SYS_PREFIX/etc/mixer_paths.xml"
sudo cp "$ROOT_DIR/system_mods/vendor/etc/fg_config_xpwr.bin" "$VENDOR_PREFIX/etc/fg_config_xpwr.bin"
sudo chmod 0755 "$VENDOR_PREFIX/etc/init.sh"
sudo chmod 0644 "$VENDOR_PREFIX/etc/mixer_paths.xml" "$SYS_PREFIX/etc/mixer_paths.xml" "$VENDOR_PREFIX/etc/fg_config_xpwr.bin"

for fw_dir in "$SYS_PREFIX/lib/firmware/rtl_bt" "$SYS_PREFIX/etc/firmware/rtl_bt" "$VENDOR_PREFIX/firmware/rtl_bt"; do
  sudo cp "$ROOT_DIR/system_mods/firmware/rtl_bt/rtl8723bs_fw.bin" "$fw_dir/rtl8723bs_fw.bin"
  sudo cp "$ROOT_DIR/system_mods/firmware/rtl_bt/rtl8723bs_config-OBDA8723.bin" "$fw_dir/rtl8723bs_config-OBDA8723.bin"
  sudo chmod 0644 "$fw_dir/rtl8723bs_fw.bin" "$fw_dir/rtl8723bs_config-OBDA8723.bin"
done

sudo cp "$ROOT_DIR/system_mods/firmware/goodix_9271_cfg.bin" "$SYS_PREFIX/lib/firmware/goodix_9271_cfg.bin"
sudo cp "$ROOT_DIR/system_mods/firmware/goodix_9271_cfg.bin" "$SYS_PREFIX/etc/firmware/goodix_9271_cfg.bin"
sudo cp "$ROOT_DIR/system_mods/firmware/goodix_9271_cfg.bin" "$VENDOR_PREFIX/firmware/goodix_9271_cfg.bin"
sudo chmod 0644 "$SYS_PREFIX/lib/firmware/goodix_9271_cfg.bin" "$SYS_PREFIX/etc/firmware/goodix_9271_cfg.bin" "$VENDOR_PREFIX/firmware/goodix_9271_cfg.bin"
sudo cp "$ROOT_DIR/system_mods/usr/idc/"*.idc "$SYS_PREFIX/usr/idc/"
sudo chmod 0644 "$SYS_PREFIX/usr/idc/"*.idc
sudo mkdir -p "$SYS_PREFIX/usr/keylayout"
sudo cp "$ROOT_DIR/system_mods/usr/keylayout/"*.kl "$SYS_PREFIX/usr/keylayout/"
sudo chmod 0644 "$SYS_PREFIX/usr/keylayout/"*.kl

# Fix Android 11 AOSP vold bug: PrepareDirWithProjectId() unconditionally calls SetQuotaProjectId/SetQuotaInherit
# (ignoring external_storage.projid.enabled=0), returning -1 (EOPNOTSUPP) on ext4 /data formatted without -O project,
# which caused ContextImpl.getExternalCacheDir() == null and Gallery2 "Sin almacenamiento" dialog on every app.
sudo python3 - "$SYS_PREFIX/bin/vold" <<'PY'
import lzma, os, struct, sys

vold_path = sys.argv[1]
assert os.path.isfile(vold_path), f"vold missing: {vold_path}"
data = bytearray(open(vold_path, "rb").read())
assert data[:4] == b"\x7fELF" and data[4] == 1, "Expected 32-bit x86 ELF vold"

e_shoff, = struct.unpack_from("<I", data, 32)
e_shentsize, e_shnum, e_shstrndx = struct.unpack_from("<HHH", data, 46)
shstr_off = struct.unpack_from("<I", data, e_shoff + e_shstrndx * e_shentsize + 16)[0]

text_vaddr = text_off = dbg_off = dbg_sz = None
for i in range(e_shnum):
    off = e_shoff + i * e_shentsize
    sh_name, sh_type, sh_flags, sh_addr, sh_offset, sh_size = struct.unpack_from("<6I", data, off)
    end = data.index(b"\x00", shstr_off + sh_name)
    name = data[shstr_off + sh_name : end].decode("ascii", "ignore")
    if name == ".text":
        text_vaddr, text_off = sh_addr, sh_offset
    elif name == ".gnu_debugdata":
        dbg_off, dbg_sz = sh_offset, sh_size

assert text_vaddr is not None and dbg_off is not None, "Missing .text or .gnu_debugdata in vold"
v2f = text_vaddr - text_off
dbg = lzma.decompress(bytes(data[dbg_off : dbg_off + dbg_sz]))

de_shoff, = struct.unpack_from("<I", dbg, 32)
de_shentsize, de_shnum, de_shstrndx = struct.unpack_from("<HHH", dbg, 46)
dshstr_off = struct.unpack_from("<I", dbg, de_shoff + de_shstrndx * de_shentsize + 16)[0]
dsecs = {}
for i in range(de_shnum):
    off = de_shoff + i * de_shentsize
    sh_name, sh_type, sh_flags, sh_addr, sh_offset, sh_size = struct.unpack_from("<6I", dbg, off)
    end = dbg.index(b"\x00", dshstr_off + sh_name)
    dsecs[dbg[dshstr_off + sh_name : end].decode("ascii", "ignore")] = (sh_offset, sh_size)

sym_off, sym_sz = dsecs[".symtab"]
str_off, str_sz = dsecs[".strtab"]
targets = (
    "_ZN7android4vold15SetQuotaInheritERKNSt3__112basic_stringIcNS1_11char_traitsIcEENS1_9allocatorIcEEEE",
    "_ZN7android4vold17SetQuotaProjectIdERKNSt3__112basic_stringIcNS1_11char_traitsIcEENS1_9allocatorIcEEEEl",
)
patched = 0
for o in range(sym_off, sym_off + sym_sz, 16):
    st_name, st_value, st_size, st_info, st_other, st_shndx = struct.unpack_from("<IIIBBH", dbg, o)
    end = dbg.index(b"\x00", str_off + st_name)
    sname = dbg[str_off + st_name : end].decode("ascii", "ignore")
    if sname in targets:
        foff = st_value - v2f
        assert data[foff : foff + 3] == b"\x55\x89\xe5", f"Unexpected prologue at {hex(foff)} for {sname}: {data[foff:foff+6].hex()}"
        data[foff : foff + 3] = b"\x31\xc0\xc3"  # xor eax, eax; ret (return 0 / OK)
        patched += 1
        print(f"Patched vold {sname} @ {hex(foff)} -> xor eax,eax; ret")

assert patched == 2, f"Expected 2 vold quota symbols patched, got {patched}"
open(vold_path, "wb").write(data)
os.chmod(vold_path, 0o755)
PY

# Fix Intel Bay Trail SST audio XRUN death-loop (start_threshold 1024 -> 2048) if audio.primary.x86.so matches
sudo python3 - "$ROOTFS" <<'PY'
import glob, os, struct, sys

rootfs = sys.argv[1]
old = struct.pack("<10I", 2, 48000, 512, 8, 0, 1024, 0, 0, 0, 0)
new = struct.pack("<10I", 2, 48000, 512, 8, 0, 2048, 0, 0, 0, 0)
cands = sorted(set(
    glob.glob(os.path.join(rootfs, "**", "audio.primary.x86.so"), recursive=True)
))
print(f"Found audio.primary.x86.so candidates: {cands}")
for so_path in cands:
    if os.path.islink(so_path) or not os.path.isfile(so_path):
        continue
    data = bytearray(open(so_path, "rb").read())
    cnt = data.count(old)
    if cnt == 1:
        off = data.index(old)
        data[off : off + len(old)] = new
        open(so_path, "wb").write(data)
        os.chmod(so_path, 0o644)
        print(f"Patched {so_path} pcm_config start_threshold 1024 -> 2048 (offset {hex(off)})")
    else:
        print(f"Note: {so_path} had {cnt} matches for legacy start_threshold=1024 struct (leaving untouched)")
PY

# Remove daemons for nonexistent TR10RS1 hardware & background telemetry/profiling/unused Widevine-less DRM
# CRITICAL: also remove matching VINTF manifest fragments (thermal@*.xml, cas@*.xml, drm@*.xml) so SystemServer never blocks!
sudo rm -f \
  "$SYS_PREFIX/bin/powerbtnd" "$VENDOR_PREFIX/bin/powerbtnd" \
  "$SYS_PREFIX/etc/init/powerbtnd.rc" "$VENDOR_PREFIX/etc/init/powerbtnd.rc" \
  "$VENDOR_PREFIX/etc/init/rild.rc" "$VENDOR_PREFIX/etc/init/rild.legacy.rc" \
  "$SYS_PREFIX/etc/init/incidentd.rc" "$SYS_PREFIX/etc/init/mdnsd.rc" "$SYS_PREFIX/etc/init/traced_perf.rc" \
  "$SYS_PREFIX/etc/init/iorapd.rc" \
  "$SYS_PREFIX/etc/init/drmserver.rc" \
  "$VENDOR_PREFIX/etc/init/android.hardware.drm@1.0-service.rc" \
  "$VENDOR_PREFIX/etc/init/android.hardware.drm@1.3-service.clearkey.rc" \
  "$VENDOR_PREFIX/etc/vintf/manifest/manifest_android.hardware.drm@"*.xml \
  "$VENDOR_PREFIX/etc/init/android.hardware.gnss@1.0-service.rc" \
  "$VENDOR_PREFIX/etc/init/android.hardware.cas@"*.rc \
  "$VENDOR_PREFIX/etc/vintf/manifest/android.hardware.cas@"*.xml \
  "$SYS_PREFIX/etc/init/thermalservice.rc" \
  "$VENDOR_PREFIX/etc/init/android.hardware.thermal@"*.rc \
  "$VENDOR_PREFIX/etc/vintf/manifest/android.hardware.thermal@"*.xml

# Switch Intel Bay Trail HWComposer from drm_hwcomposer (sprite-plane artifacts on VLV i965) to clean GPU-composited drmfb
if sudo test -x "$VENDOR_PREFIX/bin/hw/android.hardware.graphics.composer@2.1-service.drmfb" && \
   sudo test -f "$VENDOR_PREFIX/etc/init/android.hardware.graphics.composer@2.1-service.rc"; then
  echo "Configuring clean GPU-composited vendor.hwcomposer-2-1 (drmfb) for Bay Trail i965..."
  cat <<'HWC_RC' | sudo tee "$VENDOR_PREFIX/etc/init/android.hardware.graphics.composer@2.1-service.rc" >/dev/null
service vendor.hwcomposer-2-1 /vendor/bin/hw/android.hardware.graphics.composer@2.1-service.drmfb
    interface android.hardware.graphics.composer@2.1::IComposer default
    class hal animation
    user system
    group graphics drmrpc
    capabilities SYS_NICE NET_ADMIN
    onrestart restart surfaceflinger
    writepid /dev/cpuset/foreground/tasks
HWC_RC
  sudo chmod 0644 "$VENDOR_PREFIX/etc/init/android.hardware.graphics.composer@2.1-service.rc"
  sudo rm -f "$VENDOR_PREFIX/etc/init/android.hardware.graphics.composer@2.1-service.drmfb.rc"
fi

# Cleanly drop gnss, cas & unused drm HAL entries from vendor manifest(s) so hwservicemanager never waits on them
sudo python3 - "$VENDOR_PREFIX/manifest.xml" "$VENDOR_PREFIX/etc/vintf/manifest.xml" <<'PY'
import os, re, sys
for p in sys.argv[1:]:
    if os.path.isfile(p):
        s = open(p, "r", encoding="utf-8").read()
        new_s = re.sub(
            r"\s*<hal\b[^>]*>\s*<name>android\.hardware\.(?:gnss|cas|drm)</name>.*?</hal>",
            "",
            s,
            flags=re.S,
        )
        if new_s != s:
            open(p, "w", encoding="utf-8", newline="\n").write(new_s)
            os.chmod(p, 0o644)
            print(f"Removed unused gnss/cas/drm HAL entries from {p}")
PY

# Remove freeform/floating-window feature permission so Recents stays clean, and advertise USB Host OTG
for pfx in "$SYS_PREFIX" "$VENDOR_PREFIX" "$PRODUCT_PREFIX"; do
  sudo rm -f "$pfx/etc/permissions/android.software.freeform_window_management.xml"
done
sudo mkdir -p "$SYS_PREFIX/etc/permissions"
cat <<'XML' | sudo tee "$SYS_PREFIX/etc/permissions/android.hardware.usb.host.xml" >/dev/null
<?xml version="1.0" encoding="utf-8"?>
<permissions>
    <feature name="android.hardware.usb.host" />
</permissions>
XML
sudo chmod 0644 "$SYS_PREFIX/etc/permissions/android.hardware.usb.host.xml"

# Install Android 11 DTD-valid media_profiles_V1_0.xml for TR10RS1 dual cameras:
# - cameraId="0" (rear OV2680): high/720p/480p/cif/qvga/qcif/low + AAC 44.1kHz/96kbps
# - cameraId="1" (front GC0310, max 640x480): high/480p/cif/qvga/qcif/low (no bogus 720p/1080p) + AAC 44.1kHz/96kbps
# Fixes Camera2 IllegalArgumentException ("Could not find supported video qualities") caused by missing media_profiles_V1_0.xml!
sudo cp "$ROOT_DIR/system_mods/etc/media_profiles_V1_0.xml" "$VENDOR_PREFIX/etc/media_profiles_V1_0.xml"
sudo cp "$ROOT_DIR/system_mods/etc/media_profiles_V1_0.xml" "$SYS_PREFIX/etc/media_profiles_V1_0.xml"
sudo cp "$ROOT_DIR/system_mods/etc/media_profiles_V1_0.xml" "$SYS_PREFIX/etc/media_profiles.xml"
sudo chmod 0644 "$VENDOR_PREFIX/etc/media_profiles_V1_0.xml" \
                "$SYS_PREFIX/etc/media_profiles_V1_0.xml" \
                "$SYS_PREFIX/etc/media_profiles.xml"
if command -v xmllint >/dev/null 2>&1 && sudo test -f "$SYS_PREFIX/etc/media_profiles_V1_0.dtd"; then
  sudo xmllint --noout --dtdvalid "$SYS_PREFIX/etc/media_profiles_V1_0.dtd" "$VENDOR_PREFIX/etc/media_profiles_V1_0.xml"
  echo "Verified media_profiles_V1_0.xml against Android 11 DTD!"
fi

# Install Kernel 6.6 LTS modules (stripped)
sudo rm -rf "$KERNEL_OUT/modules/lib/modules/"*/build "$KERNEL_OUT/modules/lib/modules/"*/source
find "$KERNEL_OUT/modules/lib/modules" -name "*.ko" -exec strip --strip-unneeded {} + 2>/dev/null || true
sudo rm -rf "$SYS_PREFIX/lib/modules/"*
sudo cp -a "$KERNEL_OUT/modules/lib/modules/"* "$SYS_PREFIX/lib/modules/"

# Install official Intel AtomISP ISP2400B0 firmware (irci_stable_candrpv_0415_20150423_1753)
echo "Installing Intel AtomISP ISP2400B0 firmware (shisp_2400b0_v21.bin)..."
ISP_FW_SHA256="3847b95fb9f1f8352c595ba7394d55b33176751372baae17f89aa483ec02a21b"
ISP_FW_TMP="$WORK_DIR/shisp_2400b0_v21.bin"
rm -f "$ISP_FW_TMP"
curl -fL --retry 5 --retry-delay 3 --retry-all-errors \
  "https://gitlab.com/kernel-firmware/linux-firmware/-/raw/main/intel/ipu/shisp_2400b0_v21.bin" \
  -o "$ISP_FW_TMP" || \
curl -fL --retry 5 --retry-delay 3 --retry-all-errors \
  "https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain/intel/ipu/shisp_2400b0_v21.bin" \
  -o "$ISP_FW_TMP"
echo "${ISP_FW_SHA256}  ${ISP_FW_TMP}" | sha256sum -c -
sudo mkdir -p "$SYS_PREFIX/lib/firmware/intel/ipu" "$SYS_PREFIX/etc/firmware"
sudo cp "$ISP_FW_TMP" "$SYS_PREFIX/lib/firmware/shisp_2400b0_v21.bin"
sudo chmod 0644 "$SYS_PREFIX/lib/firmware/shisp_2400b0_v21.bin"
sudo ln -sf /system/lib/firmware/shisp_2400b0_v21.bin "$SYS_PREFIX/etc/firmware/shisp_2400b0_v21.bin"
sudo ln -sf /system/lib/firmware/shisp_2400b0_v21.bin "$SYS_PREFIX/lib/firmware/intel/ipu/shisp_2400b0_v21.bin"
rm -f "$ISP_FW_TMP"

# 1) Strict firmware whitelist: keep ONLY TR10RS1 hardware firmware files + regulatory.db
echo "Trimming firmware to strict TR10RS1 whitelist + unused GPU/PC/font/media bloat..."
sudo python3 - "$SYS_PREFIX/lib/firmware" "$VENDOR_PREFIX/firmware" <<'PY'
import os, sys

keep_files = {
    "goodix_9271_cfg.bin",
    "shisp_2400b0_v21.bin",
    "regulatory.db",
    "regulatory.db.p7s",
    "intel/fw_sst_0f28.bin",
    "intel/fw_sst_0f28.bin-48kHz_i2s_master",
    "intel/ipu/shisp_2400b0_v21.bin",
    "rtlwifi/rtl8723bs_nic.bin",
    "rtl_bt/rtl8723bs_fw.bin",
    "rtl_bt/rtl8723bs_config-OBDA8723.bin",
}

for fw_base in sys.argv[1:]:
    if not os.path.isdir(fw_base):
        continue
    removed_bytes = 0
    kept = []
    for root, dirs, files in os.walk(fw_base, topdown=False):
        for fn in files:
            full = os.path.join(root, fn)
            rel = os.path.relpath(full, fw_base).replace(os.sep, "/")
            if rel in keep_files or fn.startswith("fw_sst_0f28") or "8723bs" in fn or "8723bu" in fn:
                kept.append(rel)
                continue
            try:
                if not os.path.islink(full):
                    removed_bytes += os.path.getsize(full)
                os.unlink(full)
            except OSError:
                pass
        for dn in dirs:
            dpath = os.path.join(root, dn)
            try:
                if not os.listdir(dpath):
                    os.rmdir(dpath)
            except OSError:
                pass
    print(f"Firmware trim {fw_base}: freed {removed_bytes // (1024*1024)} MiB, kept {sorted(set(kept))}")
PY

# Guarantee uncompressed rtlwifi/rtl8723bs_nic.bin & intel/fw_sst_0f28.bin (auto-decompress or fetch if absent)
for fw_base in "$SYS_PREFIX/lib/firmware" "$VENDOR_PREFIX/firmware"; do
  if sudo test -e "$fw_base/rtlwifi/rtl8723bs_nic.bin.zst" && ! sudo test -s "$fw_base/rtlwifi/rtl8723bs_nic.bin"; then
    sudo zstd -dc "$fw_base/rtlwifi/rtl8723bs_nic.bin.zst" | sudo tee "$fw_base/rtlwifi/rtl8723bs_nic.bin" >/dev/null
    sudo chmod 0644 "$fw_base/rtlwifi/rtl8723bs_nic.bin"
  fi
done
if ! sudo test -s "$SYS_PREFIX/lib/firmware/rtlwifi/rtl8723bs_nic.bin"; then
  sudo mkdir -p "$SYS_PREFIX/lib/firmware/rtlwifi"
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors \
    "https://gitlab.com/kernel-firmware/linux-firmware/-/raw/main/rtlwifi/rtl8723bu_nic.bin" \
    -o "$WORK_DIR/rtl8723bs_nic.bin"
  sudo cp "$WORK_DIR/rtl8723bs_nic.bin" "$SYS_PREFIX/lib/firmware/rtlwifi/rtl8723bs_nic.bin"
  sudo chmod 0644 "$SYS_PREFIX/lib/firmware/rtlwifi/rtl8723bs_nic.bin"
  rm -f "$WORK_DIR/rtl8723bs_nic.bin"
fi
if ! sudo test -s "$SYS_PREFIX/lib/firmware/intel/fw_sst_0f28.bin"; then
  sudo mkdir -p "$SYS_PREFIX/lib/firmware/intel"
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors \
    "https://gitlab.com/kernel-firmware/linux-firmware/-/raw/main/intel/fw_sst_0f28.bin" \
    -o "$WORK_DIR/fw_sst_0f28.bin"
  sudo cp "$WORK_DIR/fw_sst_0f28.bin" "$SYS_PREFIX/lib/firmware/intel/fw_sst_0f28.bin"
  sudo chmod 0644 "$SYS_PREFIX/lib/firmware/intel/fw_sst_0f28.bin"
  rm -f "$WORK_DIR/fw_sst_0f28.bin"
fi
# Guarantee Wi-Fi regulatory.db + regulatory.db.p7s (fixes cfg80211 Direct firmware load -2 & ueventd spam every 3s)
for regf in regulatory.db regulatory.db.p7s; do
  if ! sudo test -s "$SYS_PREFIX/lib/firmware/$regf"; then
    curl -fL --retry 5 --retry-delay 3 --retry-all-errors \
      "https://git.kernel.org/pub/scm/linux/kernel/git/wens/wireless-regdb.git/plain/$regf" \
      -o "$WORK_DIR/$regf" || \
    curl -fL --retry 5 --retry-delay 3 --retry-all-errors \
      "https://raw.githubusercontent.com/sforshee/wireless-regdb/master/$regf" \
      -o "$WORK_DIR/$regf"
    sudo cp "$WORK_DIR/$regf" "$SYS_PREFIX/lib/firmware/$regf"
    sudo cp "$WORK_DIR/$regf" "$VENDOR_PREFIX/firmware/$regf"
    sudo chmod 0644 "$SYS_PREFIX/lib/firmware/$regf" "$VENDOR_PREFIX/firmware/$regf"
    rm -f "$WORK_DIR/$regf"
  fi
done
sudo test -s "$SYS_PREFIX/lib/firmware/rtlwifi/rtl8723bs_nic.bin" || { echo "FATAL: rtlwifi/rtl8723bs_nic.bin missing!" >&2; exit 1; }
sudo test -s "$SYS_PREFIX/lib/firmware/intel/fw_sst_0f28.bin" || { echo "FATAL: intel/fw_sst_0f28.bin missing!" >&2; exit 1; }
sudo test -s "$SYS_PREFIX/lib/firmware/shisp_2400b0_v21.bin" || { echo "FATAL: shisp_2400b0_v21.bin missing!" >&2; exit 1; }
sudo test -s "$SYS_PREFIX/lib/firmware/rtl_bt/rtl8723bs_fw.bin" || { echo "FATAL: rtl_bt/rtl8723bs_fw.bin missing!" >&2; exit 1; }
sudo test -s "$SYS_PREFIX/lib/firmware/goodix_9271_cfg.bin" || { echo "FATAL: goodix_9271_cfg.bin missing!" >&2; exit 1; }
sudo test -s "$SYS_PREFIX/lib/firmware/regulatory.db" || { echo "FATAL: regulatory.db missing!" >&2; exit 1; }
sudo test -s "$SYS_PREFIX/lib/firmware/regulatory.db.p7s" || { echo "FATAL: regulatory.db.p7s missing!" >&2; exit 1; }

# 2) Remove unused graphics stacks (SwiftShader, ANGLE, Vulkan, non-Bay-Trail DRI drivers)
# KEEP Intel Bay Trail Gen7 drivers: i965_dri.so, i965_drv_video.so, and crocus_dri.so (plus gallium_dri.so if crocus exists!)
for lib_base in "$VENDOR_PREFIX/lib" "$SYS_PREFIX/lib"; do
  [ -d "$lib_base" ] || continue
  sudo rm -f \
    "$lib_base/egl/libEGL_swiftshader.so" \
    "$lib_base/egl/libGLESv1_CM_swiftshader.so" \
    "$lib_base/egl/libGLESv2_swiftshader.so" \
    "$lib_base/egl/libEGL_angle.so" \
    "$lib_base/egl/libGLESv1_CM_angle.so" \
    "$lib_base/egl/libGLESv2_angle.so" \
    "$lib_base/egl/libfeature_support_angle.so" \
    "$lib_base/hw/vulkan.radv.so" \
    "$lib_base/hw/vulkan.radeon.so" \
    "$lib_base/hw/vulkan.radeon.so.0" \
    "$lib_base/hw/vulkan.virtio.so" \
    "$lib_base/hw/vulkan.virtio.so.0" \
    "$lib_base/hw/vulkan.lvp.so" \
    "$lib_base/hw/vulkan.lvp.so.0" \
    "$lib_base/hw/vulkan.pastel.so" \
    "$lib_base/hw/vulkan.pastel_legacy.so" \
    "$lib_base/hw/vulkan.intel.so" \
    "$lib_base/hw/vulkan.intel.so.0" \
    "$lib_base/hw/gps.huawei.so" \
    "$lib_base/libhuaweigeneric-ril.so" \
    "$lib_base/dri/iris_dri.so" \
    "$lib_base/dri/zink_dri.so" \
    "$lib_base/dri/d3d12_dri.so" \
    "$lib_base/dri/nouveau_dri.so" \
    "$lib_base/dri/r300_dri.so" \
    "$lib_base/dri/r600_dri.so" \
    "$lib_base/dri/radeonsi_dri.so" \
    "$lib_base/dri/virtio_gpu_dri.so" \
    "$lib_base/dri/vmwgfx_dri.so" \
    "$lib_base/dri/i915_dri.so"
  # Only remove gallium_dri.so (20 MiB) when classic i965_dri.so is present and crocus_dri.so is absent
  if sudo test -f "$lib_base/dri/i965_dri.so" && ! sudo test -e "$lib_base/dri/crocus_dri.so"; then
    sudo rm -f "$lib_base/dri/gallium_dri.so"
  fi
done
sudo rm -f "$SYS_PREFIX/lib/libartd.so" "$SYS_PREFIX/lib/libartd-compiler.so"

# 3) Remove PC/desktop/Surface/debug tools not needed on TR10RS1 tablet
for bin_dir in "$SYS_PREFIX/bin" "$SYS_PREFIX/xbin" "$VENDOR_PREFIX/bin"; do
  [ -d "$bin_dir" ] || continue
  sudo rm -f \
    "$bin_dir/iptsd" "$bin_dir/wacom-input" "$bin_dir/thermal-daemon" "$bin_dir/rtk_hciattach" \
    "$bin_dir/sshd" "$bin_dir/ssh" "$bin_dir/sftp" "$bin_dir/scp" "$bin_dir/tcpdump" \
    "$bin_dir/v86d" "$bin_dir/parted" "$bin_dir/ntfs-3g" "$bin_dir/mkntfs" "$bin_dir/ntfsfix" \
    "$bin_dir/make_f2fs" "$bin_dir/mkfs.exfat" "$bin_dir/mount.exfat" \
    "$bin_dir/avdtptest" "$bin_dir/avinfo" "$bin_dir/avtest" "$bin_dir/bneptest" \
    "$bin_dir/btmgmt" "$bin_dir/btmon" "$bin_dir/btproxy" "$bin_dir/l2ping" \
    "$bin_dir/l2test" "$bin_dir/mcaptest" "$bin_dir/rctest" "$bin_dir/qemu-android"
done

# 4) Remove huge CJK/exotic fonts (>1 MB non-Latin/non-Emoji) and excess phone ringtones
if sudo test -d "$SYS_PREFIX/fonts"; then
  sudo rm -f "$SYS_PREFIX/fonts/"NotoSansCJK-*.ttc "$SYS_PREFIX/fonts/"NotoSerifCJK-*.ttc \
             "$SYS_PREFIX/fonts/"NotoSans*CJK*.otf "$SYS_PREFIX/fonts/"NotoSerif*CJK*.otf
fi
if sudo test -d "$SYS_PREFIX/media/audio/ringtones"; then
  sudo find "$SYS_PREFIX/media/audio/ringtones" -type f | sort | tail -n +2 | xargs -r sudo rm -f
fi

# Update /system/etc/security/cacerts with modern Mozilla Root CA certificates (ISRG Root X1/X2, GTS, etc.)
echo "Updating /system/etc/security/cacerts with modern Root CA certificates..."
curl -fL --retry 5 --retry-delay 3 --retry-all-errors "https://curl.se/ca/cacert.pem" -o "$WORK_DIR/cacert.pem"
sudo python3 - "$WORK_DIR/cacert.pem" "$SYS_PREFIX/etc/security/cacerts" <<'PY'
import glob, os, re, subprocess, sys

pem_path, cacerts_dir = sys.argv[1:3]
os.makedirs(cacerts_dir, exist_ok=True)
raw = open(pem_path, "r", encoding="utf-8", errors="ignore").read()
blocks = re.findall(r"-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----", raw, re.S)
assert len(blocks) >= 100, f"Unexpectedly few certs in cacert.pem: {len(blocks)}"

existing_pems = set()
for f in glob.glob(os.path.join(cacerts_dir, "*.[0-9]*")):
    txt = open(f, "r", encoding="utf-8", errors="ignore").read()
    m = re.search(r"-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----", txt, re.S)
    if m:
        existing_pems.add(re.sub(r"\s+", "", m.group(0)))

added = 0
for blk in blocks:
    norm = re.sub(r"\s+", "", blk)
    if norm in existing_pems:
        continue
    r_hash = subprocess.run(
        ["openssl", "x509", "-inform", "PEM", "-subject_hash_old", "-noout"],
        input=blk + "\n", text=True, capture_output=True, check=True,
    )
    h = r_hash.stdout.strip()
    assert len(h) == 8, f"Bad subject_hash_old: {h}"
    r_fmt = subprocess.run(
        ["openssl", "x509", "-inform", "PEM", "-text", "-fingerprint"],
        input=blk + "\n", text=True, capture_output=True, check=True,
    )
    idx = 0
    while os.path.exists(os.path.join(cacerts_dir, f"{h}.{idx}")):
        idx += 1
    out_p = os.path.join(cacerts_dir, f"{h}.{idx}")
    open(out_p, "w", encoding="utf-8", newline="\n").write(r_fmt.stdout)
    os.chmod(out_p, 0o644)
    existing_pems.add(norm)
    added += 1

assert os.path.isfile(os.path.join(cacerts_dir, "6187b673.0")), "ISRG Root X1 (6187b673.0) missing!"
total = len(glob.glob(os.path.join(cacerts_dir, "*.[0-9]*")))
print(f"Updated system CA store: added {added} modern Root CAs (total={total}, ISRG Root X1 6187b673.0 verified)")
PY
rm -f "$WORK_DIR/cacert.pem"

# Install TR10RS1 System-as-Root init scripts, fstab, postboot script, and original offline charger animation
echo "Configuring Android 11 System-as-Root init, fstab, USB ConfigFS & offline charger..."
sudo mkdir -p "$ROOTFS/factory" "$ROOTFS/config" "$ROOTFS/logs" "$ROOTFS/data" \
              "$ROOTFS/res/images/charger" "$ROOTFS/res/values/charger" \
              "$PRODUCT_PREFIX/etc/res/images/charger" "$PRODUCT_PREFIX/etc/res/values/charger" \
              "$VENDOR_PREFIX/etc/vintf/manifest"

sudo touch "$VENDOR_PREFIX/etc/device.prop"
sudo chmod 0644 "$VENDOR_PREFIX/etc/device.prop"
sudo rm -f "$VENDOR_PREFIX/etc/vintf/manifest/android.hardware.boot@1.2.xml"

# Original TR10RS1 offline charger animation (both /res and /product/etc/res for Android 11 charger binary)
for chg_root in "$ROOTFS/res" "$PRODUCT_PREFIX/etc/res"; do
  sudo cp "$ROOT_DIR/system_mods/res/images/charger/"*.png "$chg_root/images/charger/"
  sudo cp "$ROOT_DIR/system_mods/res/values/charger/animation.txt" "$chg_root/values/charger/animation.txt"
  sudo chmod 0644 "$chg_root/images/charger/"*.png "$chg_root/values/charger/animation.txt"
done

sudo cp "$ROOT_DIR/system_mods/fstab.TR10RS1_1" "$ROOTFS/fstab.TR10RS1_1"
sudo cp "$ROOT_DIR/system_mods/fstab.TR10RS1_1" "$VENDOR_PREFIX/etc/fstab.TR10RS1_1"
sudo chmod 0640 "$ROOTFS/fstab.TR10RS1_1" "$VENDOR_PREFIX/etc/fstab.TR10RS1_1"
sudo rm -f "$ROOTFS/fstab.bliss_x86_64" "$ROOTFS/fstab.android_x86" "$ROOTFS/fstab.x86" "$ROOTFS/fstab.x86_64"

# Patch init.usb.configfs.rc (at / or /system/etc/init/hw/) for FunctionFS MTP/PTP + TR10RS1 Windows VID/PIDs
for usb_rc in "$ROOTFS/init.usb.configfs.rc" "$SYS_PREFIX/etc/init/hw/init.usb.configfs.rc"; do
  if sudo test -f "$usb_rc" && ! sudo test -L "$usb_rc"; then
    sudo python3 - "$usb_rc" <<'PY'
import sys
p = sys.argv[1]
s = open(p, "r", encoding="utf-8").read()
s = s.replace("functions/mtp.gs0", "functions/ffs.mtp")
s = s.replace("functions/ptp.gs1", "functions/ffs.mtp")
pid_map = [
    ('write /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration "adb"', "0x09ef"),
    ('write /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration "mtp"', "0x0a5e"),
    ('write /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration "mtp_adb"', "0x0a5f"),
    ('write /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration "ptp"', "0x0a60"),
    ('write /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration "ptp_adb"', "0x0a61"),
    ('write /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration "rndis"', "0x0a62"),
    ('write /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration "rndis_adb"', "0x0a63"),
    ('write /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration "midi"', "0x0a64"),
    ('write /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration "midi_adb"', "0x0a65"),
]
for anchor, pid in pid_map:
    if anchor in s:
        s = s.replace(
            anchor,
            f"write /config/usb_gadget/g1/idVendor 0x8087\n    write /config/usb_gadget/g1/idProduct {pid}\n    {anchor}",
            1,
        )
open(p, "w", encoding="utf-8", newline="\n").write(s)
print(f"Patched {p} for FunctionFS MTP/PTP + TR10RS1 0x8087 VID/PIDs")
PY
    sudo chmod 0644 "$usb_rc"
  fi
done

sudo cp "$ROOT_DIR/system_mods/init.tr10rs1_a11.rc" "$ROOTFS/init.tr10rs1_a11.rc"
if ! sudo test -e "$ROOTFS/system/bin/watchdogd" && sudo test -e "$ROOTFS/sbin/watchdogd"; then
  sudo sed -i 's|/system/bin/watchdogd|/sbin/watchdogd|g' "$ROOTFS/init.tr10rs1_a11.rc"
fi
if ! sudo test -e "$ROOTFS/system/bin/charger" && sudo test -e "$ROOTFS/charger"; then
  sudo sed -i 's|/system/bin/charger|/charger|g' "$ROOTFS/init.tr10rs1_a11.rc"
fi
sudo chmod 0750 "$ROOTFS/init.tr10rs1_a11.rc"

sudo cp "$ROOT_DIR/system_mods/tr10rs1_postboot.sh" "$SYS_PREFIX/bin/tr10rs1_postboot.sh"
sudo chmod 0755 "$SYS_PREFIX/bin/tr10rs1_postboot.sh"

# Link /init.TR10RS1_1.rc from Android-x86 11 base init.*.rc and import /init.tr10rs1_a11.rc
BASE_INIT_RC=""
for cand in "$ROOTFS/init.android_x86.rc" "$ROOTFS/init.x86.rc" "$VENDOR_PREFIX/etc/init/hw/init.x86.rc" "$ROOTFS/init.x86_64.rc"; do
  if sudo test -f "$cand"; then
    BASE_INIT_RC="$cand"
    break
  fi
done
[ -n "$BASE_INIT_RC" ] || { echo "Error: base init rc not found in Android 11 rootfs!" >&2; sudo ls -la "$ROOTFS" >&2; exit 1; }
echo "Using base init RC: $BASE_INIT_RC"
sudo cp "$BASE_INIT_RC" "$ROOTFS/init.TR10RS1_1.rc"

# Patch root *.rc files (strip verbose wpa_supplicant -dd, force lz4 ZRAM, disable thermal-daemon)
sudo python3 - "$ROOTFS" "$VENDOR_PREFIX" <<'PY'
import glob, os, sys

roots = sys.argv[1:]
rc_files = []
for r in roots:
    rc_files.extend(glob.glob(os.path.join(r, "*.rc")))
    rc_files.extend(glob.glob(os.path.join(r, "etc", "init", "hw", "*.rc")))

for p in sorted(set(rc_files)):
    if not os.path.isfile(p) or os.path.islink(p):
        continue
    s = open(p, "r", encoding="utf-8", errors="replace").read()
    orig = s
    s = s.replace("wpa_supplicant -dd", "wpa_supplicant")
    s = s.replace("write /sys/block/zram0/comp_algorithm zstd", "write /sys/block/zram0/comp_algorithm lz4")
    s = s.replace("write /config/usb_gadget/g1/functions/mtp.gs0/os_desc/interface.MTP/compatible_id \"MTP\"",
                  "# ffs.mtp used on TR10RS1")
    s = s.replace("write /config/usb_gadget/g1/functions/ptp.gs1/os_desc/interface.MTP/compatible_id \"PTP\"",
                  "# ffs.ptp used on TR10RS1")
    s = s.replace("start thermal-daemon", "# disabled for TR10RS1: start thermal-daemon")
    if s != orig:
        open(p, "w", encoding="utf-8", newline="\n").write(s)
        print(f"Patched RC file: {p}")
PY

if ! sudo grep -q "init.tr10rs1_a11.rc" "$ROOTFS/init.TR10RS1_1.rc"; then
  sudo sh -c "{ printf 'import /init.tr10rs1_a11.rc\n'; cat '$ROOTFS/init.TR10RS1_1.rc'; } > '$ROOTFS/init.TR10RS1_1.rc.tmp' && mv '$ROOTFS/init.TR10RS1_1.rc.tmp' '$ROOTFS/init.TR10RS1_1.rc'"
fi
sudo chmod 0750 "$ROOTFS/init.TR10RS1_1.rc"

for uev in "$ROOTFS/ueventd.android_x86.rc" "$ROOTFS/ueventd.x86.rc" "$VENDOR_PREFIX/ueventd.rc" "$ROOTFS/ueventd.x86_64.rc"; do
  if sudo test -f "$uev" && ! sudo test -f "$ROOTFS/ueventd.TR10RS1_1.rc"; then
    sudo cp "$uev" "$ROOTFS/ueventd.TR10RS1_1.rc"
    sudo chmod 0644 "$ROOTFS/ueventd.TR10RS1_1.rc"
    break
  fi
done

# Patch default.prop / prop.default for open ADB debugging at early boot
for dp in "$ROOTFS/default.prop" "$ROOTFS/prop.default" "$SYS_PREFIX/etc/prop.default"; do
  if sudo test -f "$dp" && ! sudo test -L "$dp"; then
    sudo python3 - "$dp" <<'PY'
import sys
p = sys.argv[1]
overrides = {
    "ro.zygote": "zygote32",
    "ro.secure": "0",
    "ro.adb.secure": "0",
    "ro.debuggable": "1",
    "persist.sys.usb.config": "adb",
    "sys.usb.config": "adb",
    "service.adb.tcp.port": "5555",
    "persist.adb.tcp.port": "5555",
}
seen = set()
out = []
with open(p, "r", encoding="utf-8", errors="replace") as f:
    for line in f:
        s = line.rstrip("\n")
        if s and not s.startswith("#") and "=" in s:
            k, _ = s.split("=", 1)
            if k in overrides:
                out.append(f"{k}={overrides[k]}")
                seen.add(k)
                continue
        out.append(s)
for k, v in overrides.items():
    if k not in seen:
        out.append(f"{k}={v}")
with open(p, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(out) + "\n")
print(f"Patched early-boot ADB & zygote32 props in {p}")
PY
    sudo chmod 0644 "$dp"
  fi
done

echo "=== Top 20 largest directories in Android 11 32-bit rootfs before SquashFS ==="
sudo du -h -d 3 "$ROOTFS" 2>/dev/null | sort -hr | head -n 25 || true

echo "=== Verify core Android 11 32-bit packages & ABI (fail fast if anything critical missing) ==="
has_pkg_dir() {
  local name="$1"
  for pfx in "$SYS_PREFIX" "$PRODUCT_PREFIX" "$SYSEXT_PREFIX"; do
    if sudo test -d "$pfx/priv-app/$name" || sudo test -d "$pfx/app/$name"; then
      echo "  [OK] $name -> $pfx"
      return 0
    fi
  done
  return 1
}
for req_pkg in SystemUI Settings PackageInstaller Launcher3QuickStep SimpleKeyboard webview GmsCore Phonesky; do
  has_pkg_dir "$req_pkg" || { echo "FATAL: Mandatory core Android package missing: $req_pkg" >&2; exit 1; }
done
if ! has_pkg_dir InProcessNetworkStack && ! has_pkg_dir NetworkStack; then
  echo "FATAL: Neither InProcessNetworkStack nor NetworkStack found!" >&2
  exit 1
fi
sudo grep -q '^ro\.product\.cpu\.abi=x86$' "$SYS_PREFIX/build.prop" || { echo "FATAL: ro.product.cpu.abi is not x86!" >&2; exit 1; }
sudo test -s "$SYS_PREFIX/lib/libhoudini.so" && sudo test -x "$SYS_PREFIX/bin/houdini" || { echo "FATAL: Houdini 11 32-bit missing!" >&2; exit 1; }
sudo find "$ROOTFS" -maxdepth 4 -iname "*Launcher*" 2>/dev/null || true

echo "[6/7] Packing fast LZ4-HC (128 KiB blocks) system.sfs into 1920 MiB ext4 system partition (< 2.0 GiB mmcblk0p15)..."
sudo sync
sudo mksquashfs "$ROOTFS" "$WORK_DIR/sys_stage/system.sfs" \
  -comp lz4 -Xhc -b 131072 -no-exports -xattrs -noappend >/dev/null
SFS_BYTES=$(stat -c%s "$WORK_DIR/sys_stage/system.sfs")
LZ4_MAX_BYTES=$((1800 * 1024 * 1024))
if [ "$SFS_BYTES" -gt "$LZ4_MAX_BYTES" ]; then
  echo "LZ4-HC system.sfs ($((SFS_BYTES / 1024 / 1024)) MiB) > 1800 MiB; repacking with fast ZSTD -12 (128 KiB blocks)..."
  sudo rm -f "$WORK_DIR/sys_stage/system.sfs"
  sudo mksquashfs "$ROOTFS" "$WORK_DIR/sys_stage/system.sfs" \
    -comp zstd -Xcompression-level 12 -b 131072 -no-exports -xattrs -noappend >/dev/null
  SFS_BYTES=$(stat -c%s "$WORK_DIR/sys_stage/system.sfs")
fi
ls -lh "$WORK_DIR/sys_stage/system.sfs"

MAX_SFS_BYTES=$((1850 * 1024 * 1024))
if [ "$SFS_BYTES" -gt "$MAX_SFS_BYTES" ]; then
  echo "FATAL: system.sfs ($SFS_BYTES bytes) exceeds 1850 MiB safety limit for 2.0 GiB mmcblk0p15!" >&2
  exit 1
fi
echo "Verified system.sfs size: $((SFS_BYTES / 1024 / 1024)) MiB (fits comfortably inside 1920 MiB ext4 /system)"

if [ "$ROOTFS_MODE" = "ext4" ]; then
  sudo umount "$WORK_DIR/mnt_sys"
  sudo rm -f "$WORK_DIR/system_raw.img"
else
  sudo rm -rf "$WORK_DIR/sfs"
fi

# Build compact 1920 MiB ext4 image (491520 * 4096 = 1.875 GiB, safely < 2.0 GiB mmcblk0p15) containing /system.sfs
sudo mke2fs -t ext4 -d "$WORK_DIR/sys_stage" -L system -m 0 -b 4096 "$WORK_DIR/system_clean.raw" 491520
sudo chmod 0644 "$WORK_DIR/system_clean.raw"
sudo e2fsck -fy "$WORK_DIR/system_clean.raw" || true
rm -rf "$WORK_DIR/sys_stage"

echo "[7/7] Converting system.img to droidboot-compatible Sparse v1.0 + patching Android-x86 11 initrd.img + boot.img..."
python3 "$ROOT_DIR/scripts/raw2simg_droidboot.py" "$WORK_DIR/system_clean.raw" "$RELEASE_DIR/system.img"
rm -f "$WORK_DIR/system_clean.raw"

# Unpack Android-x86 11 initrd.img (auto-detect gzip/zstd/xz compression), patch dynamic TR10RS1 eMMC p15/p16 + silent boot
rm -rf "$WORK_DIR/initrd_mod"
mkdir -p "$WORK_DIR/initrd_mod"
pushd "$WORK_DIR/initrd_mod" >/dev/null
if gzip -t "$WORK_DIR/iso/initrd.img" 2>/dev/null; then
  gzip -dc "$WORK_DIR/iso/initrd.img" | sudo cpio -idmu --no-absolute-filenames >/dev/null 2>&1
elif zstd -t "$WORK_DIR/iso/initrd.img" 2>/dev/null; then
  zstd -dc "$WORK_DIR/iso/initrd.img" | sudo cpio -idmu --no-absolute-filenames >/dev/null 2>&1
elif xz -t "$WORK_DIR/iso/initrd.img" 2>/dev/null; then
  xz -dc "$WORK_DIR/iso/initrd.img" | sudo cpio -idmu --no-absolute-filenames >/dev/null 2>&1
else
  sudo cpio -idmu --no-absolute-filenames < "$WORK_DIR/iso/initrd.img" >/dev/null 2>&1
fi

sudo mkdir -p dev dev/block
sudo python3 - <<'PY'
import re

p = "init"
s = open(p, "r", encoding="utf-8").read()

# Ensure /dev exists and devtmpfs is mounted BEFORE LOG=/dev/null + exec 2>> $LOG
# (Android-x86 11 initrd lacks /dev in CPIO and Kernel 6.6 disables CONFIG_UEVENT_HELPER)
path_anchor = "PATH=/sbin:/bin:/system/bin:/system/xbin; export PATH\n"
assert path_anchor in s, "Android-x86 11 initrd /init PATH anchor not found"
early_dev = (
    path_anchor
    + "\n# TR10RS1: ensure /dev exists & devtmpfs is mounted before exec 2>> /dev/null\n"
    + "/bin/busybox mkdir -p /dev /dev/block /proc /sys /mnt /android /sfs /tmp\n"
    + "/bin/busybox mount -t devtmpfs devtmpfs /dev 2>/dev/null || true\n"
)
s = s.replace(path_anchor, early_dev, 1)

needle = "for device in ${ROOT:-"
assert needle in s, "Android-x86 11 initrd /init ROOT loop needle not found"
inject = (
    "# TR10RS1: auto-detect internal eMMC p15 (system) and p16 (data) regardless of mmcblk index\n"
    "mdev -s 2>/dev/null || true\n"
    "for _p15 in /dev/mmcblk0p15 /dev/mmcblk1p15 /dev/mmcblk2p15 /dev/mmcblk3p15; do\n"
    "\tif [ -b \"$_p15\" ]; then\n"
    "\t\tROOT=\"$_p15\"\n"
    "\t\tDATA=\"${_p15#/dev/}\"\n"
    "\t\tDATA=\"${DATA%p15}p16\"\n"
    "\t\tbreak\n"
    "\tfi\n"
    "done\n"
    + needle
)
s = s.replace(needle, inject, 1)

# Silence boot console spam (Detecting Android-x86, found at, dots)
s = re.sub(r'echo[^\n]*Detecting Android-x86[^\n]*', ': # silenced Detecting Android-x86', s)
s = re.sub(r'echo[^\n]*[Ff]ound at [^\n]*', ': # silenced found at', s)
s = s.replace('echo -n .', ': # silenced dot')
open(p, "w", encoding="utf-8", newline="\n").write(s)
print("Patched Android-x86 11 initrd /init for early devtmpfs + dynamic TR10RS1 eMMC p15/p16 detection + silent boot")
PY
sudo rm -f kernel/x86/microcode/AuthenticAMD.bin
sudo sh -c 'find . | sort | cpio -o -H newc | gzip -9 > ../initrd_patched.img'
popd >/dev/null

ACPI_CPIO="$ROOT_DIR/kernel/acpi/tr10rs1_touch.cpio"
[ -s "$ACPI_CPIO" ] || ACPI_CPIO="$KERNEL_OUT/acpi_override.cpio"
cat "$ACPI_CPIO" "$WORK_DIR/initrd_patched.img" > "$WORK_DIR/ramdisk_combined.img"

# Note: NO cgroup_disable=pressure in cmdline so Android 11 PSI LMKD works properly!
mkbootimg \
  --kernel "$KERNEL_OUT/bzImage" \
  --ramdisk "$WORK_DIR/ramdisk_combined.img" \
  --base 0x80000000 \
  --kernel_offset 0x00008000 \
  --ramdisk_offset 0x02000000 \
  --tags_offset 0x00000100 \
  --pagesize 2048 \
  --cmdline "nokaslr mitigations=off audit=0 nmi_watchdog=0 preempt=full quiet loglevel=0 vt.global_cursor_default=0 reboot=efi,warm security=selinux androidboot.selinux=permissive androidboot.hardware=TR10RS1_1 ROOT=/dev/mmcblk2p15 DATA=mmcblk2p16 SETUPWIZARD=0 androidboot.spid=0000:0000:0000:0007:0000:0007 androidboot.serialno=01234567890123456789 panic=40 i915.modeset=1 i915.enable_psr=0 drm.vblankoffdelay=1 GRALLOC=gbm" \
  --output "$RELEASE_DIR/boot.img"

BOOT_BYTES=$(stat -c%s "$RELEASE_DIR/boot.img")
MAX_BOOT_BYTES=$((23 * 1024 * 1024))
if [ "$BOOT_BYTES" -gt "$MAX_BOOT_BYTES" ]; then
  echo "FATAL: boot.img ($((BOOT_BYTES / 1024 / 1024)) MiB) exceeds 23 MiB safety limit for 24 MiB boot partition!" >&2
  exit 1
fi
echo "Verified boot.img size: $((BOOT_BYTES / 1024)) KiB (fits cleanly in 24 MiB boot partition)"

cp "$ROOT_DIR/flash/partition.tbl" "$RELEASE_DIR/partition.tbl"
cp "$ROOT_DIR/flash/flash_tr10rs1.sh" "$RELEASE_DIR/flash_tr10rs1.sh"
cp "$ROOT_DIR/flash/flash_tr10rs1.bat" "$RELEASE_DIR/flash_tr10rs1.bat"
# Guarantee Windows CRLF (\r\n) on flash_tr10rs1.bat (LF breaks cmd.exe call/goto byte offsets!)
sed -i 's/\r$//; s/$/\r/' "$RELEASE_DIR/flash_tr10rs1.bat"
chmod +x "$RELEASE_DIR/flash_tr10rs1.sh"

pushd "$ROOT_DIR/out" >/dev/null
zip -r -9 "ROM.ANDROID.11.GO.TR10RS1.zip" "ROM_ANDROID_11_GO_TR10RS1"
sha256sum "ROM.ANDROID.11.GO.TR10RS1.zip" > "ROM.ANDROID.11.GO.TR10RS1.zip.sha256"
popd >/dev/null

ls -lh "$ROOT_DIR/out/ROM.ANDROID.11.GO.TR10RS1.zip"
echo "ROM_BUILD_OK"

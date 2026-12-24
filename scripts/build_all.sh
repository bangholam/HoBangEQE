#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
mkdir -p "$DIST_DIR"

if [ -z "${THEOS:-}" ]; then
  echo "[!] Biến môi trường THEOS chưa được thiết lập"
  exit 1
fi

cd "$ROOT_DIR"

if [ -n "${HOBANG_EQE_VERSION:-}" ]; then
  echo "[*] Đặt phiên bản build: $HOBANG_EQE_VERSION"
  python3 - "$HOBANG_EQE_VERSION" <<'PYEOF'
import plistlib, re, sys

ver = sys.argv[1]

with open("control", "r", encoding="utf-8") as f:
    ctrl = f.read()
ctrl = re.sub(r"^Version:.*$", f"Version: {ver}", ctrl, flags=re.MULTILINE)
with open("control", "w", encoding="utf-8", newline="\n") as f:
    f.write(ctrl)

plist_path = "App/Resources/Info.plist"
with open(plist_path, "rb") as f:
    pl = plistlib.load(f)
pl["CFBundleShortVersionString"] = ver
pl["CFBundleVersion"] = ver
with open(plist_path, "wb") as f:
    plistlib.dump(pl, f)
PYEOF
fi

LDID_BIN="$(command -v ldid || find "$THEOS" -name ldid -type f -executable 2>/dev/null | head -n 1 || true)"
echo "[*] Using ldid: ${LDID_BIN:-NOT FOUND}"

echo "=========================================="
echo "[1/2] Biên dịch HoBang EQE bản ROOTLESS (iOS 15-18, arm64e 0x80000002)..."
echo "=========================================="
rm -rf packages .theos Tweak/.theos App/.theos
make clean >/dev/null 2>&1 || true
make package THEOS_PACKAGE_SCHEME=rootless FINALPACKAGE=1

RAW_RL_DEB="$(ls packages/*_iphoneos-arm64.deb | head -n 1)"
STAGE_RL="$(mktemp -d)"
dpkg-deb -R "$RAW_RL_DEB" "$STAGE_RL"

python3 - "$STAGE_RL" <<'PYEOF'
import os, struct, sys

stage = sys.argv[1]
targets = [
    os.path.join(stage, "var/jb/Library/MobileSubstrate/DynamicLibraries/HoBangEQE.dylib"),
    os.path.join(stage, "var/jb/Applications/HoBangEQE.app/HoBangEQE"),
]

for path in targets:
    if not os.path.isfile(path):
        raise RuntimeError(f"Missing binary: {path}")
    data = bytearray(open(path, "rb").read())
    magic, nfat = struct.unpack(">II", data[:8])
    if magic != 0xCAFEBABE:
        raise RuntimeError(f"Not FAT Mach-O: {path}")
    patched = 0
    for i in range(nfat):
        base = 8 + i * 20
        ct, cs, off, sz, align = struct.unpack(">IIIII", data[base:base+20])
        if ct == 0x0100000C and (cs & 0x00FFFFFF) == 0x00000002:
            new_cs = 0x80000002
            struct.pack_into(">I", data, base + 4, new_cs)
            struct.pack_into("<I", data, off + 8, new_cs)
            patched += 1
            print(f"[PATCH] {os.path.basename(path)} SLICE[{i}]: 0x{cs:08x} -> 0x{new_cs:08x}")
    if patched == 0:
        raise RuntimeError(f"No arm64e slice found in {path}")
    with open(path, "wb") as f:
        f.write(data)
PYEOF

if [ -z "$LDID_BIN" ]; then
  echo "[!] Không tìm thấy ldid để ký lại binary!"
  exit 1
fi

"$LDID_BIN" -S "$STAGE_RL/var/jb/Library/MobileSubstrate/DynamicLibraries/HoBangEQE.dylib"
"$LDID_BIN" -S"$ROOT_DIR/App/Entitlements.plist" "$STAGE_RL/var/jb/Applications/HoBangEQE.app/HoBangEQE"

dpkg-deb -Zxz -b "$STAGE_RL" "$DIST_DIR/HoBangEQE_iOS_Rootless_Sileo.deb"
rm -rf "$STAGE_RL"

echo "[*] Kiểm tra nội dung gói Rootless (.deb):"
dpkg-deb -c "$DIST_DIR/HoBangEQE_iOS_Rootless_Sileo.deb"

echo "=========================================="
echo "[2/2] Biên dịch HoBang EQE bản ROOTFUL (iOS 13-14)..."
echo "=========================================="
rm -rf packages .theos Tweak/.theos App/.theos
make clean >/dev/null 2>&1 || true
make package FINALPACKAGE=1
cp packages/*_iphoneos-arm.deb "$DIST_DIR/HoBangEQE_iOS_Rootful_Sileo.deb"

echo "[*] Kiểm tra nội dung gói Rootful (.deb):"
dpkg-deb -c "$DIST_DIR/HoBangEQE_iOS_Rootful_Sileo.deb"

echo "=========================================="
echo "[OK] Đã xuất 2 file .deb cho Sileo tại: $DIST_DIR"
ls -lh "$DIST_DIR"/*.deb

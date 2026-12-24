#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
REPO_DIR="$ROOT_DIR/sileo-repo"
VER="${HOBANG_EQE_VERSION:-1.0.0}"

rm -rf "$REPO_DIR"
mkdir -p "$REPO_DIR/debs" "$REPO_DIR/depictions"

if ! ls "$DIST_DIR"/*.deb >/dev/null 2>&1; then
  echo "[!] Không tìm thấy file .deb trong $DIST_DIR. Hãy chạy scripts/build_all.sh trước."
  exit 1
fi

cp "$DIST_DIR"/*.deb "$REPO_DIR/debs/"
if [ -f "$ROOT_DIR/App/Resources/Icon@3x.png" ]; then
  cp "$ROOT_DIR/App/Resources/Icon@3x.png" "$REPO_DIR/CydiaIcon.png"
fi

cd "$REPO_DIR"

if command -v dpkg-scanpackages >/dev/null 2>&1 && dpkg-scanpackages -m debs > Packages 2>/dev/null && [ -s Packages ]; then
  echo "[*] Đã sinh Packages bằng dpkg-scanpackages"
else
  echo "[*] Sinh Packages bằng python3 + dpkg-deb..."
  python3 - <<'PYEOF'
import glob, hashlib, subprocess

entries = []
for deb in sorted(glob.glob("debs/*.deb")):
    ctrl = subprocess.check_output(["dpkg-deb", "-f", deb]).decode("utf-8").strip()
    data = open(deb, "rb").read()
    size = len(data)
    md5 = hashlib.md5(data).hexdigest()
    sha1 = hashlib.sha1(data).hexdigest()
    sha256 = hashlib.sha256(data).hexdigest()
    block = f"{ctrl}\nFilename: {deb}\nSize: {size}\nMD5sum: {md5}\nSHA1: {sha1}\nSHA256: {sha256}\n"
    entries.append(block)

with open("Packages", "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(entries) + "\n")
PYEOF
fi

gzip -9kc Packages > Packages.gz
bzip2 -9kc Packages > Packages.bz2
xz -9kc Packages > Packages.xz
if command -v zstd >/dev/null 2>&1; then
  zstd -19 -k -f Packages -o Packages.zst
fi

HOBANG_EQE_VERSION="$VER" python3 - <<'PYEOF'
import email.utils, hashlib, os

ver = os.environ.get("HOBANG_EQE_VERSION", "1.0.0")
now = email.utils.formatdate(usegmt=True)
targets = [f for f in ["Packages", "Packages.bz2", "Packages.gz", "Packages.xz", "Packages.zst"] if os.path.isfile(f)]

def section(algo_name, header):
    lines = [f"{header}:"]
    for fn in targets:
        data = open(fn, "rb").read()
        h = hashlib.new(algo_name, data).hexdigest()
        lines.append(f" {h} {len(data):16d} {fn}")
    return "\n".join(lines)

content = "\n".join([
    "Origin: HoBang EQE",
    "Label: HoBang EQE",
    "Suite: stable",
    f"Version: {ver}",
    "Codename: ios",
    f"Date: {now}",
    "Architectures: iphoneos-arm iphoneos-arm64 iphoneos-arm64e",
    "Components: main",
    "Description: HoBang EQE - Kho Sileo chính thức của Hồ Lâm Bằng",
    section("md5", "MD5Sum"),
    section("sha1", "SHA1"),
    section("sha256", "SHA256"),
    section("sha512", "SHA512"),
]) + "\n"

with open("Release", "w", encoding="utf-8", newline="\n") as f:
    f.write(content)
PYEOF

cat > depictions/com.holambang.hobangeqe.json <<EOF
{
  "minVersion": "0.1",
  "headerImage": "",
  "tintColor": "#00E5A3",
  "tabs": [
    {
      "tabname": "Giới thiệu",
      "class": "DepictionStackView",
      "views": [
        {
          "class": "DepictionHeaderView",
          "title": "HoBang EQE v${VER}"
        },
        {
          "class": "DepictionMarkdownView",
          "markdown": "Phần mềm cân chỉnh âm thanh **Parametric EQ 10 băng tần** toàn hệ thống iOS bởi **Hồ Lâm Bằng**.\\n\\n- Biểu đồ đáp tuyến tần số trực tiếp thời gian thực.\\n- 10 băng tần (32 Hz – 16 kHz) chỉnh được Tần số, Gain (±12 dB), Q-Factor, kiểu lọc (Peaking / Low Shelf / High Shelf).\\n- Preamp + Bộ giới hạn chống rè (Soft Limiter).\\n- 7 cấu hình mẫu + lưu/xóa cấu hình cá nhân.\\n- Song ngữ **Tiếng Việt (mặc định)** & **Tiếng Anh**."
        }
      ]
    },
    {
      "tabname": "Phiên bản",
      "class": "DepictionStackView",
      "views": [
        {
          "class": "DepictionSubheaderView",
          "title": "v${VER}"
        },
        {
          "class": "DepictionMarkdownView",
          "markdown": "- Tự động biên dịch & cập nhật liên tục từ mã nguồn GitHub.\\n- Hỗ trợ cả **Rootless (iOS 15–18)** với chuẩn arm64e PAC DA và **Rootful (iOS 13–14)**."
        }
      ]
    }
  ],
  "class": "DepictionTabView"
}
EOF

echo "[OK] Đã tạo Sileo Repo chuẩn APT v${VER}:"
cat Release

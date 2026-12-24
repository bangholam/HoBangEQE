# HoBang EQE

**Tác giả:** Hồ Lâm Bằng  
**Package ID (Sileo):** `com.holambang.hobangeqe`  
**Bundle ID (App):** `com.holambang.hobangeqe.app`  
**Phiên bản:** `1.0.0`

Phần mềm cân chỉnh âm thanh **Parametric EQ 10 băng tần** toàn hệ thống dành cho iOS đã Jailbreak (cài qua Sileo), giao diện Audio Studio hiện đại, hỗ trợ song ngữ **Tiếng Việt (mặc định)** và **Tiếng Anh**.

---

## Tính năng chính
- **10 băng tần Parametric EQ** (`32 Hz` – `16 kHz`) tùy chỉnh được Tần số (`20 Hz – 20 kHz`), Mức tăng (`±12 dB`), Độ rộng (`Q`), Kiểu lọc (`Peaking / Low Shelf / High Shelf`), bật/tắt từng băng tần.
- **Biểu đồ đáp tuyến tần số trực tiếp** theo thời gian thực (`HBEQCurveView`).
- **Preamp (`±12 dB`) + Bộ giới hạn chống rè (Soft Limiter)** bảo vệ đầu ra khỏi méo tiếng khi tăng Bass/Treble cao.
- **Cấu hình mẫu (Presets):** 7 cấu hình tích hợp sẵn + lưu/xóa cấu hình cá nhân.
- **Song ngữ trực tiếp:** Tiếng Việt (mặc định) và Tiếng Anh, chuyển đổi ngay lập tức trong tab Cài đặt.
- **Hỗ trợ cả Rootless (`iphoneos-arm64`) và Rootful (`iphoneos-arm`)** thông qua Theos.

---

## Cấu trúc thư mục
- `Shared/`: Động cơ DSP Biquad C++ thời gian thực (`HBEQDSP.hpp`) và lưu cấu hình JSON + Darwin Notification (`HBEQConfigStore`).
- `Tweak/`: Tweak hook `AudioUnitRender` trên `mediaserverd` & `audiomxd` (`Tweak.mm`, `HoBangEQE.plist`).
- `App/`: Ứng dụng UIKit `HoBangEQE.app` với biểu đồ, thanh trượt dọc 10 band, Presets, Settings và Icon.
- `layout/DEBIAN/`: Script cài đặt `postinst` / `postrm` (tự động cấp quyền, khởi động lại audio daemon và làm mới icon `uicache`).
- `.github/workflows/build.yml`: Workflow tự động build ra 2 file `.deb` (Rootless & Rootful) trên máy ảo macOS của GitHub Actions.

---

## Cách build ra file `.deb` để cài qua Sileo

### Cách 1: Build tự động miễn phí bằng GitHub Actions (khuyên dùng khi dùng Windows)
1. Tạo một repository mới trên GitHub và đẩy toàn bộ thư mục `HoBangEQE` lên nhánh `main`.
2. Vào tab **Actions** trên GitHub -> chọn workflow **Build HoBang EQE (.deb)** -> nhấn **Run workflow**.
3. Sau khi chạy xong (~2–3 phút), tải về artifact **`HoBangEQE-debs`**, bên trong có sẵn 2 file:
   - `HoBangEQE_1.0.0_rootless_arm64.deb` (cho iOS 15+ Rootless: Dopamine, NathanLR, palera1n rootless)
   - `HoBangEQE_1.0.0_rootful_arm.deb` (cho iOS 14 trở xuống Rootful: unc0ver, checkra1n, Taurine)

### Cách 2: Build trực tiếp trên macOS (đã cài Xcode + Theos)
```bash
chmod +x layout/DEBIAN/postinst layout/DEBIAN/postrm

# Build bản Rootless (iphoneos-arm64)
make clean
make package THEOS_PACKAGE_SCHEME=rootless FINALPACKAGE=1

# Build bản Rootful (iphoneos-arm)
make clean
make package FINALPACKAGE=1
```

---

## Lưu ý khi cài đặt
- Tweak can thiệp vào luồng âm thanh toàn hệ thống (`mediaserverd` / `audiomxd`), nên thiết bị iOS cần có sẵn **MobileSubstrate / ElleKit / Substitute** (tự động yêu cầu khi cài qua Sileo).

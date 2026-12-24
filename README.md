# HoBang EQE — Parametric Equalizer 10 băng tần cho iOS Jailbreak

**HoBang EQE** là phần mềm cân chỉnh âm thanh **Parametric EQ 10 băng tần** toàn hệ thống dành cho iPhone đã Jailbreak (cài qua Sileo), thiết kế giao diện Audio Studio hiện đại bởi **Hồ Lâm Bằng**, hỗ trợ song ngữ **Tiếng Việt (mặc định)** và **Tiếng Anh**, và **tự động biên dịch & cập nhật liên tục** ngay khi bạn chỉnh sửa mã nguồn trên GitHub.

---

## Tải bản mới nhất (Luôn tự động cập nhật)

| Nền tảng | Đường dẫn tải trực tiếp (Bản mới nhất) | Cập nhật tự động |
|---|---|---|
| **iOS Rootless (.deb)** *(iOS 15 – 18: Dopamine, palera1n)* | [Tải HoBangEQE_iOS_Rootless_Sileo.deb](https://github.com/bangholam/HoBangEQE/releases/latest/download/HoBangEQE_iOS_Rootless_Sileo.deb) | Thêm nguồn Sileo 1 lần: `https://bangholam.github.io/HoBangEQE/` |
| **iOS Rootful (.deb)** *(iOS 13 – 14: checkra1n, unc0ver, Taurine)* | [Tải HoBangEQE_iOS_Rootful_Sileo.deb](https://github.com/bangholam/HoBangEQE/releases/latest/download/HoBangEQE_iOS_Rootful_Sileo.deb) | Thêm nguồn Sileo 1 lần: `https://bangholam.github.io/HoBangEQE/` |
| **Trang tải nhanh & Thêm Sileo 1 chạm** | https://bangholam.github.io/HoBangEQE/ | Mở trên Safari (iPhone) |

---

## Tính năng nổi bật

- **10 băng tần Parametric EQ** (`32 Hz` – `16 kHz`): chỉnh tự do Tần số (`20 Hz – 20 kHz`), Mức tăng (`±12 dB`), Độ rộng (`Q`), Kiểu lọc (`Peaking / Low Shelf / High Shelf`), bật/tắt từng băng tần.
- **Biểu đồ đáp tuyến tần số trực tiếp** theo thời gian thực (`HBEQCurveView`).
- **Preamp (`±12 dB`) + Bộ giới hạn chống rè (Soft Limiter)** tránh méo tiếng khi tăng Bass/Treble cao.
- **Cấu hình mẫu (Presets):** 7 cấu hình tích hợp sẵn + lưu/xóa cấu hình cá nhân.
- **Song ngữ trực tiếp:** Tiếng Việt (mặc định) và Tiếng Anh, đổi ngôn ngữ ngay trong tab Cài đặt.

---

## Cấu trúc mã nguồn (Chỉnh sửa trực tiếp trên GitHub)

- [`App/`](App/) — Ứng dụng UIKit `HoBangEQE.app` (biểu đồ, thanh trượt dọc 10 band, Presets, Settings, song ngữ `vi`/`en`, Icon).
- [`Tweak/`](Tweak/) — Tweak hook `AudioUnitRender` trên `mediaserverd` & `audiomxd`.
- [`Shared/`](Shared/) — Động cơ DSP Biquad C++ thời gian thực (`HBEQDSP.hpp`) và lưu cấu hình JSON + Darwin Notification (`HBEQConfigStore`).
- [`pages/index.html`](pages/index.html) — Trang tải nhanh & nút **Thêm vào Sileo (1 chạm)**.
- [`scripts/`](scripts/) & [`.github/workflows/build.yml`](.github/workflows/build.yml) — Tự động build lại 2 file `.deb` (Rootless & Rootful), tự tăng số phiên bản (`1.0.X`), cập nhật Release `latest` và **Sileo APT Repo** mỗi khi bạn sửa bất kỳ file nào trên nhánh `main`.

---

## Cách chỉnh sửa & tự động cập nhật lên iPhone

1. Mở bất kỳ file nào trên GitHub (ví dụ trong `App/` hoặc `Tweak/`) → bấm biểu tượng cây bút (**Edit**) để sửa → bấm **Commit changes**.
2. GitHub Actions tự động chạy (~1–2 phút), tự tăng phiên bản (`1.0.X`) và cập nhật cả link tải trực tiếp lẫn nguồn Sileo.
3. **Trên iPhone (Sileo):** Mở Sileo → kéo xuống làm mới nguồn `https://bangholam.github.io/HoBangEQE/` → bấm **Cập nhật (Upgrade)** → Respring!

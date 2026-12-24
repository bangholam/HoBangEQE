#import "HBEQLocalizer.h"
#import "HBEQConfigStore.h"

NSString *const HBEQLanguageChangedNotification = @"HBEQLanguageChangedNotification";

@implementation HBEQLocalizer

+ (NSDictionary<NSString *, NSDictionary<NSString *, NSString *> *> *)translations {
    static NSDictionary *dict = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        dict = @{
            @"vi": @{
                @"app_subtitle": @"Hồ Lâm Bằng • Audio Studio",
                @"status_on": @"ĐANG BẬT",
                @"status_off": @"ĐÃ TẮT",
                @"tab_eq": @"Bộ chỉnh âm",
                @"tab_presets": @"Cấu hình mẫu",
                @"tab_settings": @"Cài đặt",
                @"curve_title": @"Đáp tuyến tần số trực tiếp",
                @"preamp": @"Tiền khuếch đại (Preamp)",
                @"reset_flat": @"Đặt phẳng",
                @"band_inspector": @"Tinh chỉnh băng tần",
                @"band_enabled": @"Bật băng tần này",
                @"freq": @"Tần số",
                @"gain": @"Mức tăng",
                @"q_factor": @"Độ rộng (Q)",
                @"filter_type": @"Kiểu lọc",
                @"type_peaking": @"Chuông (Peak)",
                @"type_lowshelf": @"Dải trầm (Low)",
                @"type_highshelf": @"Dải cao (High)",
                @"builtin_presets": @"Cấu hình có sẵn",
                @"custom_presets": @"Cấu hình của bạn",
                @"save_preset": @"Lưu cấu hình hiện tại",
                @"save_preset_title": @"Lưu cấu hình EQ",
                @"save_preset_msg": @"Nhập tên cho cấu hình âm thanh của bạn:",
                @"preset_placeholder": @"Ví dụ: Nghe tai nghe In-Ear",
                @"cancel": @"Hủy",
                @"save": @"Lưu",
                @"delete": @"Xóa",
                @"no_custom_presets": @"Chưa có cấu hình tự lưu nào. Nhấn nút bên trên để lưu cấu hình hiện tại.",
                @"lang_section": @"Ngôn ngữ hiển thị",
                @"lang_desc": @"Tiếng Việt là ngôn ngữ mặc định. Thay đổi có hiệu lực ngay lập tức.",
                @"audio_section": @"Xử lý âm thanh hệ thống",
                @"limiter_title": @"Bộ giới hạn chống rè (Limiter)",
                @"limiter_desc": @"Tự động làm mượt đỉnh sóng khi tăng Bass/Treble cao để tránh méo tiếng.",
                @"reload_audio": @"Đồng bộ cấu hình xuống hệ thống",
                @"restart_daemon": @"Khởi động lại dịch vụ âm thanh",
                @"reload_ok": @"Đã gửi tín hiệu cập nhật âm thanh!",
                @"restart_msg": @"Đã gửi lệnh khởi động lại mediaserverd / audiomxd. Nếu chưa có tác dụng ngay, hãy thử tắt/mở lại nhạc.",
                @"about_section": @"Thông tin phần mềm",
                @"about_app": @"Tên phần mềm",
                @"about_author": @"Tác giả",
                @"about_version": @"Phiên bản",
                @"about_pkg": @"Mã gói Sileo",
                @"ok": @"Đóng"
            },
            @"en": @{
                @"app_subtitle": @"Hồ Lâm Bằng • Audio Studio",
                @"status_on": @"ACTIVE",
                @"status_off": @"BYPASSED",
                @"tab_eq": @"Equalizer",
                @"tab_presets": @"Presets",
                @"tab_settings": @"Settings",
                @"curve_title": @"Live Frequency Response",
                @"preamp": @"Preamp Gain",
                @"reset_flat": @"Reset Flat",
                @"band_inspector": @"Band Fine-Tuning",
                @"band_enabled": @"Enable this band",
                @"freq": @"Frequency",
                @"gain": @"Gain",
                @"q_factor": @"Q-Factor",
                @"filter_type": @"Filter Type",
                @"type_peaking": @"Peaking",
                @"type_lowshelf": @"Low Shelf",
                @"type_highshelf": @"High Shelf",
                @"builtin_presets": @"Built-in Presets",
                @"custom_presets": @"Your Custom Presets",
                @"save_preset": @"Save Current Configuration",
                @"save_preset_title": @"Save EQ Preset",
                @"save_preset_msg": @"Enter a name for your custom audio preset:",
                @"preset_placeholder": @"e.g. My IEM Tuning",
                @"cancel": @"Cancel",
                @"save": @"Save",
                @"delete": @"Delete",
                @"no_custom_presets": @"No custom presets yet. Tap the button above to save your current tuning.",
                @"lang_section": @"Display Language",
                @"lang_desc": @"Vietnamese is the default language. Changes apply immediately.",
                @"audio_section": @"System Audio Engine",
                @"limiter_title": @"Anti-Clipping Soft Limiter",
                @"limiter_desc": @"Smoothly limits peaks during heavy Bass/Treble boosts to prevent distortion.",
                @"reload_audio": @"Sync Configuration to Engine",
                @"restart_audio": @"Restart Audio Daemons",
                @"restart_daemon": @"Restart Audio Daemons",
                @"reload_ok": @"Audio configuration sync signal sent!",
                @"restart_msg": @"Restart signal sent to mediaserverd / audiomxd. Pause and resume playback if needed.",
                @"about_section": @"About Software",
                @"about_app": @"App Name",
                @"about_author": @"Author",
                @"about_version": @"Version",
                @"about_pkg": @"Package ID",
                @"ok": @"Close"
            }
        };
    });
    return dict;
}

+ (NSString *)currentLanguage {
    NSString *lang = [HBEQConfigStore sharedStore].language;
    return [lang isEqualToString:@"en"] ? @"en" : @"vi";
}

+ (void)setLanguage:(NSString *)language {
    NSString *normalized = [language isEqualToString:@"en"] ? @"en" : @"vi";
    [HBEQConfigStore sharedStore].language = normalized;
    [[HBEQConfigStore sharedStore] saveAndNotify:NO];
    [[NSNotificationCenter defaultCenter] postNotificationName:HBEQLanguageChangedNotification object:nil];
}

+ (NSString *)stringForKey:(NSString *)key {
    NSString *lang = [self currentLanguage];
    NSDictionary *langTable = [self translations][lang];
    NSString *val = langTable[key];
    if (!val) {
        val = [self translations][@"vi"][key] ?: key;
    }
    return val;
}

@end

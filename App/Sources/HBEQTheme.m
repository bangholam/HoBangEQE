#import "HBEQTheme.h"

static UIColor *HBEQColorHex(uint32_t rgb, CGFloat alpha) {
    return [UIColor colorWithRed:((rgb >> 16) & 0xFF) / 255.0
                           green:((rgb >> 8) & 0xFF) / 255.0
                            blue:(rgb & 0xFF) / 255.0
                           alpha:alpha];
}

@implementation HBEQTheme

+ (UIColor *)backgroundColor { return HBEQColorHex(0x0A0E17, 1.0); }
+ (UIColor *)cardColor { return HBEQColorHex(0x131A26, 1.0); }
+ (UIColor *)elevatedColor { return HBEQColorHex(0x1C2536, 1.0); }
+ (UIColor *)borderColor { return HBEQColorHex(0x28354E, 1.0); }
+ (UIColor *)accentColor { return HBEQColorHex(0x00E5A3, 1.0); }
+ (UIColor *)secondaryAccentColor { return HBEQColorHex(0x38BDF8, 1.0); }
+ (UIColor *)warningColor { return HBEQColorHex(0xF59E0B, 1.0); }
+ (UIColor *)dangerColor { return HBEQColorHex(0xFB7185, 1.0); }
+ (UIColor *)textPrimaryColor { return HBEQColorHex(0xF1F5F9, 1.0); }
+ (UIColor *)textSecondaryColor { return HBEQColorHex(0x94A3B8, 1.0); }

+ (void)styleCardView:(UIView *)view cornerRadius:(CGFloat)radius {
    view.backgroundColor = [self cardColor];
    view.layer.cornerRadius = radius;
    view.layer.borderWidth = 1.0;
    view.layer.borderColor = [self borderColor].CGColor;
    view.clipsToBounds = YES;
}

@end

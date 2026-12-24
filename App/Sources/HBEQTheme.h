#import <UIKit/UIKit.h>

@interface HBEQTheme : NSObject
+ (UIColor *)backgroundColor;
+ (UIColor *)cardColor;
+ (UIColor *)elevatedColor;
+ (UIColor *)borderColor;
+ (UIColor *)accentColor;
+ (UIColor *)secondaryAccentColor;
+ (UIColor *)warningColor;
+ (UIColor *)dangerColor;
+ (UIColor *)textPrimaryColor;
+ (UIColor *)textSecondaryColor;
+ (void)styleCardView:(UIView *)view cornerRadius:(CGFloat)radius;
@end

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString *const HBEQLanguageChangedNotification;

#define HBEQStr(key) [HBEQLocalizer stringForKey:(key)]

@interface HBEQLocalizer : NSObject
+ (NSString *)currentLanguage;
+ (void)setLanguage:(NSString *)language;
+ (NSString *)stringForKey:(NSString *)key;
@end

NS_ASSUME_NONNULL_END

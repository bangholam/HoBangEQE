#import <Foundation/Foundation.h>
#import "HBEQTypes.h"

NS_ASSUME_NONNULL_BEGIN

@interface HBEQPreset : NSObject
@property (nonatomic, copy) NSString *presetId;
@property (nonatomic, copy) NSString *nameVi;
@property (nonatomic, copy) NSString *nameEn;
@property (nonatomic, assign) BOOL isBuiltIn;
@property (nonatomic, assign) double preampDb;
@property (nonatomic, copy) NSArray<NSDictionary *> *bandDictionaries;

- (NSString *)localizedNameForLanguage:(NSString *)language;
@end

@interface HBEQConfigStore : NSObject

@property (nonatomic, assign) HBEQStateSpec state;
@property (nonatomic, copy) NSString *language; // @"vi" (default) or @"en"
@property (nonatomic, copy, nullable) NSString *activePresetId;
@property (nonatomic, strong, readonly) NSArray<HBEQPreset *> *builtInPresets;
@property (nonatomic, strong, readonly) NSMutableArray<HBEQPreset *> *customPresets;

+ (instancetype)sharedStore;
- (void)reloadFromDisk;
- (BOOL)saveAndNotify:(BOOL)notifyTweak;
- (void)resetToFlat;
- (void)applyPreset:(HBEQPreset *)preset;
- (void)saveCustomPresetWithName:(NSString *)name;
- (void)deleteCustomPresetAtIndex:(NSUInteger)index;
- (void)postTweakReloadNotification;
- (void)restartAudioDaemons;

+ (HBEQStateSpec)loadStateSpecFromDisk;

@end

NS_ASSUME_NONNULL_END

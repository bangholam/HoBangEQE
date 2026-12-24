#import "HBEQConfigStore.h"
#import <CoreFoundation/CoreFoundation.h>
#import <crt_externs.h>
#import <sys/stat.h>
#import <spawn.h>

@implementation HBEQPreset
- (NSString *)localizedNameForLanguage:(NSString *)language {
    if ([language isEqualToString:@"en"] && self.nameEn.length > 0) {
        return self.nameEn;
    }
    return self.nameVi.length > 0 ? self.nameVi : (self.nameEn ?: @"Preset");
}
@end

@interface HBEQConfigStore ()
@property (nonatomic, strong, readwrite) NSArray<HBEQPreset *> *builtInPresets;
@property (nonatomic, strong, readwrite) NSMutableArray<HBEQPreset *> *customPresets;
@end

@implementation HBEQConfigStore

+ (instancetype)sharedStore {
    static HBEQConfigStore *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[HBEQConfigStore alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _state = HBEQDefaultStateSpec();
        _language = @"vi";
        _customPresets = [NSMutableArray array];
        [self buildDefaultPresets];
        [self reloadFromDisk];
    }
    return self;
}

+ (NSString *)configPath {
    return @HBEQ_PREF_PATH;
}

- (HBEQPreset *)makeBuiltIn:(NSString *)pid vi:(NSString *)vi en:(NSString *)en preamp:(double)preamp gains:(NSArray<NSNumber *> *)gains {
    static const double kFreqs[HBEQ_MAX_BANDS] = {32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000};
    HBEQPreset *p = [[HBEQPreset alloc] init];
    p.presetId = pid;
    p.nameVi = vi;
    p.nameEn = en;
    p.isBuiltIn = YES;
    p.preampDb = preamp;
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:HBEQ_MAX_BANDS];
    for (int i = 0; i < HBEQ_MAX_BANDS; ++i) {
        NSInteger type = (i == 0) ? HBEQFilterLowShelf : ((i == HBEQ_MAX_BANDS - 1) ? HBEQFilterHighShelf : HBEQFilterPeaking);
        double q = (i == 0 || i == HBEQ_MAX_BANDS - 1) ? 0.707 : 1.41;
        double gain = (i < (int)gains.count) ? gains[i].doubleValue : 0.0;
        [arr addObject:@{
            @"enabled": @YES,
            @"type": @(type),
            @"freq": @(kFreqs[i]),
            @"gainDb": @(gain),
            @"q": @(q)
        }];
    }
    p.bandDictionaries = arr;
    return p;
}

- (void)buildDefaultPresets {
    self.builtInPresets = @[
        [self makeBuiltIn:@"flat" vi:@"Cân bằng (Flat)" en:@"Flat (Neutral)" preamp:0.0
                    gains:@[@0, @0, @0, @0, @0, @0, @0, @0, @0, @0]],
        [self makeBuiltIn:@"bass_boost" vi:@"Tăng Bass Sâu" en:@"Deep Bass Boost" preamp:-3.5
                    gains:@[@6.5, @5.5, @3.5, @1.0, @0, @0, @0.5, @1.0, @1.5, @1.0]],
        [self makeBuiltIn:@"vocal" vi:@"Nổi bật Giọng hát" en:@"Vocal Clarity" preamp:-2.0
                    gains:@[@-2.0, @-1.5, @0, @1.5, @2.5, @3.5, @4.0, @3.0, @1.5, @0.5]],
        [self makeBuiltIn:@"studio" vi:@"Phòng thu (Reference)" en:@"Studio Reference" preamp:-1.5
                    gains:@[@2.0, @1.5, @0.5, @-0.5, @0, @0.5, @1.5, @2.0, @2.5, @2.0]],
        [self makeBuiltIn:@"edm" vi:@"Nhạc Sôi động / EDM" en:@"EDM / Club" preamp:-4.0
                    gains:@[@6.0, @5.0, @2.5, @0, @-1.5, @0, @1.5, @3.5, @4.5, @4.0]],
        [self makeBuiltIn:@"warm" vi:@"Âm thanh Ấm áp" en:@"Warm Acoustic" preamp:-2.0
                    gains:@[@3.0, @2.5, @2.0, @1.0, @0.5, @0, @-0.5, @-1.0, @0.5, @1.0]],
        [self makeBuiltIn:@"deharsh" vi:@"Giảm chói gắt" en:@"Smooth / De-Harsh" preamp:-1.0
                    gains:@[@1.5, @1.0, @0.5, @0, @0, @-1.0, @-2.5, @-3.0, @-1.5, @0.5]]
    ];
}

+ (HBEQStateSpec)stateSpecFromDictionary:(NSDictionary *)dict {
    HBEQStateSpec spec = HBEQDefaultStateSpec();
    if (![dict isKindOfClass:[NSDictionary class]]) {
        return spec;
    }
    if (dict[@"enabled"]) spec.enabled = [dict[@"enabled"] boolValue];
    if (dict[@"limiterEnabled"]) spec.limiterEnabled = [dict[@"limiterEnabled"] boolValue];
    if (dict[@"preampDb"]) spec.preampDb = [dict[@"preampDb"] doubleValue];

    NSArray *bands = dict[@"bands"];
    if ([bands isKindOfClass:[NSArray class]] && bands.count > 0) {
        spec.bandCount = (int32_t)MIN(bands.count, HBEQ_MAX_BANDS);
        for (int i = 0; i < spec.bandCount; ++i) {
            NSDictionary *b = bands[i];
            if (![b isKindOfClass:[NSDictionary class]]) continue;
            if (b[@"enabled"]) spec.bands[i].enabled = [b[@"enabled"] boolValue];
            if (b[@"type"]) spec.bands[i].type = (HBEQFilterType)[b[@"type"] integerValue];
            if (b[@"freq"]) spec.bands[i].freq = [b[@"freq"] doubleValue];
            if (b[@"gainDb"]) spec.bands[i].gainDb = [b[@"gainDb"] doubleValue];
            if (b[@"q"]) spec.bands[i].q = [b[@"q"] doubleValue];
        }
    }
    return spec;
}

+ (HBEQStateSpec)loadStateSpecFromDisk {
    NSData *data = [NSData dataWithContentsOfFile:[self configPath]];
    if (!data) {
        return HBEQDefaultStateSpec();
    }
    NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    return [self stateSpecFromDictionary:dict];
}

- (void)reloadFromDisk {
    NSData *data = [NSData dataWithContentsOfFile:[HBEQConfigStore configPath]];
    if (!data) {
        self.state = HBEQDefaultStateSpec();
        self.language = @"vi";
        self.activePresetId = @"flat";
        return;
    }
    NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![dict isKindOfClass:[NSDictionary class]]) return;

    self.state = [HBEQConfigStore stateSpecFromDictionary:dict];
    NSString *lang = dict[@"language"];
    if ([lang isEqualToString:@"en"] || [lang isEqualToString:@"vi"]) {
        self.language = lang;
    } else {
        self.language = @"vi";
    }
    self.activePresetId = [dict[@"activePresetId"] isKindOfClass:[NSString class]] ? dict[@"activePresetId"] : nil;

    [self.customPresets removeAllObjects];
    NSArray *customArr = dict[@"customPresets"];
    if ([customArr isKindOfClass:[NSArray class]]) {
        for (NSDictionary *item in customArr) {
            if (![item isKindOfClass:[NSDictionary class]]) continue;
            HBEQPreset *p = [[HBEQPreset alloc] init];
            p.presetId = item[@"id"] ?: [[NSUUID UUID] UUIDString];
            p.nameVi = item[@"name"] ?: @"Preset";
            p.nameEn = p.nameVi;
            p.isBuiltIn = NO;
            p.preampDb = [item[@"preampDb"] doubleValue];
            p.bandDictionaries = [item[@"bands"] isKindOfClass:[NSArray class]] ? item[@"bands"] : @[];
            [self.customPresets addObject:p];
        }
    }
}

- (NSArray<NSDictionary *> *)serializeCurrentBands {
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:self.state.bandCount];
    for (int i = 0; i < self.state.bandCount; ++i) {
        HBEQBandSpec b = self.state.bands[i];
        [arr addObject:@{
            @"enabled": @(b.enabled),
            @"type": @(b.type),
            @"freq": @(b.freq),
            @"gainDb": @(b.gainDb),
            @"q": @(b.q)
        }];
    }
    return arr;
}

- (BOOL)saveAndNotify:(BOOL)notifyTweak {
    NSMutableArray *customArr = [NSMutableArray arrayWithCapacity:self.customPresets.count];
    for (HBEQPreset *p in self.customPresets) {
        [customArr addObject:@{
            @"id": p.presetId ?: @"",
            @"name": p.nameVi ?: @"Custom",
            @"preampDb": @(p.preampDb),
            @"bands": p.bandDictionaries ?: @[]
        }];
    }

    NSMutableDictionary *payload = [NSMutableDictionary dictionaryWithDictionary:@{
        @"enabled": @(self.state.enabled),
        @"limiterEnabled": @(self.state.limiterEnabled),
        @"preampDb": @(self.state.preampDb),
        @"language": self.language ?: @"vi",
        @"bands": [self serializeCurrentBands],
        @"customPresets": customArr
    }];
    if (self.activePresetId) {
        payload[@"activePresetId"] = self.activePresetId;
    }

    NSString *path = [HBEQConfigStore configPath];
    NSString *dir = [path stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];

    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:payload options:NSJSONWritingPrettyPrinted error:nil];
    if (!jsonData) return NO;

    BOOL ok = [jsonData writeToFile:path options:NSDataWritingAtomic error:nil];
    if (ok) {
        chmod(path.UTF8String, 0644);
        if (notifyTweak) {
            [self postTweakReloadNotification];
        }
    }
    return ok;
}

- (void)resetToFlat {
    HBEQStateSpec s = HBEQDefaultStateSpec();
    s.enabled = self.state.enabled;
    s.limiterEnabled = self.state.limiterEnabled;
    self.state = s;
    self.activePresetId = @"flat";
    [self saveAndNotify:YES];
}

- (void)applyPreset:(HBEQPreset *)preset {
    if (!preset) return;
    HBEQStateSpec s = self.state;
    s.preampDb = preset.preampDb;
    NSArray *bands = preset.bandDictionaries;
    s.bandCount = (int32_t)MIN(bands.count, HBEQ_MAX_BANDS);
    for (int i = 0; i < s.bandCount; ++i) {
        NSDictionary *b = bands[i];
        s.bands[i].enabled = [b[@"enabled"] boolValue];
        s.bands[i].type = (HBEQFilterType)[b[@"type"] integerValue];
        s.bands[i].freq = [b[@"freq"] doubleValue];
        s.bands[i].gainDb = [b[@"gainDb"] doubleValue];
        s.bands[i].q = [b[@"q"] doubleValue];
    }
    self.state = s;
    self.activePresetId = preset.presetId;
    [self saveAndNotify:YES];
}

- (void)saveCustomPresetWithName:(NSString *)name {
    NSString *trimmed = [name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) return;

    HBEQPreset *p = [[HBEQPreset alloc] init];
    p.presetId = [[NSUUID UUID] UUIDString];
    p.nameVi = trimmed;
    p.nameEn = trimmed;
    p.isBuiltIn = NO;
    p.preampDb = self.state.preampDb;
    p.bandDictionaries = [self serializeCurrentBands];
    [self.customPresets addObject:p];
    self.activePresetId = p.presetId;
    [self saveAndNotify:NO];
}

- (void)deleteCustomPresetAtIndex:(NSUInteger)index {
    if (index >= self.customPresets.count) return;
    HBEQPreset *target = self.customPresets[index];
    if ([self.activePresetId isEqualToString:target.presetId]) {
        self.activePresetId = nil;
    }
    [self.customPresets removeObjectAtIndex:index];
    [self saveAndNotify:NO];
}

- (void)postTweakReloadNotification {
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        CFSTR(HBEQ_RELOAD_NOTIFICATION),
        NULL,
        NULL,
        true
    );
}

- (void)restartAudioDaemons {
    pid_t pid;
    char **env = *_NSGetEnviron();
    const char *args1[] = {"killall", "-9", "mediaserverd", NULL};
    const char *args2[] = {"killall", "-9", "audiomxd", NULL};
    posix_spawnp(&pid, "killall", NULL, NULL, (char *const *)args1, env);
    posix_spawnp(&pid, "killall", NULL, NULL, (char *const *)args2, env);
}

@end

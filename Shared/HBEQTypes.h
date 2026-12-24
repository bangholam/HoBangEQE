#ifndef HBEQ_TYPES_H
#define HBEQ_TYPES_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define HBEQ_MAX_BANDS 10
#define HBEQ_MAX_CHANNELS 8

#define HBEQ_PREF_PATH "/var/mobile/Library/Preferences/com.holambang.hobangeqe.json"
#define HBEQ_RELOAD_NOTIFICATION "com.holambang.hobangeqe.reload"

typedef enum : int32_t {
    HBEQFilterPeaking = 0,
    HBEQFilterLowShelf = 1,
    HBEQFilterHighShelf = 2
} HBEQFilterType;

typedef struct {
    bool enabled;
    HBEQFilterType type;
    double freq;
    double gainDb;
    double q;
} HBEQBandSpec;

typedef struct {
    bool enabled;
    bool limiterEnabled;
    double preampDb;
    int32_t bandCount;
    HBEQBandSpec bands[HBEQ_MAX_BANDS];
} HBEQStateSpec;

static inline HBEQStateSpec HBEQDefaultStateSpec(void) {
    static const double kDefaultFreqs[HBEQ_MAX_BANDS] = {
        32.0, 64.0, 125.0, 250.0, 500.0,
        1000.0, 2000.0, 4000.0, 8000.0, 16000.0
    };
    HBEQStateSpec spec;
    spec.enabled = true;
    spec.limiterEnabled = true;
    spec.preampDb = 0.0;
    spec.bandCount = HBEQ_MAX_BANDS;
    for (int i = 0; i < HBEQ_MAX_BANDS; ++i) {
        spec.bands[i].enabled = true;
        spec.bands[i].type = (i == 0) ? HBEQFilterLowShelf : ((i == HBEQ_MAX_BANDS - 1) ? HBEQFilterHighShelf : HBEQFilterPeaking);
        spec.bands[i].freq = kDefaultFreqs[i];
        spec.bands[i].gainDb = 0.0;
        spec.bands[i].q = (i == 0 || i == HBEQ_MAX_BANDS - 1) ? 0.707 : 1.41;
    }
    return spec;
}

#ifdef __cplusplus
}
#endif

#endif /* HBEQ_TYPES_H */

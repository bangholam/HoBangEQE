#ifndef HBEQ_DSP_HPP
#define HBEQ_DSP_HPP

#include "HBEQTypes.h"
#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstring>

namespace hbeq {

struct BiquadCoeffs {
    double b0 = 1.0;
    double b1 = 0.0;
    double b2 = 0.0;
    double a1 = 0.0;
    double a2 = 0.0;
    bool bypass = true;
};

struct BiquadBank {
    bool enabled = false;
    bool limiterEnabled = true;
    float preampLinear = 1.0f;
    double sampleRate = 48000.0;
    int32_t bandCount = HBEQ_MAX_BANDS;
    BiquadCoeffs coeffs[HBEQ_MAX_BANDS];
};

inline BiquadCoeffs computeBiquad(const HBEQBandSpec &band, double sampleRate) {
    BiquadCoeffs c;
    if (!band.enabled || std::fabs(band.gainDb) < 0.01 || sampleRate <= 1000.0) {
        c.bypass = true;
        return c;
    }

    const double fs = sampleRate;
    const double fc = std::clamp(band.freq, 20.0, fs * 0.45);
    const double q = std::clamp(band.q, 0.1, 18.0);
    const double gainDb = std::clamp(band.gainDb, -24.0, 24.0);

    const double A = std::pow(10.0, gainDb / 40.0);
    const double w0 = 2.0 * M_PI * fc / fs;
    const double cosW0 = std::cos(w0);
    const double sinW0 = std::sin(w0);

    double b0 = 1.0, b1 = 0.0, b2 = 0.0;
    double a0 = 1.0, a1 = 0.0, a2 = 0.0;

    if (band.type == HBEQFilterLowShelf) {
        const double alpha = sinW0 / (2.0 * q);
        const double twoSqrtAAlpha = 2.0 * std::sqrt(A) * alpha;
        b0 = A * ((A + 1.0) - (A - 1.0) * cosW0 + twoSqrtAAlpha);
        b1 = 2.0 * A * ((A - 1.0) - (A + 1.0) * cosW0);
        b2 = A * ((A + 1.0) - (A - 1.0) * cosW0 - twoSqrtAAlpha);
        a0 = (A + 1.0) + (A - 1.0) * cosW0 + twoSqrtAAlpha;
        a1 = -2.0 * ((A - 1.0) + (A + 1.0) * cosW0);
        a2 = (A + 1.0) + (A - 1.0) * cosW0 - twoSqrtAAlpha;
    } else if (band.type == HBEQFilterHighShelf) {
        const double alpha = sinW0 / (2.0 * q);
        const double twoSqrtAAlpha = 2.0 * std::sqrt(A) * alpha;
        b0 = A * ((A + 1.0) + (A - 1.0) * cosW0 + twoSqrtAAlpha);
        b1 = -2.0 * A * ((A - 1.0) + (A + 1.0) * cosW0);
        b2 = A * ((A + 1.0) + (A - 1.0) * cosW0 - twoSqrtAAlpha);
        a0 = (A + 1.0) - (A - 1.0) * cosW0 + twoSqrtAAlpha;
        a1 = 2.0 * ((A - 1.0) - (A + 1.0) * cosW0);
        a2 = (A + 1.0) - (A - 1.0) * cosW0 - twoSqrtAAlpha;
    } else {
        const double alpha = sinW0 / (2.0 * q);
        b0 = 1.0 + alpha * A;
        b1 = -2.0 * cosW0;
        b2 = 1.0 - alpha * A;
        a0 = 1.0 + alpha / A;
        a1 = -2.0 * cosW0;
        a2 = 1.0 - alpha / A;
    }

    if (std::fabs(a0) < 1e-12) {
        c.bypass = true;
        return c;
    }

    c.b0 = b0 / a0;
    c.b1 = b1 / a0;
    c.b2 = b2 / a0;
    c.a1 = a1 / a0;
    c.a2 = a2 / a0;
    c.bypass = false;
    return c;
}

inline void buildBank(const HBEQStateSpec &spec, double sampleRate, BiquadBank &outBank) {
    outBank.enabled = spec.enabled;
    outBank.limiterEnabled = spec.limiterEnabled;
    const double clampedPreamp = std::clamp(spec.preampDb, -24.0, 24.0);
    outBank.preampLinear = static_cast<float>(std::pow(10.0, clampedPreamp / 20.0));
    outBank.sampleRate = sampleRate > 1000.0 ? sampleRate : 48000.0;
    outBank.bandCount = std::clamp(spec.bandCount, 0, HBEQ_MAX_BANDS);
    for (int i = 0; i < outBank.bandCount; ++i) {
        outBank.coeffs[i] = computeBiquad(spec.bands[i], outBank.sampleRate);
    }
}

inline double computeMagnitudeDb(const HBEQStateSpec &spec, double freq, double sampleRate = 48000.0) {
    if (!spec.enabled) {
        return 0.0;
    }
    BiquadBank bank;
    buildBank(spec, sampleRate, bank);
    const double w = 2.0 * M_PI * std::clamp(freq, 10.0, sampleRate * 0.49) / sampleRate;
    const double cosW = std::cos(w);
    const double sinW = std::sin(w);
    const double cos2W = std::cos(2.0 * w);
    const double sin2W = std::sin(2.0 * w);

    double totalDb = std::clamp(spec.preampDb, -24.0, 24.0);
    for (int i = 0; i < bank.bandCount; ++i) {
        const BiquadCoeffs &c = bank.coeffs[i];
        if (c.bypass) continue;
        const double numRe = c.b0 + c.b1 * cosW + c.b2 * cos2W;
        const double numIm = -c.b1 * sinW - c.b2 * sin2W;
        const double denRe = 1.0 + c.a1 * cosW + c.a2 * cos2W;
        const double denIm = -c.a1 * sinW - c.a2 * sin2W;
        const double numMagSq = numRe * numRe + numIm * numIm;
        const double denMagSq = std::max(denRe * denRe + denIm * denIm, 1e-18);
        totalDb += 10.0 * std::log10(std::max(numMagSq / denMagSq, 1e-18));
    }
    return totalDb;
}

class RealtimeEQEngine {
public:
    RealtimeEQEngine() {
        HBEQStateSpec def = HBEQDefaultStateSpec();
        def.enabled = true;
        spec_ = def;
        buildBank(def, 48000.0, banks_[0]);
        buildBank(def, 48000.0, banks_[1]);
        resetStates();
    }

    // Called from non-realtime notification thread
    void updateSpec(const HBEQStateSpec &newSpec, double sampleRate = 48000.0) {
        spec_ = newSpec;
        const uint32_t current = activeIndex_.load(std::memory_order_acquire);
        const uint32_t next = 1u - current;
        buildBank(newSpec, sampleRate, banks_[next]);
        activeIndex_.store(next, std::memory_order_release);
    }

    const HBEQStateSpec &currentSpec() const { return spec_; }

    void resetStates() {
        std::memset(z1_, 0, sizeof(z1_));
        std::memset(z2_, 0, sizeof(z2_));
    }

    inline float softLimit(float x) const {
        if (x > 0.95f || x < -0.95f) {
            return std::tanh(x);
        }
        return x;
    }

    // Real-time safe float processing
    void processFloatBuffer(float *data, uint32_t frameCount, uint32_t channelCount, uint32_t channelIndex, bool interleaved) {
        const BiquadBank &bank = banks_[activeIndex_.load(std::memory_order_acquire)];
        if (!bank.enabled || !data || frameCount == 0) return;
        const uint32_t ch = std::min<uint32_t>(channelIndex, HBEQ_MAX_CHANNELS - 1);
        const uint32_t stride = interleaved ? std::max<uint32_t>(channelCount, 1u) : 1u;

        for (uint32_t n = 0; n < frameCount; ++n) {
            double x = static_cast<double>(data[n * stride]) * bank.preampLinear;
            for (int b = 0; b < bank.bandCount; ++b) {
                const BiquadCoeffs &c = bank.coeffs[b];
                if (c.bypass) continue;
                const double y = c.b0 * x + z1_[ch][b];
                z1_[ch][b] = c.b1 * x - c.a1 * y + z2_[ch][b];
                z2_[ch][b] = c.b2 * x - c.a2 * y;
                x = y;
            }
            float out = static_cast<float>(x);
            if (bank.limiterEnabled) {
                out = softLimit(out);
            }
            data[n * stride] = out;
        }
    }

    // Real-time safe int16 processing
    void processInt16Buffer(int16_t *data, uint32_t frameCount, uint32_t channelCount, uint32_t channelIndex, bool interleaved) {
        const BiquadBank &bank = banks_[activeIndex_.load(std::memory_order_acquire)];
        if (!bank.enabled || !data || frameCount == 0) return;
        const uint32_t ch = std::min<uint32_t>(channelIndex, HBEQ_MAX_CHANNELS - 1);
        const uint32_t stride = interleaved ? std::max<uint32_t>(channelCount, 1u) : 1u;

        for (uint32_t n = 0; n < frameCount; ++n) {
            double x = (static_cast<double>(data[n * stride]) / 32768.0) * bank.preampLinear;
            for (int b = 0; b < bank.bandCount; ++b) {
                const BiquadCoeffs &c = bank.coeffs[b];
                if (c.bypass) continue;
                const double y = c.b0 * x + z1_[ch][b];
                z1_[ch][b] = c.b1 * x - c.a1 * y + z2_[ch][b];
                z2_[ch][b] = c.b2 * x - c.a2 * y;
                x = y;
            }
            float out = static_cast<float>(x);
            if (bank.limiterEnabled) {
                out = softLimit(out);
            }
            const long scaled = std::lround(std::clamp(out, -1.0f, 1.0f) * 32767.0f);
            data[n * stride] = static_cast<int16_t>(std::clamp(scaled, -32768L, 32767L));
        }
    }

    double currentSampleRate() const {
        return banks_[activeIndex_.load(std::memory_order_acquire)].sampleRate;
    }

private:
    BiquadBank banks_[2];
    std::atomic<uint32_t> activeIndex_{0};
    HBEQStateSpec spec_;
    double z1_[HBEQ_MAX_CHANNELS][HBEQ_MAX_BANDS];
    double z2_[HBEQ_MAX_CHANNELS][HBEQ_MAX_BANDS];
};

} // namespace hbeq

#endif /* HBEQ_DSP_HPP */

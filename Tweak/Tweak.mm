#import <AudioToolbox/AudioToolbox.h>
#import <CoreFoundation/CoreFoundation.h>
#import <Foundation/Foundation.h>
#import <os/lock.h>
#import <substrate.h>

#include "HBEQConfigStore.h"
#include "HBEQDSP.hpp"
#include <atomic>

namespace {

constexpr size_t kMaxTrackedUnits = 16;

struct TrackedUnit {
    std::atomic<AudioUnit> unit{nullptr};
    double sampleRate = 48000.0;
    AudioStreamBasicDescription asbd{};
    bool validFormat = false;
    hbeq::RealtimeEQEngine engine;
};

TrackedUnit gUnits[kMaxTrackedUnits];
os_unfair_lock gUnitTableLock = OS_UNFAIR_LOCK_INIT;
os_unfair_lock gSpecLock = OS_UNFAIR_LOCK_INIT;
HBEQStateSpec gGlobalSpec = HBEQDefaultStateSpec();

OSStatus (*orig_AudioUnitRender)(
    AudioUnit inUnit,
    AudioUnitRenderActionFlags *ioActionFlags,
    const AudioTimeStamp *inTimeStamp,
    UInt32 inBusNumber,
    UInt32 inNumberFrames,
    AudioBufferList *ioData
) = nullptr;

TrackedUnit *findOrCreateTrackedUnit(AudioUnit inUnit) {
    for (size_t i = 0; i < kMaxTrackedUnits; ++i) {
        if (gUnits[i].unit.load(std::memory_order_acquire) == inUnit) {
            return &gUnits[i];
        }
    }

    if (!os_unfair_lock_trylock(&gUnitTableLock)) {
        return nullptr;
    }

    TrackedUnit *slot = nullptr;
    for (size_t i = 0; i < kMaxTrackedUnits; ++i) {
        if (gUnits[i].unit.load(std::memory_order_relaxed) == inUnit) {
            slot = &gUnits[i];
            break;
        }
        if (!slot && gUnits[i].unit.load(std::memory_order_relaxed) == nullptr) {
            slot = &gUnits[i];
        }
    }

    if (slot && slot->unit.load(std::memory_order_relaxed) == nullptr) {
        AudioStreamBasicDescription asbd{};
        UInt32 size = sizeof(asbd);
        OSStatus propStatus = AudioUnitGetProperty(
            inUnit,
            kAudioUnitProperty_StreamFormat,
            kAudioUnitScope_Output,
            0,
            &asbd,
            &size
        );
        if (propStatus == noErr && asbd.mFormatID == kAudioFormatLinearPCM && asbd.mSampleRate >= 8000.0) {
            slot->asbd = asbd;
            slot->sampleRate = asbd.mSampleRate;
            slot->validFormat = true;
            os_unfair_lock_lock(&gSpecLock);
            HBEQStateSpec specCopy = gGlobalSpec;
            os_unfair_lock_unlock(&gSpecLock);
            slot->engine.resetStates();
            slot->engine.updateSpec(specCopy, asbd.mSampleRate);
            slot->unit.store(inUnit, std::memory_order_release);
        } else {
            slot = nullptr;
        }
    }

    os_unfair_lock_unlock(&gUnitTableLock);
    return slot;
}

void reloadConfigFromDisk() {
    @autoreleasepool {
        HBEQStateSpec loaded = [HBEQConfigStore loadStateSpecFromDisk];
        os_unfair_lock_lock(&gSpecLock);
        gGlobalSpec = loaded;
        os_unfair_lock_unlock(&gSpecLock);

        for (size_t i = 0; i < kMaxTrackedUnits; ++i) {
            if (gUnits[i].unit.load(std::memory_order_acquire) != nullptr && gUnits[i].validFormat) {
                gUnits[i].engine.updateSpec(loaded, gUnits[i].sampleRate);
            }
        }
    }
}

void darwinReloadCallback(
    CFNotificationCenterRef center,
    void *observer,
    CFNotificationName name,
    const void *object,
    CFDictionaryRef userInfo
) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        reloadConfigFromDisk();
    });
}

OSStatus hooked_AudioUnitRender(
    AudioUnit inUnit,
    AudioUnitRenderActionFlags *ioActionFlags,
    const AudioTimeStamp *inTimeStamp,
    UInt32 inBusNumber,
    UInt32 inNumberFrames,
    AudioBufferList *ioData
) {
    OSStatus status = orig_AudioUnitRender(inUnit, ioActionFlags, inTimeStamp, inBusNumber, inNumberFrames, ioData);
    if (status != noErr || !ioData || inNumberFrames == 0 || inBusNumber != 0) {
        return status;
    }
    if (ioActionFlags && (*ioActionFlags & kAudioUnitRenderAction_PreRender)) {
        return status;
    }

    TrackedUnit *tracked = findOrCreateTrackedUnit(inUnit);
    if (!tracked || !tracked->validFormat) {
        return status;
    }

    const AudioStreamBasicDescription &asbd = tracked->asbd;
    const bool isFloat32 = (asbd.mFormatFlags & kAudioFormatFlagIsFloat) && (asbd.mBitsPerChannel == 32);
    const bool isInt16 = (asbd.mFormatFlags & kAudioFormatFlagIsSignedInteger) && (asbd.mBitsPerChannel == 16);
    if (!isFloat32 && !isInt16) {
        return status;
    }

    const bool isNonInterleaved = (asbd.mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0;
    const UInt32 numBuffers = ioData->mNumberBuffers;

    if (isNonInterleaved || numBuffers > 1) {
        for (UInt32 b = 0; b < numBuffers; ++b) {
            AudioBuffer &buf = ioData->mBuffers[b];
            if (!buf.mData || buf.mDataByteSize == 0) continue;
            if (isFloat32) {
                tracked->engine.processFloatBuffer(
                    static_cast<float *>(buf.mData),
                    inNumberFrames,
                    1,
                    b,
                    false
                );
            } else {
                tracked->engine.processInt16Buffer(
                    static_cast<int16_t *>(buf.mData),
                    inNumberFrames,
                    1,
                    b,
                    false
                );
            }
        }
    } else if (numBuffers == 1) {
        AudioBuffer &buf = ioData->mBuffers[0];
        if (buf.mData && buf.mDataByteSize > 0) {
            const UInt32 channels = buf.mNumberChannels > 0 ? buf.mNumberChannels : asbd.mChannelsPerFrame;
            for (UInt32 ch = 0; ch < channels && ch < HBEQ_MAX_CHANNELS; ++ch) {
                if (isFloat32) {
                    float *base = static_cast<float *>(buf.mData) + ch;
                    tracked->engine.processFloatBuffer(base, inNumberFrames, channels, ch, true);
                } else {
                    int16_t *base = static_cast<int16_t *>(buf.mData) + ch;
                    tracked->engine.processInt16Buffer(base, inNumberFrames, channels, ch, true);
                }
            }
        }
    }

    return status;
}

} // namespace

__attribute__((constructor))
static void HoBangEQEInit(void) {
    reloadConfigFromDisk();

    CFNotificationCenterAddObserver(
        CFNotificationCenterGetDarwinNotifyCenter(),
        nullptr,
        darwinReloadCallback,
        CFSTR(HBEQ_RELOAD_NOTIFICATION),
        nullptr,
        CFNotificationSuspensionBehaviorDeliverImmediately
    );

    MSHookFunction(
        (void *)AudioUnitRender,
        (void *)hooked_AudioUnitRender,
        (void **)&orig_AudioUnitRender
    );
}

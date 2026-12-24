include $(THEOS)/makefiles/common.mk

TWEAK_NAME = HoBangEQE
HoBangEQE_FILES = Tweak.mm ../Shared/HBEQConfigStore.m
HoBangEQE_FRAMEWORKS = AudioToolbox CoreFoundation Foundation
HoBangEQE_CFLAGS = -fobjc-arc -I../Shared
HoBangEQE_CCFLAGS = -std=c++17 -fobjc-arc -I../Shared

include $(THEOS_MAKE_PATH)/tweak.mk

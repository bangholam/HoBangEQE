THEOS_DEVICE_IP ?= localhost

ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
export TARGET := iphone:clang:16.5:15.0
export ARCHS = arm64 arm64e
else
export TARGET := iphone:clang:16.5:13.0
export ARCHS = arm64
endif

export ADDITIONAL_CFLAGS += -Os -Wno-deprecated-declarations
export ADDITIONAL_OBJCFLAGS += -Os -Wno-deprecated-declarations

include $(THEOS)/makefiles/common.mk

SUBPROJECTS += Tweak App

include $(THEOS_MAKE_PATH)/aggregate.mk

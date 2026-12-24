THEOS_DEVICE_IP ?= localhost

export TARGET := iphone:clang:latest:14.0

ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
export ARCHS = arm64 arm64e
export TARGET = iphone:clang:latest:15.0
else
export ARCHS = arm64
endif

include $(THEOS)/makefiles/common.mk

SUBPROJECTS += Tweak App

include $(THEOS_MAKE_PATH)/aggregate.mk

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = HoBangEQE
HoBangEQE_FILES = Sources/main.m Sources/AppDelegate.m Sources/HBEQTheme.m Sources/HBEQLocalizer.m Sources/HBEQCurveView.mm Sources/HBEQMainViewController.m ../Shared/HBEQConfigStore.m
HoBangEQE_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore
HoBangEQE_CFLAGS = -fobjc-arc -I../Shared -ISources
HoBangEQE_CCFLAGS = -std=c++17 -fobjc-arc -I../Shared -ISources
HoBangEQE_CODESIGN_FLAGS = -SEntitlements.plist

include $(THEOS)/makefiles/application.mk

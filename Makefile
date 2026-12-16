TARGET := iphone:clang:latest:14.0
ARCHS = arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = BrhoTweak

BrhoTweak_FILES = Tweak.xm BrhoBannerView.m BrhoVisitorTracker.m
BrhoTweak_FRAMEWORKS = UIKit Foundation QuartzCore CoreGraphics
BrhoTweak_CFLAGS = -fobjc-arc -Wall

include $(THEOS_MAKE_PATH)/tweak.mk

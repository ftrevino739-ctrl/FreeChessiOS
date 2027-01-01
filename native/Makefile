ARCHS = arm64
TARGET = iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = FreeChess

FreeChess_FILES      = Tweak.xm engine.mm
FreeChess_FRAMEWORKS = UIKit Foundation
FreeChess_LIBRARIES  = substrate
FreeChess_CFLAGS     = -fobjc-arc -Wno-deprecated-declarations -Isf/src -std=c++17
FreeChess_LDFLAGS    = -Lsf/src -lstockfish -lc++

include $(THEOS)/makefiles/tweak.mk

TARGET := iphone:clang:16.5:16.0
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = SpringBoard
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = abwindow

abwindow_FILES = Tweak.x netLog.x mxSocket.x mxController.x mxView.x
abwindow_CFLAGS = -fobjc-arc
PersistentCard_FRAMEWORKS = UIKit
include $(THEOS_MAKE_PATH)/tweak.mk

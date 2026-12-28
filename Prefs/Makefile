TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = TugglePrefs
TugglePrefs_FILES = TGRootListController.m
TugglePrefs_CFLAGS = -fobjc-arc
TugglePrefs_FRAMEWORKS = UIKit
TugglePrefs_PRIVATE_FRAMEWORKS = Preferences
TugglePrefs_INSTALL_PATH = /Library/PreferenceBundles

include $(THEOS_MAKE_PATH)/bundle.mk

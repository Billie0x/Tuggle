TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = TugglePrefs

# Store the lamp artwork inside the binary. Read back in TGPendant.m.
PARTS := $(foreach d,classic bulb lantern tassel shade,$(foreach p,mask shade lit,$(d)-$(p)))
TugglePrefs_LDFLAGS = $(foreach a,$(PARTS),-Wl,-sectcreate,__TEXT,$(subst -,_,$(a)),../assets/$(a).png)
TugglePrefs_FILES = TGRootListController.m TGPickerCell.m TGHeaderView.m TGPlacementController.m TGShared.m TGSharedRope.c
TugglePrefs_CFLAGS = -fobjc-arc
TugglePrefs_FRAMEWORKS = UIKit QuartzCore
TugglePrefs_PRIVATE_FRAMEWORKS = Preferences
TugglePrefs_INSTALL_PATH = /Library/PreferenceBundles

include $(THEOS_MAKE_PATH)/bundle.mk

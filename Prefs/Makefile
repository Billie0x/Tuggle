TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = TugglePrefs

# Store the lamp artwork and sounds inside the binary. Read back in TGPendant.m.
PARTS := $(foreach d,classic bulb lantern tassel shade moon star planet ufo jellyfish crystal potion skull oni balloon,$(foreach p,mask shade lit,$(d)-$(p)))
TugglePrefs_LDFLAGS = $(foreach a,$(PARTS),-Wl,-sectcreate,__TEXT,$(subst -,_,$(a)),../assets/$(a).png) \
	$(foreach s,sound_1 sound_2,-Wl,-sectcreate,__TEXT,$(s),../assets/$(s).wav)
TugglePrefs_FILES = TGRootListController.m TGPickerCell.m TGHeaderView.m TGPlacementController.m \
	TGTableController.m TGLampsController.m TGLampEditor.m TGPresetsController.m TGBackup.m TGPicture.m TGCutout.c \
	TGShared.m TGSharedRope.c
TugglePrefs_CFLAGS = -fobjc-arc
TugglePrefs_FRAMEWORKS = UIKit QuartzCore AVFoundation AudioToolbox ImageIO PhotosUI UniformTypeIdentifiers
TugglePrefs_PRIVATE_FRAMEWORKS = Preferences
TugglePrefs_INSTALL_PATH = /Library/PreferenceBundles

include $(THEOS_MAKE_PATH)/bundle.mk

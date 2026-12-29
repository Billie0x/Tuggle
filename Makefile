TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = Tuggle

# Store the lamp artwork inside the binary. Read back in TGPendant.m.
PARTS := $(foreach d,classic bulb lantern tassel shade,$(foreach p,mask shade lit,$(d)-$(p)))
Tuggle_LDFLAGS = $(foreach a,$(PARTS),-Wl,-sectcreate,__TEXT,$(subst -,_,$(a)),assets/$(a).png)
Tuggle_FILES = Tweak.xm TGCordView.m TGLampView.m TGActions.m TGPrefs.m TGPendant.m TGRope.c
Tuggle_CFLAGS = -fobjc-arc
Tuggle_FRAMEWORKS = UIKit QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += Prefs
include $(THEOS_MAKE_PATH)/aggregate.mk

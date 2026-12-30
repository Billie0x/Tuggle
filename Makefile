TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = Tuggle

# Store the lamp artwork and sounds inside the binary. Read back in TGPendant.m.
PARTS := $(foreach d,classic bulb lantern tassel shade moon star planet ufo jellyfish crystal potion skull oni balloon,$(foreach p,mask shade lit,$(d)-$(p)))
Tuggle_LDFLAGS = $(foreach a,$(PARTS),-Wl,-sectcreate,__TEXT,$(subst -,_,$(a)),assets/$(a).png) \
	$(foreach s,sound_1 sound_2,-Wl,-sectcreate,__TEXT,$(s),assets/$(s).wav)
Tuggle_FILES = src/Tweak.xm src/TGCordView.m src/TGLampView.m src/TGCordLayer.m src/TGCurve.c src/TGActions.m src/TGPrefs.m src/TGPendant.m src/TGLamps.m src/TGSound.m src/TGRope.c
Tuggle_CFLAGS = -fobjc-arc
Tuggle_FRAMEWORKS = UIKit QuartzCore AVFoundation AudioToolbox

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += Prefs
include $(THEOS_MAKE_PATH)/aggregate.mk

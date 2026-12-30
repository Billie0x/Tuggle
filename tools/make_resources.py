"""Generates the settings page, its Info.plist and the Settings entry.

Run it again after changing anything here:  python3 tools/make_resources.py
Uses only the Python standard library.
"""
import re
import plistlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "Prefs" / "Resources"
ENTRY = ROOT / "layout" / "Library" / "PreferenceLoader" / "Preferences"

# Ids must match TGActions.m.
ACTIONS = [
    ("none", "None"), ("flashlight", "Flashlight"), ("dnd", "Do Not Disturb"), ("dark", "Dark Mode"),
    ("lowpower", "Low Power Mode"), ("rotation", "Rotation Lock"), ("silent", "Silent Mode"),
    ("wifi", "Wi-Fi"), ("bluetooth", "Bluetooth"), ("airplane", "Airplane Mode"), ("nightshift", "Night Shift"),
    ("playpause", "Play/Pause"), ("next", "Next Track"), ("previous", "Previous Track"),
    ("screenshot", "Screenshot"), ("lock", "Lock"), ("respring", "Respring"),
]
VERSION = re.search(r"^Version: (.+)$", (ROOT / "control").read_text(), re.M).group(1)


def group(label=None, footer=None):
    g = {"cell": "PSGroupCell"}
    if label:
        g["label"] = label
    if footer:
        g["footerText"] = footer
    return g


def switch(key, label, default):
    return {"cell": "PSSwitchCell", "key": key, "label": label, "default": default}


def choice(key, label, options, default, cell="PSLinkListCell"):
    c = {"cell": cell, "key": key, "label": label, "default": default,
         "validValues": [v for v, _ in options], "validTitles": [t for _, t in options]}
    if cell == "PSLinkListCell":
        c["detail"] = "PSListItemsController"
    return c


# The picker rows have no "key": iOS would print the saved value on top of them.
SETTINGS = {"title": "Tuggle", "items": [
    group(),
    switch("enabled", "Enabled", True),
    group("Design"),
    {"cell": "PSStaticTextCell", "cellClass": "TGDesignCell", "height": 214},
    group("Lamp Color"),
    {"cell": "PSStaticTextCell", "cellClass": "TGColorCell", "height": 60},
    group("Cord", "Auto gives each cord its own look: a ball chain matches the lamp, vines are green and fairy "
                  "lights have many colors. Fairy lights shine while the lamp is on. Tap the rainbow circle to pick any color."),
    {"cell": "PSStaticTextCell", "cellClass": "TGCordStyleCell", "height": 132},
    {"cell": "PSStaticTextCell", "cellClass": "TGCordColorCell", "height": 60},
    group(footer="Make lamps from your own pictures and GIFs, and save or share whole setups."),
    {"cell": "PSLinkCell", "id": "myLamps", "label": "My Lamps", "detail": "TGLampsController"},
    {"cell": "PSLinkCell", "id": "presets", "label": "Presets & Backup", "detail": "TGPresetsController"},
    group("Pulls", "Short: let go after the first click. Long: keep pulling until the second click. "
                   "With a double pull set, a short pull waits a moment before it acts. Move back up to cancel."),
    choice("shortAction", "Short Pull", ACTIONS, "flashlight"),
    choice("longAction", "Long Pull", ACTIONS, "dnd"),
    choice("doubleAction", "Double Pull", ACTIONS, "none"),
    group("Position", "Placement shows a live Lock Screen to drag the lamp around on. With Hold to Move, you can also "
                      "hold the lamp on the real Lock Screen until it buzzes, then drag it."),
    {"cell": "PSLinkCell", "id": "placement", "label": "Placement", "detail": "TGPlacementController"},
    switch("holdToMove", "Hold to Move", True),
    group("Sound", "A click and a clack, in time with the two haptic clicks. It follows your ringer volume. "
                   "In Silent Mode it follows your media volume instead."),
    switch("sound", "Click Sound", True),
    switch("soundInSilent", "Play in Silent Mode", False),
    group("Feel", "With Light Up, every pull turns the lamp on or off, whichever lamp you use and whatever the pull does. It also follows when you change the switch somewhere else."),
    switch("glow", "Light Up", True),
    switch("label", "Show Label", True),
    switch("haptics", "Haptics", True),
    switch("sway", "Sway on Wake", True),
    group(footer="Also shows the lamp when you pull down Notification Center on an unlocked phone."),
    switch("showInNC", "Notification Center", False),
    group(),
    {"cell": "PSButtonCell", "label": "Reset Settings", "action": "resetSettings"},
]}

INFO = {
    "CFBundleDevelopmentRegion": "en", "CFBundleExecutable": "TugglePrefs",
    "CFBundleIdentifier": "com.tuggle.tweak.prefs", "CFBundleInfoDictionaryVersion": "6.0",
    "CFBundlePackageType": "BNDL", "CFBundleShortVersionString": VERSION, "CFBundleVersion": "1",
    "NSPrincipalClass": "TGRootListController",
}

LOADER = {"entry": {"bundle": "TugglePrefs", "cell": "PSLinkCell", "detail": "TGRootListController",
                    "icon": "icon.png", "isController": True, "label": "Tuggle"}}


RES.mkdir(parents=True, exist_ok=True)
ENTRY.mkdir(parents=True, exist_ok=True)
(RES / "Root.plist").write_bytes(plistlib.dumps(SETTINGS, sort_keys=False))
(RES / "Info.plist").write_bytes(plistlib.dumps(INFO))
(ENTRY / "Tuggle.plist").write_bytes(plistlib.dumps(LOADER))

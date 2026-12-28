"""Generates the settings page, its Info.plist, the Settings entry and the icons.

Run it again after changing anything here:  python3 tools/make_resources.py
Uses only the Python standard library.
"""
import math
import plistlib
import struct
import zlib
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
COLORS = [("brass", "Brass"), ("pearl", "Pearl"), ("coral", "Coral"), ("mint", "Mint"), ("midnight", "Midnight")]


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


SETTINGS = {"title": "Tuggle", "items": [
    group(footer="A pull chain hangs from the top of your Lock Screen. Tug the bead and let go."),
    switch("enabled", "Enabled", True),
    group("Pulls", "Short: let go after the first click. Long: keep pulling until the second click. "
                   "With a double pull set, a short pull waits a moment before it acts. Move back up to cancel."),
    choice("shortAction", "Short Pull", ACTIONS, "flashlight"),
    choice("longAction", "Long Pull", ACTIONS, "dnd"),
    choice("doubleAction", "Double Pull", ACTIONS, "none"),
    group("Side"),
    choice("side", "Side", [("left", "Left"), ("right", "Right")], "right", "PSSegmentCell"),
    group("Style"),
    choice("style", "Style", [("chain", "Ball Chain"), ("cord", "Cord")], "chain", "PSSegmentCell"),
    choice("color", "Bead", COLORS, "brass"),
    group("Length"),
    {"cell": "PSSliderCell", "key": "length", "default": 150, "min": 80, "max": 320},
    group("Feel", "The bead glows while the short pull's switch is on."),
    switch("glow", "Glowing Bead", True),
    switch("label", "Show Label", True),
    switch("haptics", "Haptics", True),
    switch("sway", "Sway on Wake", True),
    group(footer="Also shows the chain when you pull down Notification Center on an unlocked phone."),
    switch("showInNC", "Show in Notification Center", False),
    group(),
    {"cell": "PSButtonCell", "label": "Reset Settings", "action": "resetSettings"},
]}

INFO = {
    "CFBundleDevelopmentRegion": "en", "CFBundleExecutable": "TugglePrefs",
    "CFBundleIdentifier": "com.tuggle.tweak.prefs", "CFBundleInfoDictionaryVersion": "6.0",
    "CFBundlePackageType": "BNDL", "CFBundleShortVersionString": "1.0.0", "CFBundleVersion": "1",
    "NSPrincipalClass": "TGRootListController",
}

LOADER = {"entry": {"bundle": "TugglePrefs", "cell": "PSLinkCell", "detail": "TGRootListController",
                    "icon": "icon.png", "isController": True, "label": "Tuggle"}}


def mix(a, b, t):
    t = min(max(t, 0), 1)
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def icon_color(x, y):
    """Colour of the icon at x, y in 0..1: a glowing brass bead on a ball chain at night."""
    c = mix((44, 52, 92), (18, 20, 40), y)
    bx, by, br = 0.5, 0.66, 0.17
    d = math.hypot(x - bx, y - by)
    c = mix(c, (255, 206, 110), 0.75 * math.exp(-((d / 0.27) ** 2)))
    for i in range(6):
        if math.hypot(x - bx, y - (0.03 + i * 0.09)) < 0.034:
            c = (226, 180, 88)
    if d < br:
        h = math.hypot(x - bx + 0.055, y - by + 0.06) / (br * 1.5)
        c = mix((255, 246, 214), (226, 172, 68), h * 1.6) if h < 0.62 else mix((226, 172, 68), (150, 98, 24), (h - 0.62) * 2)
    return c


def in_rounded_square(x, y, r=0.225):
    dx, dy = max(r - x, x - (1 - r), 0), max(r - y, y - (1 - r), 0)
    return math.hypot(dx, dy) <= r


def write_icon(path, size, ss=4):
    rows = bytearray()
    for py in range(size):
        rows.append(0)
        for px in range(size):
            total, hits = [0, 0, 0], 0
            for sy in range(ss):
                for sx in range(ss):
                    x, y = (px + (sx + .5) / ss) / size, (py + (sy + .5) / ss) / size
                    if in_rounded_square(x, y):
                        hits += 1
                        total = [t + v for t, v in zip(total, icon_color(x, y))]
            rows += bytes([round(t / hits) for t in total] if hits else [0, 0, 0]) + bytes([round(255 * hits / ss ** 2)])

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b""))


RES.mkdir(parents=True, exist_ok=True)
ENTRY.mkdir(parents=True, exist_ok=True)
(RES / "Root.plist").write_bytes(plistlib.dumps(SETTINGS, sort_keys=False))
(RES / "Info.plist").write_bytes(plistlib.dumps(INFO))
(ENTRY / "Tuggle.plist").write_bytes(plistlib.dumps(LOADER))
for name, size in (("icon.png", 29), ("icon@2x.png", 58), ("icon@3x.png", 87)):
    write_icon(RES / name, size)
write_icon(ROOT / "icon.png", 256)

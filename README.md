<p align="center">
  <img src="docs/hero.svg" alt="Tuggle: lamps swinging from pull chains on a Lock Screen, lighting up in turn" width="100%">
</p>

<p align="center">
  <a href="https://github.com/Billie0x/Tuggle/releases"><img src="https://img.shields.io/github/v/release/Billie0x/Tuggle?label=download&color=d92b2f" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/iOS-15%20to%2026-e0ae4a" alt="Made for iOS 15 to 26">
  <img src="https://img.shields.io/badge/jailbreak-rootless%20%7C%20roothide-3a4566" alt="Rootless and roothide">
</p>

<p align="center">
  <b>Tuggle hangs a lamp from the top of your Lock Screen.</b><br>
  Give it a tug to flip a switch. It swings, it clicks, and it lights up.
</p>

<p align="center">
  <a href="https://github.com/Billie0x/Tuggle/releases"><b>⬇️ Download Tuggle</b></a>
</p>

## 15 lamps, any color

<p align="center">
  <img src="docs/designs.png" alt="The lamp designs: Bulb, Lantern, Tassel, Lamp, Bead, Moon, Star, Planet, UFO, Jellyfish, Crystal, Potion, Skull, Oni and Balloon" width="820">
</p>

Every lamp comes in Brass, Pearl, Crimson, Mint and Midnight, or any color you pick. It hangs from a ball chain, cord, rope, fairy lights, vines or a gold chain, which has its own color.

<p align="center">
  <img src="docs/cords.png" alt="The cord styles: Ball Chain, Cord, Rope, Fairy Lights, Vines and Gold Chain" width="640">
</p>

**Or make your own.** Turn any picture or GIF into a lamp in **Settings → Tuggle → My Lamps**: remove a plain background, pick a shape and size, and it hangs, swings and lights up like the rest. GIFs keep moving while they hang. Tuggle holds up to 20, and 5 of them can move.

## What it does

| | |
|---|---|
| 🪢 **Three pulls** | Short, long and double pulls each run their own action. Move back up before letting go to cancel. |
| 💡 **Pull on, pull off** | Every pull turns the lamp on or off, custom lamps included. It also follows when you change the switch somewhere else, such as in Control Center. |
| 🔊 **Click, clack** | An optional pull-chain sound in time with the haptics, with its own choice for Silent Mode. |
| 📍 **Hang it anywhere** | Hold the lamp to drag it, or place it on a live preview in Settings. |
| 🖼️ **Your own lamps** | Made from your photos, drawings, logos or GIFs. |
| 📦 **Presets and backup** | Save whole setups, switch between them, and share a lamp, a preset or everything as one `.tuggle` file. |
| 🎐 **Real cord physics** | It stretches, bounces, swings and settles, and stops drawing once it is still. |

**Actions:** Flashlight · Do Not Disturb · Dark Mode · Low Power Mode · Rotation Lock · Silent Mode · Wi-Fi · Bluetooth · Airplane Mode · Night Shift · Play/Pause · Next Track · Previous Track · Screenshot · Lock · Respring

## Install

1. Open [Releases](https://github.com/Billie0x/Tuggle/releases) on your iPhone and download the file for your jailbreak:

   | Your jailbreak | File |
   |---|---|
   | Rootless | `Tuggle_…_rootless.deb` |
   | roothide | `Tuggle_…_roothide.deb` |

2. Open it in Sileo or Zebra and install it. It needs PreferenceLoader and your jailbreak's tweak loader.
3. Respring, lock your phone and give the lamp a tug. Everything else is in **Settings → Tuggle**.

> [!NOTE]
> Tuggle is written for iOS 15 to 26, but not every version has been tried on a real iPhone. If an action can't run on yours, the lamp says "not available". If something goes wrong, enter your jailbreak's safe mode and remove Tuggle.

**Found a bug?** [Open an issue](https://github.com/Billie0x/Tuggle/issues) with your iPhone model, iOS version and jailbreak.

<details>
<summary><b>Build it yourself</b></summary>

<br>

You need a Mac with [roothide's Theos](https://github.com/roothide/theos), which builds both kinds of package, and the iPhoneOS 16.5 SDK.

```sh
python3 tools/make_resources.py
gmake package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless   # or roothide
```

Packages built on Linux or Windows only work on A11 and older iPhones (iPhone X and earlier). `tools/check_abi.py` tells you which kind you have.

| Where | What |
|---|---|
| `src/Tweak.xm` | Puts the lamp on the Lock Screen |
| `src/TGCordView.m`, `src/TGLampView.m` | Touches, light and drawing |
| `src/TGCordLayer.m`, `src/TGCurve.c` | The cord styles, tested by `tests/curve_test.c` |
| `src/TGRope.c` | Cord physics, tested by `tests/rope_test.c` |
| `src/TGActions.m` | Everything a pull can do |
| `src/TGLamps.m` | Lamps made from pictures |
| `Prefs/` | The settings pages |
| `Prefs/TGCutout.c` | Removes plain backgrounds, tested by `tests/cutout_test.c` |
| `Prefs/TGBackup.m` | Presets and `.tuggle` files |
| `tools/art/` | All the artwork, as code |

</details>

<br>

<p align="center">
  <img src="docs/billie.png" width="64" alt=""><br>
  <b>Made By Billie</b>
</p>

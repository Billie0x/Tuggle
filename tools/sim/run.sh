#!/bin/bash
# Loads the tweak into the SpringBoard of simulated iPhones, on a Mac with Xcode. Reports and pictures go to $OUT.
# IOS=27 tries every installed version of that iOS. Fails if a method the tweak needs is missing or SpringBoard crashes.
set -uo pipefail
cd "$(dirname "$0")/../.."
OUT="${OUT:-/tmp/tweak-sim}"; IOS="${IOS:-27}"; mkdir -p "$OUT"
. tools/sim/config.sh # TWEAK, EXT, SOURCES, FLAGS and NOTES
LOGOS="$(mktemp -d)"; git clone -q --depth 1 https://github.com/theos/logos.git "$LOGOS" || exit 1
mkdir -p "$OUT/build"
{ echo '#import <UIKit/UIKit.h>'; perl "$LOGOS/bin/logos.pl" -c generator=internal "$TWEAK"; } > "$OUT/build/Tweak.$EXT" || exit 1
xcrun -sdk iphonesimulator clang -target "$(uname -m)-apple-ios15.0-simulator" -dynamiclib -fobjc-arc -I"$(dirname "$TWEAK")" \
  $FLAGS -framework Foundation -framework UIKit -framework QuartzCore -framework CoreGraphics \
  -o "$OUT/build/tweak.dylib" "$OUT/build/Tweak.$EXT" tools/sim/probe.m $SOURCES > "$OUT/compile.txt" 2>&1 || { cat "$OUT/compile.txt"; exit 1; }
xcrun -sdk iphonesimulator clang -target "$(uname -m)-apple-ios15.0-simulator" -dynamiclib -o "$OUT/build/loader.dylib" tools/sim/loader.c || exit 1
codesign -f -s - "$OUT/build/tweak.dylib" "$OUT/build/loader.dylib"
# Stops a command that hangs: limit <seconds> <command>
limit() { perl -e 'alarm shift; exec @ARGV or exit 127' "$@" || echo "$(date +%T) failed or too slow: ${*:2}"; }

phones=$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
for k, v in json.load(sys.stdin)["devices"].items():
    version = re.findall(r"\d+", k.split("iOS-")[1]) if "iOS-" in k else []
    phones = [d for d in v if d["name"].startswith("iPhone") and "Duo" not in d["name"]]
    if version and version[0] == sys.argv[1] and phones:
        best = next((d for d in phones if d["name"].endswith("Pro")), phones[0])
        print(".".join(version), best["udid"])' "$IOS")
[ -n "$phones" ] || { echo "no iPhone with iOS $IOS here"; xcrun simctl list runtimes; exit 1; }

status=0
while read -r version phone <&3; do
  D="$OUT/$version"; mkdir -p "$D"; : > "$D/report.txt"; echo "== iOS $version"
  sim() { limit 60 xcrun simctl spawn "$phone" "$@"; }
  shot() { limit 30 xcrun simctl io "$phone" screenshot "$D/$1.png" > /dev/null 2>&1; }
  limit 120 xcrun simctl boot "$phone"; limit 400 xcrun simctl bootstatus "$phone" > /dev/null; echo "$(date +%T) started"
  since=$(date +%s)
  sim launchctl setenv PROBE_OUT "$D/report.txt"
  sim launchctl setenv PROBE_LIST "$PWD/tools/sim/apis.txt"
  sim launchctl setenv PROBE_TWEAK "$OUT/build/tweak.dylib"
  sim launchctl setenv DYLD_INSERT_LIBRARIES "$OUT/build/loader.dylib"
  sim launchctl stop com.apple.SpringBoard; sleep 25
  sim launchctl unsetenv DYLD_INSERT_LIBRARIES
  shot start; echo "$(date +%T) tweak loaded"
  for note in $NOTES; do
    sim notifyutil -p "$note"
    for i in 1 2 3; do sleep 0.3; shot "${note##*[./]}$i"; done
    sleep 5
  done
  if [ -n "${PUSH:-}" ]; then # a real notification to this app
    echo '{"aps":{"alert":{"title":"Banner","body":"A real notification"}}}' > "$OUT/build/push.json"
    limit 30 xcrun simctl push "$phone" "$PUSH" "$OUT/build/push.json"
    for i in 1 2 3 4 5 6; do shot "push$i"; done; sleep 6; shot push7
  fi
  cat "$D/report.txt"
  grep -q "RESULT all found" "$D/report.txt" || status=1
  for crash in $(find ~/Library/Logs/DiagnosticReports -name 'SpringBoard*' -newermt "@$since" 2>/dev/null); do
    echo "SpringBoard crashed: $crash"; cp "$crash" "$D/"; status=1
  done
  limit 60 xcrun simctl shutdown "$phone"
done 3<<< "$phones"
rm -rf "$OUT/build" "$LOGOS"
exit $status

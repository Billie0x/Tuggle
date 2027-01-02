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
# The same checks without the tweak, to tell its crashes from the simulator's.
xcrun -sdk iphonesimulator clang -target "$(uname -m)-apple-ios15.0-simulator" -dynamiclib -fobjc-arc -framework Foundation -framework UIKit \
  -o "$OUT/build/control.dylib" tools/sim/probe.m || exit 1
codesign -f -s - "$OUT"/build/{tweak,loader,control}.dylib
# Stops a command that hangs: limit <seconds> <command>
limit() { perl -e 'alarm shift; exec @ARGV or exit 127' "$@" || echo "$(date +%T) failed or too slow: ${*:2}"; }

phones=$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
for k, v in json.load(sys.stdin)["devices"].items():
    version = re.findall(r"\d+", k.split("iOS-")[1]) if "iOS-" in k else []
    phones = [d for d in v if d["name"].startswith("iPhone") and "Duo" not in d["name"]]
    if version and version[0] == sys.argv[1] and phones:
        best = next((d for d in phones if d["name"].endswith("Pro")), phones[0])
        print(".".join(version), best["udid"])' "$IOS" | sort -V)
[ -z "${LATEST:-}" ] || phones=$(tail -1 <<< "$phones")
[ -n "$phones" ] || { echo "no iPhone with iOS $IOS here"; xcrun simctl list runtimes; exit 1; }

status=0
while read -r version phone <&3; do
  D="$OUT/$version"; mkdir -p "$D"; : > "$D/report.txt"; echo "== iOS $version"
  sim() { limit 200 xcrun simctl spawn "$phone" "$@"; }
  shot() { limit 60 xcrun simctl io "$phone" screenshot "$D/$1.png" > /dev/null 2>&1; }
  limit 120 xcrun simctl boot "$phone"; limit 400 xcrun simctl bootstatus "$phone" > /dev/null; echo "$(date +%T) started"
  touch "$OUT/build/since"
  sim launchctl setenv PROBE_OUT "$D/report.txt"
  sim launchctl setenv PROBE_LIST "$PWD/tools/sim/apis.txt"
  sim launchctl setenv PROBE_TWEAK "$OUT/build/tweak.dylib"
  sim launchctl setenv DYLD_INSERT_LIBRARIES "$OUT/build/loader.dylib"
  sim launchctl stop com.apple.SpringBoard
  for i in $(seq 90); do grep -q RESULT "$D/report.txt" && break; sleep 2; done
  shot start; echo "$(date +%T) tweak loaded"
  for note in $NOTES; do
    sim notifyutil -p "$note"; echo "$(date +%T) sent $note"
    for i in 1 2 3; do sleep 0.3; shot "${note##*[./]}$i"; done
    case "$note" in com.billie.probe.*) # these answer
      for i in $(seq 20); do grep -q "step $note" "$D/report.txt" && break; sleep 1; done
      grep -q "step $note" "$D/report.txt" || echo "$(date +%T) no answer to $note" | tee -a "$D/report.txt";;
    esac
    sleep 5; shot "${note##*[./]}4"
  done
  if [ -n "${PUSH:-}" ]; then # a real notification to this app
    echo '{"aps":{"alert":{"title":"Banner","body":"A real notification"}}}' > "$OUT/build/push.json"
    limit 200 xcrun simctl push "$phone" "$PUSH" "$OUT/build/push.json"
    for i in 1 2 3 4 5 6; do shot "push$i"; done; sleep 6; shot push7
  fi
  echo "process, last exit: $(sim launchctl list | grep -i springboard | tr "\n" " ")" >> "$D/report.txt"
  sleep 20 # crash reports come late
  ls -t ~/Library/Logs/DiagnosticReports 2>/dev/null | head -5 | sed "s/^/report: /" >> "$D/report.txt"
  cat "$D/report.txt"
  grep -q "RESULT all found" "$D/report.txt" || status=1
  crashes() { # $1: the report to add them to
    local crash found=1
    while read -r crash; do
      [ -n "$crash" ] || continue
      { echo "SpringBoard crashed: $(basename "$crash")"; python3 tools/sim/crash.py "$crash"; } 2>&1 | tee -a "$1"; cp "$crash" "$D/"; found=0
    done <<< "$(find ~/Library/Logs/DiagnosticReports -name "SpringBoard*.ips" -newer "$OUT/build/since" 2>/dev/null)"
    return $found
  }
  crashes "$D/report.txt" && status=1
  if [ -n "${CONTROL:-}" ]; then
    echo "$(date +%T) the same without the tweak"; : > "$D/control.txt"; touch "$OUT/build/since"
    sim launchctl setenv PROBE_OUT "$D/control.txt"; sim launchctl setenv PROBE_TWEAK "$OUT/build/control.dylib"
    sim launchctl stop com.apple.SpringBoard
    for i in $(seq 90); do grep -q RESULT "$D/control.txt" && break; sleep 2; done
    for note in $CONTROL; do sim notifyutil -p "$note"; sleep 12; shot "control-${note##*.}"; sleep 25; done
    sleep 20; crashes "$D/control.txt"
  fi
  limit 60 xcrun simctl shutdown "$phone"
done 3<<< "$phones"
rm -rf "$OUT/build" "$LOGOS"
exit $status

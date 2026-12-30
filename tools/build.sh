#!/bin/bash
# Tests the physics and the picture cutter, and builds both packages into packages/. Run inside Ubuntu-24.04 (WSL).
set -euo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"
# roothide's Theos can build both kinds of package; the regular one can't build roothide.
export THEOS="${THEOS:-$HOME/pullcord-roothide-theos}"
# Built on the Linux side: file permissions on Windows drives break packaging.
WORK="$HOME/.cache/tuggle-build"

VERSION="$(sed -n 's/^Version: //p' "$SRC/control")"
mkdir -p "$SRC/packages" "$WORK"
python3 "$SRC/tools/make_resources.py"

build() { # one scheme, in its own copy so both can run at the same time
    local dir="$WORK/$1"
    mkdir -p "$dir"
    rsync -rt --delete --chmod=D755,F644 --exclude .theos --exclude packages --exclude .git "$SRC/" "$dir/"
    rm -rf "$dir/packages"
    make -C "$dir" package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME="$1" > "$dir.log" 2>&1
}

test_c() { # both checks, with memory errors caught where the compiler can
    local cc
    cc="$(command -v cc || command -v gcc || echo "$THEOS/toolchain/linux/host/bin/clang")"
    local safe="-fsanitize=address,undefined -fno-sanitize-recover"
    echo 'int main(void){return 0;}' | "$cc" $safe -x c -o "$WORK/probe" - 2> /dev/null && "$WORK/probe" || { safe=""; echo "(no memory checks here)"; }
    {
        "$cc" -O1 -Wall $safe -o "$WORK/rope_test" "$SRC/tests/rope_test.c" "$SRC/src/TGRope.c" -lm && "$WORK/rope_test" &&
        "$cc" -O1 -Wall $safe -o "$WORK/cutout_test" "$SRC/tests/cutout_test.c" "$SRC/Prefs/TGCutout.c" -lm && "$WORK/cutout_test" &&
        "$cc" -O1 -Wall $safe -o "$WORK/curve_test" "$SRC/tests/curve_test.c" "$SRC/src/TGCurve.c" -lm && "$WORK/curve_test"
    } > "$WORK/test.log" 2>&1
}

test_c & t=$!
build rootless & a=$!
build roothide & b=$!

status=0
wait $t && echo "tests: $(grep -c "^ok" "$WORK/test.log") passed" || { status=1; echo "tests: FAILED"; cat "$WORK/test.log"; }
wait $a && echo "rootless: built" || { status=1; echo "rootless: FAILED"; tail -40 "$WORK/rootless.log"; }
wait $b && echo "roothide: built" || { status=1; echo "roothide: FAILED"; tail -40 "$WORK/roothide.log"; }
[ $status = 0 ] || exit 1

for s in rootless roothide; do
    rm -rf "$WORK/x_$s"
    dpkg-deb -x "$WORK/$s"/packages/*.deb "$WORK/x_$s"
    # Linux can't build the part that A12 and newer iPhones use, so say so in the name.
    suffix=""
    python3 "$SRC/tools/check_abi.py" "$WORK/x_$s" || suffix="_A11-and-older-only"
    cp "$WORK/$s"/packages/*.deb "$SRC/packages/Tuggle_${VERSION}_$s$suffix.deb"
done
ls -l "$SRC/packages"

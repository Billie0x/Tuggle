# What tools/sim/run.sh builds and does
TWEAK=src/Tweak.xm
EXT=mm
SOURCES="$(ls src/*.m) -x c src/TGCurve.c src/TGRope.c"
FLAGS="-lc++ -Wno-undeclared-selector -framework AVFoundation -framework AudioToolbox $(for f in assets/*-*.png; do n=$(basename "$f" .png); echo "-Wl,-sectcreate,__TEXT,${n//-/_},$f"; done) -Wl,-sectcreate,__TEXT,sound_1,assets/sound_1.wav -Wl,-sectcreate,__TEXT,sound_2,assets/sound_2.wav"
NOTES="com.billie.probe.lock com.billie.probe.wake com.billie.probe.look com.billie.probe.actions"
CONTROL="com.billie.probe.lock com.billie.probe.wake com.billie.probe.look"
LATEST=1

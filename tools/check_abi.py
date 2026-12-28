"""Exits with 1 if any binary under the given folder is unsafe on A12 and newer iPhones.

Those chips need an arm64e part built with Apple's current ABI, which only a Mac can produce.
Usage: python3 tools/check_abi.py <folder>
"""
import struct
import sys
from pathlib import Path

CPU_ARM64 = 0x0100000C


def slices(data):
    if data[:4] == b"\xca\xfe\xba\xbe":
        count = struct.unpack(">I", data[4:8])[0]
        offsets = [struct.unpack(">5I", data[8 + 20 * i:28 + 20 * i])[2] for i in range(count)]
    elif data[:4] == b"\xcf\xfa\xed\xfe":
        offsets = [0]
    else:
        return []
    return [struct.unpack("<2I", data[o + 4:o + 12]) for o in offsets]


found = bad = 0
for path in sorted(p for p in Path(sys.argv[1]).rglob("*") if p.is_file() and not p.is_symlink()):
    parts = slices(path.read_bytes())
    if not parts:
        continue
    found += 1
    arm64e = [sub for cpu, sub in parts if cpu == CPU_ARM64 and sub & 0xFFFFFF == 2]
    ok = bool(arm64e) and all(sub >> 31 for sub in arm64e)
    bad += not ok
    print(f"{path.name}: {'ok for A12 and newer' if ok else 'NOT ok for A12 and newer'}")

if not found:
    print("no binaries found")
sys.exit(1 if bad or not found else 0)

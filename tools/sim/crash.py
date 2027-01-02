"""Prints what matters in a crash report: crash.py <file.ips>"""
import json, sys

text = open(sys.argv[1]).read().split("\n", 1)
j = json.loads(text[1])
print("  time", j.get("captureTime"), "process", j.get("pid"))
for key in "exception", "termination", "asi":
    if j.get(key): print(" ", key, json.dumps(j[key])[:1500])
images = j.get("usedImages", [])
def show(title, frames):
    print("  " + title)
    for f in frames[:28]:
        print("   ", images[f["imageIndex"]].get("name"), f.get("symbol") or hex(f.get("imageOffset", 0)), "+%s" % f.get("symbolLocation", ""))
if j.get("lastExceptionBacktrace"): show("exception thrown at", j["lastExceptionBacktrace"])
show("crashed thread", j["threads"][j.get("faultingThread", 0)]["frames"])

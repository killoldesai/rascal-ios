"""Print the UDID of an available iPhone simulator on the newest iOS runtime.

Prefers a plain "Pro" model (not Max) so screenshots match a typical phone.
With --max it prefers "Pro Max" (6.9"), the size App Store screenshots are made at.
"""
import json
import subprocess
import sys

devices = json.loads(
    subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"])
)["devices"]

phones = [
    (runtime, d)
    for runtime, ds in devices.items()
    if ".iOS-" in runtime
    for d in ds
    if d["name"].startswith("iPhone")
]
if not phones:
    raise SystemExit("No iPhone simulators available")


def runtime_key(rt):
    ver = rt.split(".iOS-")[-1].split("-")
    return tuple(int(x) for x in ver if x.isdigit())


newest = max(phones, key=lambda p: runtime_key(p[0]))[0]
on_newest = [d for rt, d in phones if rt == newest]
want = " Pro Max" if "--max" in sys.argv else " Pro"
pro = [d for d in on_newest if d["name"].endswith(want)]
pick = (pro or on_newest)[0]
print(pick["udid"])

"""Prints safe facts about the ASC_KEY_P8_BASE64 secret (never the key itself) so a bad format is easy to spot."""
import base64
import os

raw = os.environ.get("ASC_KEY_P8_BASE64", "")
print("base64 secret length:", len(raw))
try:
    data = base64.b64decode(raw, validate=False)
except Exception as e:  # noqa: BLE001
    print("not valid base64:", e)
    raise SystemExit(0)

print("decoded bytes:", len(data))
print("null bytes:", data.count(0))
print("starts with a UTF-16 byte-order mark:", data[:2] in (b"\xff\xfe", b"\xfe\xff"))
text = data.replace(b"\x00", b"").decode("utf-8", "replace")
lines = [l.rstrip("\r") for l in text.split("\n")]
non_empty = [l for l in lines if l.strip()]
print("lines:", len(lines))
print("first line:", non_empty[0][:40] if non_empty else "")
print("last line:", non_empty[-1][:40] if non_empty else "")
# A valid key's body is plain base64 text; flag anything else without showing it.
body = "".join(non_empty[1:-1])
print("body is plain base64 text:", all(c.isalnum() or c in "+/=" for c in body))

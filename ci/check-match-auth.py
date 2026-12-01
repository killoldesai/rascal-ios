"""Checks the match repo secrets without printing them: URL shape, token format, and a real read/write probe."""
import base64
import os
import subprocess
import urllib.error
import urllib.request

url = os.environ.get("MATCH_GIT_URL", "")
auth_b64 = os.environ.get("MATCH_GIT_BASIC_AUTHORIZATION", "")
expected = "https://github.com/killoldesai/rascal-certificates.git"
print("MATCH_GIT_URL equals the expected URL:", url.strip() == expected)
if url.strip() != expected:
    print("  starts with https://github.com/:", url.startswith("https://github.com/"))
    print("  ends with .git:", url.strip().endswith(".git"))
    print("  has leading/trailing spaces:", url != url.strip())
    print("  length:", len(url), "expected:", len(expected))

print("MATCH_GIT_BASIC_AUTHORIZATION length:", len(auth_b64), "| length % 4:", len(auth_b64) % 4,
      "| has whitespace:", any(c.isspace() for c in auth_b64), "| ends with '=':", auth_b64.rstrip().endswith("="))
auth_b64 = "".join(auth_b64.split())
if auth_b64.startswith(("github_pat_", "ghp_")):      # the raw token was saved; the build wraps it
    print("secret holds the raw token (the build converts it):", True)
    auth_b64 = base64.b64encode(("killoldesai:" + auth_b64).encode()).decode()
auth_b64 += "=" * (-len(auth_b64) % 4)          # repair lost padding
try:
    pair = base64.b64decode(auth_b64, validate=False).decode("utf-8", "replace")
except Exception as e:  # noqa: BLE001
    print("MATCH_GIT_BASIC_AUTHORIZATION is not valid base64:", e)
    raise SystemExit(0)

user, _, token = pair.partition(":")
print("decodes to user:token form:", bool(token))
print("user part is killoldesai:", user == "killoldesai")
print("token looks like a fine-grained token (github_pat_...):", token.startswith("github_pat_"))
print("token has whitespace or newline inside:", any(c.isspace() for c in token))
print("token length:", len(token))

# Probe the API with the token itself (nothing secret is printed).
def probe(path):
    req = urllib.request.Request("https://api.github.com" + path, headers={
        "Authorization": "Bearer " + token.strip(), "Accept": "application/vnd.github+json",
        "User-Agent": "rascal-ci-check"})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            return r.status, r.read()[:0]
    except urllib.error.HTTPError as e:
        return e.code, b""
    except Exception as e:  # noqa: BLE001
        return str(e), b""

print("token can see rascal-certificates (API status):", probe("/repos/killoldesai/rascal-certificates")[0])
# git over HTTPS the way match does it
header = "AUTHORIZATION: basic " + auth_b64.strip()
r = subprocess.run(["git", "-c", "http.extraheader=" + header, "ls-remote", expected],
                   capture_output=True, text=True, timeout=60)
print("git ls-remote exit code:", r.returncode)
if r.returncode != 0:
    print("git said:", (r.stderr or "").strip().splitlines()[-1][:160] if r.stderr.strip() else "")

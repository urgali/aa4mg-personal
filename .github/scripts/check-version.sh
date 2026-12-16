#!/bin/sh
# module.prop and update.json must describe the same version, and update.json
# must point to the ZIP that the release of that version publishes; on a tag
# build the tag must be that version. Otherwise the root manager would offer
# a wrong or missing update.
# Run from the repository root. $1 = tag name on a tag build (optional).
set -eu

prop() { grep -m1 "^$1=" module.prop | cut -d= -f2-; }
VERSION=$(prop version | sed 's/^aa4mg //; s/ .*//')
CODE=$(prop versionCode)
UPDATE_JSON=$(prop updateJson)

python3 -I - "$VERSION" "$CODE" "$(prop version)" "$UPDATE_JSON" <<'PY'
import json, sys
version, code, full, update_json = sys.argv[1:]
u = json.load(open("update.json"))
problems = []
if str(u.get("versionCode")) != code:
    problems.append(f"versionCode {u.get('versionCode')} != module.prop {code}")
if u.get("version") != full:
    problems.append(f"version '{u.get('version')}' != module.prop '{full}'")
zip_end = f"/releases/download/v{version}/aa4mg-v{version}.zip"
if not str(u.get("zipUrl", "")).endswith(zip_end):
    problems.append(f"zipUrl does not end with {zip_end}")
if not update_json.endswith("/update.json"):
    problems.append("module.prop updateJson does not point to update.json")
for p in problems:
    print(f"::error::update.json: {p}")
sys.exit(1 if problems else 0)
PY

if [ -n "${1:-}" ] && [ "$1" != "v$VERSION" ]; then
    echo "::error::tag $1 does not match module.prop version v$VERSION"
    exit 1
fi
echo "OK  version $VERSION ($CODE)"

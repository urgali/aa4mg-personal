#!/usr/bin/env bash
# Integrity check of the binary files of the module:
#  1. every binary listed in SHA256SUMS is unchanged
#  2. no binary exists that is not listed in SHA256SUMS
#  3. every APK is signed with the certificate listed in .github/apk-certs.txt
# Run from the repository root. APKSIGNER can point to apksigner.
set -euo pipefail

fail=0

echo "== 1. Checksums of binary files"
if ! sha256sum --check --strict SHA256SUMS; then
    echo "::error::A binary file changed or is missing (SHA256SUMS)"
    fail=1
fi

echo "== 2. Binary files not listed in SHA256SUMS"
unlisted=$(git ls-files | grep -E '\.(apk|odex|vdex|db|pb|so|dex|jar|zip|bin)$' \
    | while read -r f; do grep -qF "  $f" SHA256SUMS || echo "$f"; done)
if [ -n "$unlisted" ]; then
    echo "::error::Binary files not listed in SHA256SUMS:"
    echo "$unlisted"
    fail=1
else
    echo "none"
fi

echo "== 3. APK signing certificates"
if [ -z "${APKSIGNER:-}" ]; then
    bt=$(ls -d "${ANDROID_HOME:-/usr/local/lib/android/sdk}"/build-tools/* 2>/dev/null | sort -V | tail -n1)
    APKSIGNER="$bt/apksigner"
fi
if [ ! -x "$APKSIGNER" ]; then
    echo "::error::apksigner not found"
    exit 1
fi
while read -r apk expected; do
    case "$apk" in ''|'#'*) continue ;; esac
    actual=$("$APKSIGNER" verify --print-certs "$apk" 2>/dev/null \
        | grep -m1 'certificate SHA-256 digest' | awk '{print $NF}' || true)
    if [ "$actual" = "$expected" ]; then
        echo "OK  $apk"
    else
        echo "::error::Wrong or missing signature: $apk (expected $expected, found ${actual:-none})"
        fail=1
    fi
done < .github/apk-certs.txt
for apk in $(git ls-files '*.apk'); do
    grep -q "^$apk " .github/apk-certs.txt || { echo "::error::APK without expected certificate: $apk"; fail=1; }
done

exit $fail

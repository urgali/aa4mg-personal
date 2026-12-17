#!/bin/sh
# Monthly check of the sources of the bundled files, against .github/sources.txt:
#  - the original module (sn-00-x/aa4mg): new commits on master, changes to PR #47
#  - NikGapps: a newer Android Auto addon (Android 12L, 13, 14, 15, 16 and up),
#    or a new Android version
# Nothing is downloaded or replaced: a change is only reported.
# Exit 0 = nothing new, 2 = something changed (report in $REPORT),
#      1 = a source could not be read (the check must not pass silently).
# Run from the repository root. GITHUB_TOKEN, if set, is used for the GitHub API.
set -u

KNOWN="${KNOWN:-.github/sources.txt}"
REPORT="${REPORT:-sources-report.md}"
UA="aa4mg-sources-check (+https://github.com/urgali/aa4mg-personal)"
SF=https://sourceforge.net/projects/nikgapps/rss
TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT

known() { awk -v k="$1" '$1 == k { print $2 }' "$KNOWN"; }

fetch() { # $1 = URL, $2 = output file; GitHub API calls carry the token
    case "$1" in
        https://api.github.com/*)
            if [ -n "${GITHUB_TOKEN:-}" ]; then
                curl -fsSL --retry 3 --max-time 60 -A "$UA" \
                    -H "Authorization: Bearer $GITHUB_TOKEN" -o "$2" "$1"
            else
                curl -fsSL --retry 3 --max-time 60 -A "$UA" -o "$2" "$1"
            fi ;;
        *) curl -fsSL --retry 3 --max-time 60 -A "$UA" -o "$2" "$1" ;;
    esac
}

json() { # $1 = file, $2 = Python expression on d
    python3 -I -c 'import json, sys; d = json.load(open(sys.argv[1])); print(eval(sys.argv[2]))' "$1" "$2"
}

FAILED=""
CHANGED=0
: > "$TMP/rows"
row() { # key, known value, current value
    if [ "$2" = "$3" ]; then
        printf '| %s | %s | %s | same |\n' "$1" "$2" "$3" >> "$TMP/rows"
    else
        printf '| %s | %s | %s | **changed** |\n' "$1" "$2" "$3" >> "$TMP/rows"
        CHANGED=1
    fi
}

# 1. Original module
if fetch https://api.github.com/repos/sn-00-x/aa4mg/commits/master "$TMP/master.json"; then
    row upstream-master "$(known upstream-master)" "$(json "$TMP/master.json" 'd["sha"]')"
else
    FAILED="$FAILED upstream-master"
fi
if fetch https://api.github.com/repos/sn-00-x/aa4mg/pulls/47 "$TMP/pr47.json"; then
    row upstream-pr47 "$(known upstream-pr47)" "$(json "$TMP/pr47.json" 'd["head"]["sha"]')"
    STATE=$(json "$TMP/pr47.json" '"merged" if d.get("merged") else d["state"]')
    [ "$STATE" = open ] || row upstream-pr47-state open "$STATE"
else
    FAILED="$FAILED upstream-pr47"
fi

# 2. NikGapps: the newest Android version with releases, then the newest
#    Android Auto addon of every version from 16 up
LATEST_KNOWN=$(known nikgapps-latest-android)
if fetch "$SF?path=/Releases" "$TMP/releases.rss"; then
    LATEST=$(grep -oE '/Releases/Android-[0-9]+' "$TMP/releases.rss" | sed 's/.*-//' | sort -n | tail -n1)
    if [ -z "$LATEST" ]; then
        FAILED="$FAILED nikgapps-latest-android"
        LATEST=$LATEST_KNOWN
    else
        [ "$LATEST" -lt "$LATEST_KNOWN" ] && LATEST=$LATEST_KNOWN
        row nikgapps-latest-android "$LATEST_KNOWN" "$LATEST"
    fi
else
    FAILED="$FAILED nikgapps-latest-android"
    LATEST=$LATEST_KNOWN
fi
# Versions whose NikGapps files the module uses (12.1 = Android 12L; 14 = the
# stub in system/product), then every version from 16 up
VERSIONS="12.1 13 14 15"
V=16
while [ "$V" -le "$LATEST" ]; do VERSIONS="$VERSIONS $V"; V=$((V + 1)); done
for V in $VERSIONS; do
    KEY=nikgapps-android-auto-$V
    if fetch "$SF?path=/Releases/Android-$V" "$TMP/a$V.rss"; then
        CUR=$(grep -oE "NikGapps-Addon-$V-AndroidAuto-[0-9]{8}" "$TMP/a$V.rss" | sed 's/.*-//' | sort | tail -n1)
        OLD=$(known "$KEY")
        if [ -z "$CUR" ] && [ -n "$OLD" ] && [ "$OLD" != none ]; then
            FAILED="$FAILED $KEY"  # a known addon is no longer listed
        else
            row "$KEY" "${OLD:-none}" "${CUR:-none}"
        fi
    else
        FAILED="$FAILED $KEY"
    fi
done

{
    echo "| Source | Known | Now | |"
    echo "|---|---|---|---|"
    cat "$TMP/rows"
    if [ -n "$FAILED" ]; then
        echo ""
        echo "Could not be read:$FAILED"
    fi
} > "$REPORT"
cat "$REPORT"

[ -n "$FAILED" ] && exit 1
[ "$CHANGED" -eq 1 ] && exit 2
exit 0

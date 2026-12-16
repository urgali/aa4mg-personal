#!/bin/sh
# Regression test of copy_into_app_data (common.sh), the only place where the
# module writes as root into a folder that an app controls (Android Auto's
# data folder). A symbolic link or an unexpected file placed there must stop
# the copy and must never let it change anything outside the app folder.
# Run from the repository root with any POSIX shell.
set -u

ROOT=$(mktemp -d)
trap 'rm -rf "$ROOT"' EXIT

# Stand-ins for the Android tools: "am" on the PATH, "ls -dZ" and "chcon"
# through AA4MG_BIN as on the phone
mkdir "$ROOT/bin" "$ROOT/sysbin"
printf '#!/bin/sh\nexit 0\n' > "$ROOT/bin/am"
printf '#!/bin/sh\necho "u:object_r:app_data_file:s0 $2"\n' > "$ROOT/sysbin/ls"
printf '#!/bin/sh\nexit 0\n' > "$ROOT/sysbin/chcon"
chmod +x "$ROOT/bin/am" "$ROOT/sysbin/ls" "$ROOT/sysbin/chcon"
PATH="$ROOT/bin:$PATH"
AA4MG_BIN="$ROOT/sysbin"
. ./common.sh

SRC="$ROOT/source.pb"
echo "new content" > "$SRC"
PB=files/phenotype/shared/test.pb
FAIL=0

result() {
    if [ "$1" = 0 ]; then
        echo "OK    $2"
    else
        echo "FAIL  $2"
        FAIL=1
    fi
}

# Fresh app folder and a folder outside it that must never change
fresh() {
    rm -rf "$ROOT/app" "$ROOT/outside"
    mkdir "$ROOT/app" "$ROOT/outside"
    echo "keep me" > "$ROOT/outside/victim"
    APP="$ROOT/app"
}

outside_untouched() {
    [ "$(ls -A "$ROOT/outside")" = "victim" ] && \
        [ "$(cat "$ROOT/outside/victim")" = "keep me" ]
}

# The copy must be refused and nothing outside may change
refused() {
    if copy_into_app_data "$@"; then return 1; fi
    outside_untouched
}

fresh
copy_into_app_data "$APP" "$SRC" "$APP/$PB" && cmp -s "$SRC" "$APP/$PB" \
    && [ -d "$APP/files/phenotype/shared" ] && outside_untouched
result $? "normal copy, missing folders created"

fresh
mkdir -p "$APP/files/phenotype/shared"
echo "old content" > "$APP/$PB"
copy_into_app_data "$APP" "$SRC" "$APP/$PB" && cmp -s "$SRC" "$APP/$PB"
result $? "plain file already there is replaced"

fresh
mkdir "$APP/files"
chmod 0700 "$APP/files"
copy_into_app_data "$APP" "$SRC" "$APP/$PB" \
    && [ "$(stat -c '%a' "$APP/files")" = 700 ] \
    && [ "$(stat -c '%a' "$APP/files/phenotype")" = 771 ]
result $? "existing folders keep their mode, new ones get 0771"

fresh
ln -s "$ROOT/outside" "$APP/files"
refused "$APP" "$SRC" "$APP/$PB"
result $? "first folder is a link to outside: refused"

fresh
mkdir "$APP/files"
ln -s "$ROOT/outside" "$APP/files/phenotype"
refused "$APP" "$SRC" "$APP/$PB"
result $? "middle folder is a link to outside: refused"

fresh
mkdir -p "$APP/files/phenotype"
ln -s "$ROOT/outside" "$APP/files/phenotype/shared"
refused "$APP" "$SRC" "$APP/$PB"
result $? "last folder is a link to outside: refused"

fresh
mkdir -p "$APP/files/phenotype/shared"
ln -s "$ROOT/outside/victim" "$APP/$PB"
refused "$APP" "$SRC" "$APP/$PB"
result $? "file is a link to a file outside: refused"

fresh
mkdir -p "$APP/files/phenotype/shared"
ln -s "$ROOT/outside/new" "$APP/$PB"
refused "$APP" "$SRC" "$APP/$PB"
result $? "file is a dangling link to outside: refused"

fresh
mkdir -p "$APP/files/phenotype/shared/test.pb"
refused "$APP" "$SRC" "$APP/$PB"
result $? "file is a folder: refused"

fresh
echo "not a folder" > "$APP/files"
refused "$APP" "$SRC" "$APP/$PB"
result $? "folder is a plain file: refused"

fresh
refused "$APP" "$SRC" "$APP/files/../../outside/test.pb"
result $? "path with .. leaving the app folder: refused"

fresh
refused "$APP" "$SRC" "$ROOT/outside/test.pb"
result $? "destination outside the app folder: refused"

fresh
refused "$APP" "$SRC" "$APP"
result $? "destination is the app folder itself: refused"

fresh
ln -s "$ROOT/outside/victim" "$ROOT/link.pb"
refused "$APP" "$ROOT/link.pb" "$APP/$PB"
result $? "source is a link: refused"

fresh
rm -rf "$APP"
ln -s "$ROOT/outside" "$APP"
refused "$APP" "$SRC" "$APP/$PB"
result $? "app folder is a link: refused"
rm -f "$APP"

exit $FAIL

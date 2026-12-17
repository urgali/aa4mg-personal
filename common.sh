#!/system/bin/sh
# Shared helpers for customize.sh, service.sh and action.sh.
# Works with Magisk, KernelSU, KernelSU Next and APatch (busybox ash).

AA_PKG=com.google.android.projection.gearhead

# Navigation apps commonly used with Android Auto (checked by the report)
NAV_PKGS="com.google.android.apps.maps com.waze net.osmand net.osmand.plus \
com.generalmagic.magicearth app.organicmaps app.comaps app.comaps.fdroid app.comaps.google \
com.here.app.maps com.sygic.aura com.tomtom.gplay.navapp com.mapfactor.navigator \
de.blitzer.plus cz.seznam.mapy"

# Name of the active KernelSU metamodule (the thing that mounts module files
# on KernelSU 3.x and KernelSU Next 3.x), also one waiting for the reboot.
# Disabled modules and modules marked for removal do not count.
metamodule_name() {
    for PROP in /data/adb/modules/*/module.prop /data/adb/modules_update/*/module.prop; do
        [ -f "$PROP" ] || continue
        MDIR="${PROP%/module.prop}"
        if [ -f "$MDIR/disable" ] || [ -f "$MDIR/remove" ]; then
            continue
        fi
        if grep -qE '^metamodule=(1|true)' "$PROP"; then
            NAME=$(grep -m1 '^name=' "$PROP" | cut -d= -f2-)
            echo "${NAME:-yes}"
            return 0
        fi
    done
    return 1
}

# A disabled metamodule (or one marked for removal) mounts nothing
has_metamodule() {
    metamodule_name >/dev/null && return 0
    [ -d /data/adb/metamodule ] && [ ! -e /data/adb/metamodule/disable ] && \
        [ ! -e /data/adb/metamodule/remove ]
}

# Folder with the NikGapps Android Auto files (stub, overlay, permission
# list) for an Android API level; nothing = the files in system/product
# (Android 11, 12 and 14). Used by the installer and by the report.
aa4mg_files_dir() {
    if [ "$1" -ge 37 ]; then echo a17
    elif [ "$1" -eq 36 ]; then echo a16
    elif [ "$1" -eq 35 ]; then echo a15
    elif [ "$1" -eq 33 ]; then echo a13
    elif [ "$1" -eq 32 ]; then echo a12l
    fi
}

# Partition of the module files: /product from Android 12L (API 32), as
# NikGapps does; /system on Android 11 and 12
aa4mg_partition() {
    if [ "$1" -ge 32 ]; then echo /product; else echo /system; fi
}

# Root solutions that need a metamodule to mount module files:
# KernelSU 3.x / KernelSU Next 3.x, APatch 11219 and newer
needs_metamodule() {
    [ "$KSU" = "true" ] && return 0
    [ "$APATCH" = "true" ] && [ "${APATCH_VER_CODE:-0}" -ge 11219 ]
}

# Android tools called by full path (busybox has no SELinux options);
# the regression test points this to stand-ins.
AA4MG_BIN="${AA4MG_BIN:-/system/bin}"

# Copy a file into an app's data folder with the app's owner and SELinux
# label (taken from the app folder itself, categories included).
# $1 = app data dir, $2 = source file, $3 = destination file inside $1
# The app can write in its own folder, so nothing found there is trusted:
# the app is stopped first, a symbolic link at any level stops the copy,
# and owner, mode and label are changed only on the copied file and on
# folders created here, never on folders that already existed.
# Returns 1, changing nothing outside the app folder, when a check fails.
copy_into_app_data() {
    APP_DIR="${1%/}"
    SRC="$2"
    DST="$3"
    # A plain path inside the app folder: no "..", ".", "//"
    case "$DST" in
        "$APP_DIR"/?*) ;;
        *) return 1 ;;
    esac
    case "$DST/" in
        */../*|*/./*|*//*) return 1 ;;
    esac
    [ -f "$SRC" ] && [ ! -L "$SRC" ] || return 1
    [ -d "$APP_DIR" ] && [ ! -L "$APP_DIR" ] || return 1
    # A stopped app cannot swap a folder for a link while we work
    # (it starts again when opened or connected to the car)
    am force-stop "${APP_DIR##*/}" >/dev/null 2>&1
    OWNER=$(stat -c '%u' "$APP_DIR")
    GROUP=$(stat -c '%g' "$APP_DIR")
    [ -n "$OWNER" ] && [ -n "$GROUP" ] || return 1
    CTX=$("$AA4MG_BIN/ls" -dZ "$APP_DIR" | awk '{print $1}')
    # Down from the app folder, one level at a time
    REL="${DST#"$APP_DIR"/}"
    D="$APP_DIR"
    while [ "${REL#*/}" != "$REL" ]; do
        D="$D/${REL%%/*}"
        REL="${REL#*/}"
        if [ -L "$D" ]; then
            return 1
        elif [ -d "$D" ]; then
            continue
        elif [ -e "$D" ]; then
            return 1
        fi
        # Mode set at creation: no chmod, which would follow a link
        mkdir -m 0771 "$D" || return 1
        chown -h "$OWNER:$GROUP" "$D"
        [ -n "$CTX" ] && "$AA4MG_BIN/chcon" -h "$CTX" "$D"
    done
    # The file itself: only a missing file or a plain file is replaced
    if [ -L "$DST" ] || { [ -e "$DST" ] && [ ! -f "$DST" ]; }; then
        return 1
    fi
    rm -f "$DST"
    cp "$SRC" "$DST" || return 1
    chmod 0660 "$DST"
    chown -h "$OWNER:$GROUP" "$DST"
    [ -n "$CTX" ] && "$AA4MG_BIN/chcon" -h "$CTX" "$DST"
    return 0
}

# One package manager call for the whole report: lines "package path installer"
load_packages() {
    PKGS=$(pm list packages -f -i 2>/dev/null \
        | sed -n 's/^package:\(.*\)=\([^= ]*\)  *installer=\(.*\)$/\2 \1 \3/p')
}

pkg_installed() {
    printf '%s\n' "$PKGS" | grep -q "^$1 "
}

# Installer package of an app ("" if none or not installed)
installer_of() {
    I=$(printf '%s\n' "$PKGS" | grep -m1 "^$1 " | awk '{print $3}')
    [ "$I" = "null" ] && I=""
    echo "$I"
}

# Path of an app's APK
path_of() {
    printf '%s\n' "$PKGS" | grep -m1 "^$1 " | awk '{print $2}'
}

# Flags for query-services: also find services of apps that are not
# direct-boot aware while the phone is still locked after a reboot
# (MATCH_DIRECT_BOOT_AWARE | MATCH_DIRECT_BOOT_UNAWARE)
QF="--query-flags 0xC0000"

# microG Companion (com.android.vending) with PlayGearheadService: during a
# car session Android Auto asks it whether an app comes from the Play Store,
# and it answers yes for every app.
companion_accepts_all() {
    cmd package query-services $QF --brief \
        -n com.android.vending/com.google.android.finsky.services.PlayGearheadService \
        2>/dev/null | grep -q PlayGearheadService
}

# Fills STATUS_SHORT (one line for the module description) and
# STATUS_REPORT (full text for the Action button).
aa4mg_check() {
    API=$(getprop ro.build.version.sdk)
    load_packages
    # Android version the module was installed on (files are chosen for it)
    IAPI=$(cat "$MODDIR/.install_api" 2>/dev/null)
    [ -n "$IAPI" ] || IAPI=$API
    PART=$(aa4mg_partition "$IAPI")
    STUB="$PART/priv-app/AndroidAutoStubPrebuilt/AndroidAutoStubPrebuilt.apk"
    PERM="$PART/etc/permissions/com.google.android.projection.gearhead.xml"

    R="Android API $API"
    MM=$(metamodule_name)
    if [ -z "$MM" ] && has_metamodule; then MM=yes; fi
    if [ "$KSU" = "true" ]; then
        R="$R
Root: KernelSU / KernelSU Next, metamodule: ${MM:-NONE}"
    elif [ "$APATCH" = "true" ]; then
        R="$R
Root: APatch ${APATCH_VER_CODE:-}, metamodule: ${MM:-NONE}"
    else
        R="$R
Root: Magisk"
    fi

    PROBLEM=""
    WARN=""

    # 0. Android upgraded after the install: the files were chosen for the old version
    if [ "$(aa4mg_files_dir "$IAPI")" != "$(aa4mg_files_dir "$API")" ] || \
        [ "$(aa4mg_partition "$IAPI")" != "$(aa4mg_partition "$API")" ]; then
        R="$R
[!!] Android was upgraded after aa4mg was installed (API $IAPI -> $API):
     flash the aa4mg ZIP again"
        PROBLEM="Android upgraded since install, flash aa4mg again"
    fi

    # 1. Are the module files visible on the system?
    if [ -f "$STUB" ]; then
        R="$R
[OK] Android Auto stub visible in $PART/priv-app"
    else
        R="$R
[!!] Android Auto stub NOT visible ($STUB)"
        if [ -z "$PROBLEM" ]; then
            PROBLEM="module files not visible on the system"
            if needs_metamodule && ! has_metamodule; then
                PROBLEM="no metamodule: module files are not mounted"
            fi
        fi
    fi
    if [ -f "$PERM" ]; then
        R="$R
[OK] Android Auto permission list visible"
    else
        R="$R
[!!] Android Auto permission list NOT visible ($PERM)"
    fi

    # 2. Android Auto package state
    if ! pkg_installed $AA_PKG; then
        R="$R
[!!] Android Auto is not installed"
        [ -z "$PROBLEM" ] && PROBLEM="Android Auto is not installed"
    else
        DUMP=$(dumpsys package $AA_PKG 2>/dev/null)
        AA_VER=$(echo "$DUMP" | grep -m1 'versionName=' | sed 's/.*versionName=//')
        AA_CODE=$(echo "$DUMP" | grep -m1 'codePath=' | sed 's/.*codePath=//')
        R="$R
Android Auto version $AA_VER
  code: $AA_CODE"
        if echo "$DUMP" | grep -m1 -E 'private(Pkg)?Flags=' | grep -qw PRIVILEGED; then
            R="$R
[OK] Android Auto is a PRIVILEGED system app"
        else
            R="$R
[!!] Android Auto is NOT privileged: it runs as a normal app
     (a normal app only shows media apps, no navigation apps)"
            [ -z "$PROBLEM" ] && PROBLEM="Android Auto is not a privileged system app"
        fi
        case "$AA_CODE" in
            /data/app/*) ;;
            *)
                R="$R
[!!] Android Auto is still the stub: update it with Aurora Store
     (Root installer)"
                [ -z "$PROBLEM" ] && PROBLEM="Android Auto is still the stub, update it with Aurora Store"
                ;;
        esac
        AA_INST=$(installer_of $AA_PKG)
        if [ "$AA_INST" = "com.android.vending" ]; then
            R="$R
[OK] Android Auto installed as Play Store"
        else
            R="$R
[--] Android Auto installer: ${AA_INST:-none}"
        fi
        if [ "$API" -ge 31 ]; then
            HOLDERS=$(cmd role get-role-holders android.app.role.SYSTEM_AUTOMOTIVE_PROJECTION 2>/dev/null)
            if echo "$HOLDERS" | grep -q $AA_PKG; then
                R="$R
[OK] Android Auto holds the automotive projection role"
            else
                R="$R
[!!] Android Auto does NOT hold the automotive projection role
     (the overlay is not applied)"
                [ -z "$WARN" ] && WARN="projection role missing"
            fi
        fi
    fi

    # 3. Overlay (installed and enabled: "[x]")
    OV=$(cmd overlay list 2>/dev/null | grep com.nikgapps.overlay.androidauto)
    case "$OV" in
        *'[x]'*) R="$R
[OK] Overlay enabled: $(echo $OV)" ;;
        '') R="$R
[!!] Overlay com.nikgapps.overlay.androidauto not found" ;;
        *) R="$R
[!!] Overlay present but NOT enabled: $(echo $OV)" ;;
    esac

    # 4. Stubs for Google apps
    for P in com.google.android.apps.maps com.google.android.tts com.google.android.googlequicksearchbox; do
        if pkg_installed $P; then
            R="$R
[OK] $P installed"
        else
            R="$R
[--] $P not installed"
        fi
    done

    # 5. Navigation apps and who installed them
    if companion_accepts_all; then COMPANION=yes; else COMPANION=no; fi
    NAV_FOUND=""
    # Known apps plus every app that offers an Android Auto navigation
    # service (Car App Library), so apps missing from the list are seen too
    CAR_NAV=$(cmd package query-services $QF --brief -a androidx.car.app.CarAppService \
        -c androidx.car.app.category.NAVIGATION 2>/dev/null \
        | sed -n 's|^ *\([A-Za-z0-9_.]*\)/.*|\1|p')
    for P in $(printf '%s\n' $NAV_PKGS $CAR_NAV | awk '!seen[$0]++'); do
        pkg_installed $P || continue
        # The fake Google Maps stub of this module is not a navigation app
        if [ "$P" = com.google.android.apps.maps ]; then
            case "$(path_of $P)" in */app/Maps/*) continue ;; esac
        fi
        I=$(installer_of $P)
        NAV_FOUND="$NAV_FOUND $P"
        if [ "$I" = "com.android.vending" ]; then
            R="$R
[OK] navigation app $P installed as Play Store"
        elif [ "$COMPANION" = yes ]; then
            R="$R
[OK] navigation app $P (installer: ${I:-none})
     accepted through microG Companion, only while connected
     to the car (the phone's launcher settings may not list it)"
        else
            R="$R
[!!] navigation app $P installer: ${I:-none}
     -> Android Auto hides it: update microG Companion, or
        reinstall the app as Play Store (Aurora Store, Root installer)"
            [ -z "$WARN" ] && WARN="$P not installed as Play Store"
        fi
    done
    [ -z "$NAV_FOUND" ] && R="$R
[--] no known navigation app found"

    STATUS_REPORT="$R"
    if [ -n "$PROBLEM" ]; then
        STATUS_SHORT="❌ $PROBLEM. Press Action for the full report."
    elif [ -n "$WARN" ]; then
        STATUS_SHORT="⚠️ AA privileged and OK, but: $WARN. Press Action for the full report."
    else
        STATUS_SHORT="✅ Android Auto is a privileged system app. Press Action for the full report."
    fi
}

# Show STATUS_SHORT as module description (KernelSU 3.x: config override;
# Magisk and older KernelSU: module.prop)
set_description() {
    # --temp: cleared at every boot, so a disabled module does not keep
    # showing an old status. The delete removes the persistent value that
    # 0.7.0 wrote.
    if [ "$KSU" = "true" ] && command -v ksud >/dev/null 2>&1; then
        KSU_MODULE=aa4mg ksud module config delete override.description >/dev/null 2>&1
        KSU_MODULE=aa4mg ksud module config set --temp override.description "$1" >/dev/null 2>&1 && return 0
    fi
    [ -f "$MODDIR/module.prop" ] || return 1
    # sed with a delimiter that cannot appear in the text
    ESC=$(printf '%s' "$1" | sed 's/[\\&|]/\\&/g')
    sed -i "s|^description=.*|description=$ESC|" "$MODDIR/module.prop"
}

# Copy that customize.sh could not do because Android Auto had no data
# folder yet; the module's copy of the file is deleted afterwards.
do_pending_setup() {
    [ -f "$MODDIR/.pending_gearhead_pb" ] || return 0
    AA_PATH=/data/data/$AA_PKG
    PB=files/phenotype/shared/$AA_PKG.pb
    [ -d "$AA_PATH" ] || return 0
    if [ ! -f "$AA_PATH/$PB" ]; then
        # A refused copy (unsafe path) is not retried at every boot
        copy_into_app_data "$AA_PATH" "$MODDIR/data/data/$AA_PKG/$PB" "$AA_PATH/$PB"
    fi
    rm -f "$MODDIR/.pending_gearhead_pb"
    rm -rf "$MODDIR/data"
}

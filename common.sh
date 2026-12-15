#!/system/bin/sh
# Shared helpers for customize.sh, service.sh and action.sh.
# Works with Magisk, KernelSU, KernelSU Next and APatch (busybox ash).

AA_PKG=com.google.android.projection.gearhead

# Navigation apps commonly used with Android Auto (checked by the report)
NAV_PKGS="com.google.android.apps.maps com.waze net.osmand net.osmand.plus \
com.generalmagic.magicearth app.organicmaps app.comaps.fdroid app.comaps.google \
com.here.app.maps com.sygic.aura com.tomtom.gplay.navapp com.mapfactor.navigator \
de.blitzer.plus cz.seznam.mapy"

# True if a KernelSU metamodule (the thing that mounts module files on
# KernelSU 3.x and KernelSU Next 3.x) is installed and not disabled.
has_metamodule() {
    [ -e /data/adb/metamodule ] && return 0
    for PROP in /data/adb/modules/*/module.prop /data/adb/modules_update/*/module.prop; do
        [ -f "$PROP" ] || continue
        MDIR="${PROP%/module.prop}"
        if [ -f "$MDIR/disable" ] || [ -f "$MDIR/remove" ]; then
            continue
        fi
        grep -qE '^metamodule=(1|true)' "$PROP" && return 0
    done
    return 1
}

# Name of the active metamodule, if any
metamodule_name() {
    for PROP in /data/adb/modules/*/module.prop; do
        [ -f "$PROP" ] || continue
        MDIR="${PROP%/module.prop}"
        [ -f "$MDIR/disable" ] && continue
        if grep -qE '^metamodule=(1|true)' "$PROP"; then
            grep -m1 '^name=' "$PROP" | cut -d= -f2-
            return 0
        fi
    done
}

# Enabled module whose id or name matches the pattern (case-insensitive)
module_present() {
    for PROP in /data/adb/modules/*/module.prop; do
        [ -f "$PROP" ] || continue
        MDIR="${PROP%/module.prop}"
        [ -f "$MDIR/disable" ] && continue
        grep -qiE "^(id|name)=.*($1)" "$PROP" && return 0
    done
    return 1
}

# Copy a file into an app's data folder with the app's owner and SELinux
# label (taken from the app folder itself, categories included).
# $1 = app data dir, $2 = source file, $3 = destination file
copy_into_app_data() {
    APP_DIR="${1%/}"
    SRC="$2"
    DST="$3"
    OWNER=$(stat -c '%u' "$APP_DIR")
    GROUP=$(stat -c '%g' "$APP_DIR")
    CTX=$(/system/bin/ls -dZ "$APP_DIR" | awk '{print $1}')
    mkdir -p "$(dirname "$DST")"
    cp -f "$SRC" "$DST"
    chown "$OWNER:$GROUP" "$DST"
    chmod 0660 "$DST"
    [ -n "$CTX" ] && /system/bin/chcon "$CTX" "$DST"
    # Folders we created below the app folder
    D="$(dirname "$DST")"
    while [ "$D" != "$APP_DIR" ] && [ "$D" != "/" ]; do
        chown "$OWNER:$GROUP" "$D"
        chmod 0771 "$D"
        [ -n "$CTX" ] && /system/bin/chcon "$CTX" "$D"
        D="$(dirname "$D")"
    done
}

# Installer package of an app ("" if the app is not installed)
installer_of() {
    dumpsys package "$1" 2>/dev/null | grep 'installerPackageName=' | head -n1 | sed 's/.*installerPackageName=//'
}

pkg_installed() {
    pm path "$1" >/dev/null 2>&1
}

# Fills STATUS_SHORT (one line for the module description) and
# STATUS_REPORT (full text for the Action button).
# Uses $MODDIR for the module folder.
aa4mg_check() {
    API=$(getprop ro.build.version.sdk)
    if [ "$API" -ge 33 ]; then PART=/product; else PART=/system; fi
    STUB="$PART/priv-app/AndroidAutoStubPrebuilt/AndroidAutoStubPrebuilt.apk"
    PERM="$PART/etc/permissions/com.google.android.projection.gearhead.xml"

    R="Android API $API"
    if [ "$KSU" = "true" ]; then
        MM=$(metamodule_name)
        if [ -n "$MM" ]; then
            R="$R
Root: KernelSU, metamodule: $MM"
        elif has_metamodule; then
            R="$R
Root: KernelSU, metamodule: yes"
        else
            R="$R
Root: KernelSU, metamodule: NONE"
        fi
    elif [ "$APATCH" = "true" ]; then
        R="$R
Root: APatch"
    else
        R="$R
Root: Magisk"
    fi

    PROBLEM=""
    WARN=""

    # 1. Are the module files visible on the system?
    if [ -f "$STUB" ]; then
        R="$R
[OK] Android Auto stub visible in $PART/priv-app"
    else
        R="$R
[!!] Android Auto stub NOT visible ($STUB)"
        PROBLEM="module files not visible on the system"
        if [ "$KSU" = "true" ] && ! has_metamodule; then
            PROBLEM="no KernelSU metamodule: module files are not mounted"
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
    DUMP=$(dumpsys package $AA_PKG 2>/dev/null)
    if ! pkg_installed $AA_PKG; then
        R="$R
[!!] Android Auto is not installed"
        [ -z "$PROBLEM" ] && PROBLEM="Android Auto is not installed"
    else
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
        AA_INST=$(echo "$DUMP" | grep -m1 'installerPackageName=' | sed 's/.*installerPackageName=//')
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

    # 3. Overlay
    OV=$(cmd overlay list 2>/dev/null | grep com.nikgapps.overlay.androidauto)
    if [ -n "$OV" ]; then
        R="$R
[OK] Overlay: $(echo $OV)"
    else
        R="$R
[!!] Overlay com.nikgapps.overlay.androidauto not found"
    fi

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
    NAV_FOUND=""
    for P in $NAV_PKGS; do
        pkg_installed $P || continue
        # The fake Google Maps stub of this module is not a navigation app
        if [ "$P" = com.google.android.apps.maps ] && \
            dumpsys package $P 2>/dev/null | grep 'codePath=' | head -n1 | grep -q '/app/Maps'; then
            continue
        fi
        I=$(installer_of $P)
        NAV_FOUND="$NAV_FOUND $P"
        if [ "$I" = "com.android.vending" ]; then
            R="$R
[OK] navigation app $P installed as Play Store"
        else
            R="$R
[!!] navigation app $P installer: ${I:-none}
     -> Android Auto hides it: reinstall it as Play Store
        (Aurora Store, Root installer)"
            [ -z "$WARN" ] && WARN="$P not installed as Play Store"
        fi
    done
    [ -z "$NAV_FOUND" ] && R="$R
[--] no known navigation app found"

    # 6. XLauncher Unlocked needs LSPosed, which needs Zygisk
    if pkg_installed com.google.android.projection.gearhead.xunlocked; then
        R="$R
[OK] XLauncher Unlocked installed"
    else
        R="$R
[--] XLauncher Unlocked not installed"
    fi
    if [ "$KSU" = "true" ] || [ "$APATCH" = "true" ]; then
        # ZygiskNext (id zygisksu), ReZygisk, NeoZygisk; not LSPosed (id zygisk_lsposed)
        if module_present 'zygisksu|zygisk ?next|rezygisk|neozygisk'; then
            R="$R
[OK] Zygisk module present (ZygiskNext / ReZygisk / NeoZygisk)"
        else
            R="$R
[--] no Zygisk module: LSPosed (needed by XLauncher for apps
     outside the Play Store) cannot work"
        fi
    fi
    if module_present 'lsposed'; then
        R="$R
[OK] LSPosed present: in LSPosed enable XLauncher Unlocked for
     Android Auto AND for every navigation app"
    else
        R="$R
[--] LSPosed not found: navigation apps not installed from the
     Play Store will stay hidden"
    fi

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
    if [ "$KSU" = "true" ] && command -v ksud >/dev/null 2>&1; then
        KSU_MODULE=aa4mg ksud module config set override.description "$1" >/dev/null 2>&1 && return 0
    fi
    [ -f "$MODDIR/module.prop" ] || return 1
    # sed with a delimiter that cannot appear in the text
    ESC=$(printf '%s' "$1" | sed 's/[\\&|]/\\&/g')
    sed -i "s|^description=.*|description=$ESC|" "$MODDIR/module.prop"
}

# Things that customize.sh could not do because an app was not installed yet
do_pending_setup() {
    GMS_PATH=/data/data/com.google.android.gms
    if [ -f "$MODDIR/.pending_phenotype_db" ] && [ -d "$GMS_PATH" ]; then
        if [ ! -f "$GMS_PATH/databases/phenotype.db" ]; then
            copy_into_app_data "$GMS_PATH" \
                "$MODDIR/data/data/com.google.android.gms/databases/phenotype.db" \
                "$GMS_PATH/databases/phenotype.db"
        fi
        rm -f "$MODDIR/.pending_phenotype_db"
    fi
    AA_PATH=/data/data/$AA_PKG
    PB=files/phenotype/shared/$AA_PKG.pb
    if [ -f "$MODDIR/.pending_gearhead_pb" ] && [ -d "$AA_PATH" ]; then
        if [ ! -f "$AA_PATH/$PB" ]; then
            copy_into_app_data "$AA_PATH" "$MODDIR/data/data/$AA_PKG/$PB" "$AA_PATH/$PB"
        fi
        rm -f "$MODDIR/.pending_gearhead_pb"
    fi
}

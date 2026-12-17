#!/system/bin/sh

# Define "detect Volume key input" helper
chooseport() {
    [ -n "$1" ] && local DELAY=$1 || local DELAY=10
    [ "$2" = "YES" ] && local DEFAULT=$2 || local DEFAULT="NO"
    local START_TIMESTAMP=$(date +%s)
    local REMAINING_DELAY=$DELAY

    ui_print "Please answer within $DELAY seconds or $DEFAULT will be assumed."

    while [ "$REMAINING_DELAY" -gt 0 ]; do
        timeout ${REMAINING_DELAY}s /system/bin/getevent -lqc 1 > "$TMPDIR/events" 2>/dev/null &
        wait $! 2>/dev/null # hide "Terminated" message
        if grep -q 'KEY_VOLUMEUP *DOWN' "$TMPDIR/events"; then
            ui_print "Volume UP (+) = YES detected!"
            return 0 # 0 = True
        elif grep -q 'KEY_VOLUMEDOWN *DOWN' "$TMPDIR/events"; then
            ui_print "Volume DOWN (-) = NO detected!"
            return 1 # 1 = False
        fi
        REMAINING_DELAY=$(($START_TIMESTAMP + $DELAY - $(date +%s)))
    done

    ui_print "Volume key could not be detected..."
    if [ "$DEFAULT" = "YES" ] ; then
        ui_print "Volume UP (+) = YES assumed!"
        return 0 # 0 = True
    else
        ui_print "Volume DOWN (-) = NO assumed!"
        return 1 # 1 = False
    fi
}

INSTALLED_APPS=""

# ---------------------------------------------------------------------------
# Root solution checks (Magisk / KernelSU / KernelSU Next / APatch)
# ---------------------------------------------------------------------------
# Since KernelSU 3.x (and KernelSU Next 3.x) the root solution itself no longer
# mounts the "system" folder of modules: a *metamodule* has to do it
# (meta-overlayfs, meta-hybrid_mount, NoMount, ...).
# Without one, the Android Auto stub, its permissions and its overlay are never
# placed on /product: Android Auto then runs as a normal user app, which only
# shows media apps (no navigation apps).
. "$MODPATH/common.sh"

ui_print ""
if [ "$KSU" = "true" ]; then
    ui_print "Root: KernelSU / KernelSU Next ${KSU_VER:-} (version code ${KSU_VER_CODE:-unknown}), Android API $API"
    # Older KernelSU versions mounted modules by themselves;
    # from 3.x a metamodule is required.
    if has_metamodule; then
        ui_print "Metamodule found: system files will be mounted."
    else
        ui_print ""
        ui_print "!!! WARNING: no KernelSU metamodule found !!!"
        ui_print "KernelSU 3.x does NOT mount module files on its own."
        ui_print "If your KernelSU is 3.x or newer, install a metamodule"
        ui_print "(meta-overlayfs from the KernelSU releases,"
        ui_print " meta-hybrid_mount or NoMount), then reboot."
        ui_print "Without it Android Auto stays a normal app and shows"
        ui_print "ONLY media apps, no navigation apps."
        ui_print ""
    fi
elif [ "$APATCH" = "true" ]; then
    ui_print "Root: APatch ${APATCH_VER:-} (${APATCH_VER_CODE:-?}), Android API $API"
    # APatch 11219 and newer mount module files only through a metamodule
    if needs_metamodule && ! has_metamodule; then
        ui_print ""
        ui_print "!!! WARNING: no metamodule found !!!"
        ui_print "APatch 11219+ does NOT mount module files on its own."
        ui_print "Install a metamodule (meta-overlayfs, meta-hybrid_mount,"
        ui_print "NoMount, ...), then reboot."
        ui_print "Without it Android Auto stays a normal app and shows"
        ui_print "ONLY media apps, no navigation apps."
        ui_print ""
    fi
else
    ui_print "Root: Magisk ${MAGISK_VER:-} (${MAGISK_VER_CODE:-?}), Android API $API"
fi

# Supported: Android 11 (API 30) to Android 17 (API 37)
if [ "$API" -lt 30 ] || [ "$API" -gt 37 ]; then
    ui_print ""
    ui_print "!!! WARNING: Android API $API is not supported !!!"
    ui_print "aa4mg supports Android 11 to 17 (API 30 to 37)."
    if [ "$API" -gt 37 ]; then
        ui_print "The Android 17 files will be installed: they may not work."
    fi
    ui_print ""
fi

# Initialize installation
ui_print ""
ui_print "Installing AA dependency stubs for MicroG"
ui_print ""
ui_print "*** Please answer using volume keys ***"
ui_print "*** Volume UP (+)   = YES           ***"
ui_print "*** Volume DOWN (-) = NO            ***"

# Request if Fake Google Maps stub dependency should be installed
ui_print ""
ui_print "*** Install Fake Google Maps stub? ***"
ui_print "(a.k.a. com.google.android.apps.maps)"
ui_print ""
if chooseport 20 "NO"; then # 0 = True, why shell why..
    ui_print "Fake Google Maps stub will be installed on next reboot!"
    INSTALLED_APPS="Google Maps stub"
else
    rm -r "$MODPATH/system/product/app/Maps";
    ui_print "Excluded Fake Google Maps stub from installation..."
fi

# Request if Fake Google Speech Services stub dependency should be installed
ui_print ""
ui_print "*** Install Fake Google Speech Services stub? ***"
ui_print "(a.k.a. com.google.android.tts)"
ui_print ""
if chooseport 10 "NO"; then # 0 = True, why shell why..
    ui_print "Fake Google Speech Services stub will be installed on next reboot!"
    [ -n "$INSTALLED_APPS" ] && INSTALLED_APPS="$INSTALLED_APPS,"
    INSTALLED_APPS="${INSTALLED_APPS}Google Speech Services stub"
else
    rm -r "$MODPATH/system/product/app/GoogleTTS";
    ui_print "Excluded Fake Google Speech Services stub from installation..."
fi

# Request if Fake Google Search stub dependency should be installed
ui_print ""
ui_print "*** Install Fake Google Search stub? ***"
ui_print "(a.k.a. com.google.android.googlequicksearchbox)"
ui_print ""
if chooseport 10 "NO"; then # 0 = True, why shell why..
    ui_print "Fake Google Search stub will be installed on next reboot!"
    [ -n "$INSTALLED_APPS" ] && INSTALLED_APPS="$INSTALLED_APPS,"
    INSTALLED_APPS="${INSTALLED_APPS}Google Search stub"
else
    rm -r "$MODPATH/system/product/priv-app/Velvet";
    ui_print "Excluded Fake Google Search stub from installation..."
fi

# Earlier versions also copied a phenotype.db of Google Play services into
# microG's data folder: microG never reads that file (it provides the
# Android Auto flags itself), so it is no longer shipped.
ui_print ""

AA_PATH=/data/data/com.google.android.projection.gearhead/
PHENOTYPE_PB_PATH="$AA_PATH"files/phenotype/shared/

# Setup "vanilla" com.google.android.projection.gearhead.pb binary file.
# CoolWalk requirement, file cannot be modified..
# Only possible once Android Auto has its data folder: on a fresh install
# (Android Auto not installed yet) service.sh does it at a later boot,
# instead of creating the folder here with the wrong owner.
if [ -d "$AA_PATH" ] ; then
    if [ ! -f "${PHENOTYPE_PB_PATH}com.google.android.projection.gearhead.pb" ] ; then
        ui_print "Setting up additional dependencies..."
        copy_into_app_data "$AA_PATH" \
            "$MODPATH""$PHENOTYPE_PB_PATH"com.google.android.projection.gearhead.pb \
            "$PHENOTYPE_PB_PATH"com.google.android.projection.gearhead.pb \
            || ui_print "Skipped: unexpected link or file in Android Auto's data folder"
    fi
else
    touch "$MODPATH/.pending_gearhead_pb"
fi
# The module keeps its copy of the file only while the copy is pending
[ -f "$MODPATH/.pending_gearhead_pb" ] || rm -rf "$MODPATH/data"

# Android Auto stub, overlay and permission list: Android 12L, 13, 15, 16
# and 17 (and newer) use the files of the NikGapps Android Auto addon of
# that version (folders a12l, a13, a15, a16, a17; see aa4mg_files_dir in
# common.sh). Android 11, 12 and 14 keep the files in system/product.
# Each overlay needs its own Android version.
FILES_DIR=$(aa4mg_files_dir "$API")
if [ -n "$FILES_DIR" ] ; then
    ui_print "Android API $API: using the Android Auto files of $FILES_DIR (NikGapps)"
    cp -f "$MODPATH/$FILES_DIR/priv-app/AndroidAutoStubPrebuilt/AndroidAutoStubPrebuilt.apk" \
        "$MODPATH/system/product/priv-app/AndroidAutoStubPrebuilt/AndroidAutoStubPrebuilt.apk"
    cp -f "$MODPATH/$FILES_DIR/overlay/AndroidAutoOverlay.apk" \
        "$MODPATH/system/product/overlay/AndroidAutoOverlay.apk"
    # a16 has no list of its own: the one in system/product is the same file
    if [ -f "$MODPATH/$FILES_DIR/etc/permissions/com.google.android.projection.gearhead.xml" ] ; then
        cp -f "$MODPATH/$FILES_DIR/etc/permissions/com.google.android.projection.gearhead.xml" \
            "$MODPATH/system/product/etc/permissions/com.google.android.projection.gearhead.xml"
    fi
fi
rm -rf "$MODPATH/a12l" "$MODPATH/a13" "$MODPATH/a15" "$MODPATH/a16" "$MODPATH/a17"
# The files above were chosen for this Android version: the report warns
# when Android is upgraded later
echo "$API" > "$MODPATH/.install_api"

# At this point, the module is ready for /product (Android 12L and newer,
# as NikGapps does); Android 11 and 12 get the files in /system
if [ "$(aa4mg_partition "$API")" = /system ] ; then
    mv "$MODPATH"/system/product/* "$MODPATH/system/"
    rm -rf "$MODPATH/system/product"
fi

if [ "$API" -lt 31 ] ; then
    # is this really needed for A11?
    if [ -f "$MODPATH/system/priv-app/Velvet/Velvet.apk" ] ; then
        mkdir -p "$MODPATH/system/app/QuickSearchBox"
        mv "$MODPATH/system/priv-app/Velvet/Velvet.apk" "$MODPATH/system/app/QuickSearchBox/QuickSearchBox.apk"
        rm -rf "$MODPATH/system/priv-app/Velvet"
    fi
fi

# Finish installation, dependency APKs will automatically be installed on reboot
ui_print ""
ui_print "Installation of"
ui_print "    Android Auto 4 MicroG"
IFS=','
for INSTALLED_APP in $INSTALLED_APPS ; do
    ui_print "    $INSTALLED_APP"
done
ui_print "successful! 🎉"
ui_print ""
ui_print "*** Please re-boot your device,                      ***"
ui_print "*** and then update Android Auto (e.g. with Aurora)! ***"
ui_print ""
if [ "$KSU" = "true" ] ; then
    ui_print ""
    ui_print "*** KernelSU: after reboot, the module description    ***"
    ui_print "*** in the manager says whether Android Auto is a     ***"
    ui_print "*** privileged system app (needed for navigation).    ***"
    ui_print "*** The Action button shows a full report.            ***"
fi
ui_print ""
ui_print ""
ui_print ""



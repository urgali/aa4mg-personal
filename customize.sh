#!/bin/bash

# Define "detect Volume key input" helper
chooseport() {
    [ -n "$1" ] && local DELAY=$1 || local DELAY=10
    [ "$2" = "YES" ] && local DEFAULT=$2 || local DEFAULT="NO"
    local START_TIMESTAMP=$(date +%s)
    local REMAINING_DELAY=$DELAY

    ui_print "Please answer within $DELAY seconds or $DEFAULT will be assumed."

    while [ "$REMAINING_DELAY" -gt 0 ]; do
        timeout ${REMAINING_DELAY}s /system/bin/getevent -lqc 1 2>&1 > $TMPDIR/events &
        wait $! 2>/dev/null # hide "Terminated" message
        if (`grep -q 'KEY_VOLUMEUP *DOWN' $TMPDIR/events`); then
            ui_print "Volume UP (+) = YES detected!"
            return 0 # 0 = True
        elif (`grep -q 'KEY_VOLUMEDOWN *DOWN' $TMPDIR/events`); then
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
# (meta-overlayfs, meta-magic_mount, meta-hybrid_mount, ...).
# Without one, the Android Auto stub, its permissions and its overlay are never
# placed on /product: Android Auto then runs as a normal user app, which only
# shows media apps (no navigation apps).
. "$MODPATH/common.sh"

ui_print ""
if [ "$KSU" = "true" ]; then
    [ "$KSU_NEXT" = "true" ] && ROOT_NAME="KernelSU Next" || ROOT_NAME="KernelSU"
    ui_print "Root: $ROOT_NAME (version code ${KSU_VER_CODE:-unknown}), Android API $API"
    # Older KernelSU versions mounted modules by themselves;
    # from 3.x a metamodule is required.
    if has_metamodule; then
        ui_print "Metamodule found: system files will be mounted."
    else
        ui_print ""
        ui_print "!!! WARNING: no KernelSU metamodule found !!!"
        ui_print "KernelSU 3.x does NOT mount module files on its own."
        ui_print "If your KernelSU is 3.x or newer, install a metamodule"
        ui_print "(meta-overlayfs from the KernelSU releases, or"
        ui_print " meta-magic_mount), then reboot."
        ui_print "Without it Android Auto stays a normal app and shows"
        ui_print "ONLY media apps, no navigation apps."
        ui_print ""
    fi
elif [ "$APATCH" = "true" ]; then
    ui_print "Root: APatch, Android API $API"
else
    ui_print "Root: Magisk ${MAGISK_VER:-} (${MAGISK_VER_CODE:-?}), Android API $API"
fi

# Initialize installation
ui_print ""
ui_print "Installing AA dependency stubs for MicroG"
ui_print "+ XLauncher Unlocked..."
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

# Ask for Android Auto - XLauncher Unlocked
ui_print ""
ui_print "*** Install Android Auto - XLauncher Unlocked? ***"
ui_print "*** Recommended for enabling 3rd party apps    ***"
ui_print ""
AAXLU="true"
if chooseport 10 "YES"; then
    ui_print "Android Auto - XLauncher Unlocked will be installed on next reboot!"
    [ -n "$INSTALLED_APPS" ] && INSTALLED_APPS="$INSTALLED_APPS,"
    INSTALLED_APPS="${INSTALLED_APPS}Android Auto - XLauncher Unlocked"
else
    rm -r "$MODPATH/system/product/app/XLauncherUnlocked";
    ui_print "Excluded Android Auto - XLauncher Unlocked from installation..."
    AAXLU="false"
fi

# Setup "vanilla" phenotype.db SQLite database, pre-patched with AA-Tweaker.
# Used to make Android Auto + apps work correctly, can be patched further with AA-Tweaker / manually.
ui_print ""

GMS_PATH=/data/data/com.google.android.gms/
PHENOTYPE_DB_PATH="$GMS_PATH"databases/
COPY_PHENOTYPE_DB="true"

if [ ! -d "$GMS_PATH" ] ; then
    ui_print "microG (com.google.android.gms) data folder not found:"
    ui_print "skipping phenotype.db (it will be set up at next boot)."
    COPY_PHENOTYPE_DB="false"
    touch "$MODPATH/.pending_phenotype_db"
elif [ -f "${PHENOTYPE_DB_PATH}/phenotype.db" ] ; then
    ui_print "*** Overwrite pre-existing phenotyope.db? ***"
    ui_print ""
    if chooseport 10 "NO"; then
        ui_print "Overwriting phenotype.db"
    else
        ui_print "Keeping pre-existing phenotype.db"
        COPY_PHENOTYPE_DB="false"
    fi
fi

if [ "$COPY_PHENOTYPE_DB" = "true" ] ; then
    ui_print "Creating initial 'phenotype.db'..."
    copy_into_app_data "$GMS_PATH" \
        "$MODPATH""$PHENOTYPE_DB_PATH"phenotype.db \
        "$PHENOTYPE_DB_PATH"phenotype.db
fi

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
            "$PHENOTYPE_PB_PATH"com.google.android.projection.gearhead.pb
    fi
else
    touch "$MODPATH/.pending_gearhead_pb"
fi

# Android 16 (API 36): use the Android Auto stub, overlay and permissions
# taken from NikGapps-Addon-16-AndroidAuto-20260222.
# The A16 overlay needs API 36; older Android versions keep the previous files.
if [ "$API" -ge 36 ] ; then
    ui_print "Android 16+: using the Android 16 Android Auto stub and overlay"
    cp -f "$MODPATH/a16/priv-app/AndroidAutoStubPrebuilt/AndroidAutoStubPrebuilt.apk" \
        "$MODPATH/system/product/priv-app/AndroidAutoStubPrebuilt/AndroidAutoStubPrebuilt.apk"
    cp -f "$MODPATH/a16/overlay/AndroidAutoOverlay.apk" \
        "$MODPATH/system/product/overlay/AndroidAutoOverlay.apk"
    # The precompiled oat files belong to the old stub
    rm -rf "$MODPATH/system/product/priv-app/AndroidAutoStubPrebuilt/oat"
fi
rm -rf "$MODPATH/a16"

# At this point, the module is ready for A13
# We need to make some changes for A11 and A12
if [ $API -lt 33 ] ; then
    mv $MODPATH/system/product/* $MODPATH/system/
    rm -rf $MODPATH/system/product
fi

if [ $API -lt 31 ] ; then
    # is this really needed for A11?
    if [ -f "$MODPATH/system/priv-app/Velvet/Velvet.apk" ] ; then
        mkdir -p $MODPATH/system/app/QuickSearchBox
        mv $MODPATH/system/priv-app/Velvet/Velvet.apk $MODPATH/system/app/QuickSearchBox/QuickSearchBox.apk
        rm -rf $MODPATH/system/priv-app/Velvet

        ls $MODPATH/system/app/QuickSearchBox -1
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
ui_print "successfull! 🎉"
ui_print ""
ui_print "*** Please re-boot your device,                      ***"
ui_print "*** and then update Android Auto (e.g. with Aurora)! ***"
ui_print ""
if [ $AAXLU = "true" ] ; then
    ui_print "*** Please also have a look at the README            ***"
    ui_print "*** for instructions on how to activate              ***"
    ui_print "*** XLauncher Unlocked's XPosed module               ***"
fi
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



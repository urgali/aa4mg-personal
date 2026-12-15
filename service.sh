#!/system/bin/sh
# Runs at every boot (late_start service), with Magisk, KernelSU and APatch.
MODDIR=${0%/*}
. "$MODDIR/common.sh"

# Wait for the end of the boot (at most 5 minutes)
i=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ $i -lt 60 ]; do
    sleep 5
    i=$((i + 1))
done
# Let the package manager settle
sleep 20

do_pending_setup

aa4mg_check
printf '%s\n' "$STATUS_REPORT" > "$MODDIR/status.txt"
set_description "$STATUS_SHORT"

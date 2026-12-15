#!/system/bin/sh
# "Action" button in the Magisk / KernelSU / APatch manager:
# prints the full Android Auto report.
MODDIR=${0%/*}
. "$MODDIR/common.sh"

do_pending_setup
aa4mg_check
printf '%s\n' "$STATUS_REPORT" > "$MODDIR/status.txt"
set_description "$STATUS_SHORT"

echo "Android Auto 4 MicroG - report"
echo "=============================="
printf '%s\n' "$STATUS_REPORT"
echo ""
echo "$STATUS_SHORT"
echo ""
echo "(saved in $MODDIR/status.txt)"

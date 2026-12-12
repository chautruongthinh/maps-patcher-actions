[ "$KSU" = true ] || abort "Install using KernelSU Manager."
. "$MODPATH/maps.sh"
target=$(maps_base)
[ -f "$target" ] || abort "Install stock Google Maps for the device owner first."
/system/bin/pm path --user 0 com.google.android.gms | grep -q '^package:' || abort "Google Play services is required."
if ! matches_hash "$target" "$MODPATH/stock.sha256"; then
    # An update may run while this module's previous payload is mounted.
    installed=/data/adb/modules/gmaps_stock_gms
    [ -f "$installed/stock.sha256" ] && [ -f "$installed/payload.sha256" ] &&
        [ "$(cat "$installed/stock.sha256")" = "$(cat "$MODPATH/stock.sha256")" ] &&
        matches_hash "$target" "$installed/payload.sha256" ||
        abort "Maps base.apk does not match this build. Disable any other Maps module and reboot first."
fi
matches_hash "$MODPATH/maps.apk" "$MODPATH/payload.sha256" || abort "Damaged Maps module payload."
set_perm "$MODPATH/boot-completed.sh" 0 0 0755
set_perm "$MODPATH/maps.apk" 0 0 0644
ui_print "- Matched the installed Google Maps base APK. Reboot to activate."

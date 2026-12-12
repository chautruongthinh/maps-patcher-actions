[ "$KSU" = true ] || abort "Install using KernelSU Manager."
. "$MODPATH/maps.sh"
target=$(maps_base)
[ -f "$target" ] || abort "Install stock Google Maps for the device owner first."
/system/bin/pm path --user 0 com.google.android.gms | grep -q '^package:' || abort "Google Play services is required."
matches_hash "$target" "$MODPATH/stock.sha256" || abort "Maps base.apk does not match this build. If a previous module is active, disable it and reboot first."
matches_hash "$MODPATH/maps.apk" "$MODPATH/payload.sha256" || abort "Damaged Maps module payload."
set_perm "$MODPATH/boot-completed.sh" 0 0 0755
set_perm "$MODPATH/maps.apk" 0 0 0644
ui_print "- Matched the installed Google Maps base APK. Reboot to activate."

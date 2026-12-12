#!/system/bin/sh
MODDIR=${0%/*}
BB=/data/adb/ksu/bin/busybox
# Mount in init's namespace after Package Manager finishes scanning the stock APK.
if [ "$1" != "--global" ]; then
    # Android's package and activity services can write to a pipe, but not our private log.
    output=$("$BB" nsenter -t 1 -m -- "$BB" sh -o standalone "$0" --global </dev/null 2>&1)
    result=$?
    printf '%s\n' "$output" >"$MODDIR/status.log"
    exit "$result"
fi
set -eu
. "$MODDIR/maps.sh"
target=$(maps_base)
if [ ! -f "$target" ]; then
    echo "Skipped. Package Manager did not return an installed Google Maps base.apk."
    exit 1
fi
if [ "$MODDIR/maps.apk" -ef "$target" ]; then
    echo "Google Maps module is already mounted on $target"
    exit 0
fi
if ! matches_hash "$target" "$MODDIR/stock.sha256"; then
    echo "Skipped. The installed Maps base.apk does not match stock.sha256."
    exit 0
fi
matches_hash "$MODDIR/maps.apk" "$MODDIR/payload.sha256" || { echo "Damaged module payload."; exit 1; }
context=$(ls -Zd "$target" | awk '{print $1}')
chcon "$context" "$MODDIR/maps.apk"
mount -o bind "$MODDIR/maps.apk" "$target"
if ! [ "$MODDIR/maps.apk" -ef "$target" ]; then
    umount "$target"
    echo "Mount verification failed."
    exit 1
fi
# Close any preloaded Maps process so its next launch opens the mounted file.
if pidof "$maps_package" >/dev/null; then
    /system/bin/am force-stop --user current "$maps_package"
fi
echo "Mounted Google Maps successfully on $target"

# Sourced by KernelSU's BusyBox shell.
maps_package=com.google.android.apps.maps

maps_base() {
    # Package Manager lists the base first, followed by ABI/language/density splits.
    /system/bin/pm path --user 0 "$maps_package" | sed -n '1s/^package://p'
}

matches_hash() {
    [ -f "$1" ] && [ "$(sha256sum "$1" | cut -d ' ' -f 1)" = "$(cat "$2")" ]
}

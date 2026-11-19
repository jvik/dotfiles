#!/usr/bin/env bash
# Raise an output to its full-rate mode, but only when its link can carry it.
#
#   full-rate-if-link-allows.sh <output> <full-rate WxH@Hz>
#
# Run from a kanshi profile's `exec`, after the profile set a mode that any
# link the output comes up with can carry:
#   <output>     "<make> <model> <serial>", as in the profile's `output` line
#   <full-rate>  the mode to switch to, refresh in whole Hz, e.g. 3840x1600@144
#
# Behind the HP Thunderbolt Dock G4 the LG 38GN950's DisplayPort link sometimes
# comes up with about two thirds of its normal bandwidth, and only replugging
# the dock restores it. The kernel then prunes 144Hz from the mode list, and
# kanshi gives up on a profile whose mode is missing instead of trying the next
# one. 120Hz is no middle ground: the kernel squeezes it onto the slow link at
# 6 bits per colour, the monitor shows black, and nothing reports an error.
# So the profile asks for a mode the slow link carries, and this raises it.

set -uo pipefail

if [ $# -ne 2 ]; then
    echo "usage: ${0##*/} <output> <full-rate WxH@Hz>" >&2
    exit 2
fi
output=$1
full_rate=$2

# kanshi.service only sees sway's env once sway has imported it; find it ourselves.
if [ -z "${SWAYSOCK:-}" ]; then
    SWAYSOCK=$(find "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}" -maxdepth 1 \
        -name 'sway-ipc.*.sock' -printf '%T@ %p\n' 2>/dev/null |
        sort -rn | head -1 | cut -d' ' -f2-)
    export SWAYSOCK
fi

log() { printf 'link-check: %s\n' "$*" >&2; }

# Lanes and speed of each Thunderbolt link. Logged on every check so a degraded
# connect can be compared with a healthy one: it tells a USB4 link that came up
# short (cable, port) apart from a problem on the DisplayPort side only.
thunderbolt_links() {
    local dev
    for dev in /sys/bus/thunderbolt/devices/*; do
        [ -r "$dev/rx_speed" ] || continue
        printf '[%s %s: tx %sx %s, rx %sx %s] ' "${dev##*/}" "$(cat "$dev/device_name")" \
            "$(cat "$dev/tx_lanes")" "$(cat "$dev/tx_speed")" \
            "$(cat "$dev/rx_lanes")" "$(cat "$dev/rx_speed")"
    done
}

# Prints "offered <connector>" or "pruned <connector>" for the full-rate mode,
# or "absent" if the output is not connected. Prints nothing if sway cannot be
# queried.
full_rate_state() {
    local size=${full_rate%@*} hz=${full_rate#*@}
    swaymsg -t get_outputs -r | jq -r \
        --arg id "$output" \
        --argjson w "${size%x*}" --argjson h "${size#*x}" --argjson hz "$hz" '
        (map(select("\(.make) \(.model) \(.serial)" == $id)) | first) as $out
        | if $out == null then "absent"
          elif any($out.modes[]; .width == $w and .height == $h
                   and (.refresh / 1000 | round) == $hz) then "offered \($out.name)"
          else "pruned \($out.name)" end'
}

state=
connector=
read -r state connector < <(full_rate_state)
case $state in
offered)
    log "$output offers $full_rate: link at full rate, switching to it. $(thunderbolt_links)"
    # By connector name, the same key kanshi's configs are stored under, so the
    # next profile apply overrides it. A make/model/serial config would outrank
    # kanshi's and pin this mode even when a later connect comes up degraded.
    swaymsg -q output "$connector" mode "${full_rate}Hz"
    ;;
pruned)
    log "$output does not offer $full_rate: link came up degraded, keeping the profile's mode. $(thunderbolt_links)"
    notify-send "Display link degraded" \
        "$output's link came up too slow for $full_rate, so it stays at a lower refresh rate. Replug the dock to restore it."
    ;;
absent)
    log "$output is not connected; nothing to check"
    ;;
*)
    log "could not read outputs from sway; leaving $output as is"
    exit 1
    ;;
esac

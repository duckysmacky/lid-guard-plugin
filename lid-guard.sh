#!/usr/bin/env bash
# Hand-activated lid guard: keep the laptop awake with the lid closed.
# on  = hold a systemd-logind inhibitor (sleep + handle-lid-switch) and create ~/.lid-guard
# off = drop the inhibitor and delete ~/.lid-guard

set -u

flag="$HOME/.lid-guard"
who="lid-guard-manual"

usage() {
    cat <<EOF
usage: ${0##*/} on|off|status

  on      keep the machine awake with the lid closed
  off     back to normal
  status  show whether lid-guard is on
EOF
}

holder_running() { pgrep -f -- "--who=$who" >/dev/null; }

case "${1:-}" in
    on)
        command -v systemd-inhibit >/dev/null || { echo "systemd-inhibit not found" >&2; exit 1; }
        holder_running || setsid systemd-inhibit --what=sleep:handle-lid-switch --mode=block \
            --who="$who" --why="lid-guard turned on" sleep infinity </dev/null >/dev/null 2>&1 &
        : >"$flag"
        echo "lid-guard: on"
        ;;
    off)
        pkill -f -- "--who=$who"
        rm -f "$flag"
        echo "lid-guard: off"
        ;;
    status)
        if [[ -e $flag ]] && holder_running; then
            echo "lid-guard: on"
        elif [[ -e $flag ]]; then
            echo "lid-guard: off (stale $flag, no inhibitor running; run 'on' or 'off')"
        elif holder_running; then
            echo "lid-guard: on (inhibitor running but $flag missing; run 'on' or 'off')"
        else
            echo "lid-guard: off"
        fi
        ;;
    "" | -h | --help | help)
        usage
        ;;
    *)
        usage >&2
        exit 2
        ;;
esac

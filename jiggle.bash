#!/usr/bin/env bash
usage() {
    printf 'Usage: %s [--hours N] [--minutes N] [--seconds N]\n' "${0##*/}"
    printf 'Combine any of the options. With none, run indefinitely.\n'
}
DURATION_SECONDS=0
while (( $# > 0 )); do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --hours)   multiplier=3600 ;;
        --minutes) multiplier=60 ;;
        --seconds) multiplier=1 ;;
        *) printf 'Error: unknown option: %s\n' "$1" >&2; usage >&2; exit 1 ;;
    esac
    if [[ ! ${2:-} =~ ^[1-9][0-9]{0,8}$ ]]; then
        printf 'Error: %s requires a positive integer (up to 9 digits)\n' "$1" >&2
        exit 1
    fi
    DURATION_SECONDS=$((DURATION_SECONDS + $2 * multiplier))
    shift 2
done
if ! systemctl --user is-active --quiet ydotool.service; then
    echo 'ydotool.service is not running. Attempting to start it...' >&2
    if ! systemctl --user start ydotool.service ||
       ! systemctl --user is-active --quiet ydotool.service; then
        echo "Could not start ydotool.service. Check 'systemctl --user status ydotool.service'." >&2
        exit 1
    fi
fi
# The service counts as active before ydotoold has created its socket, so wait
# until it accepts a no-op move.
for (( attempt = 1; ; attempt++ )); do
    ydotool_error=$(ydotool mousemove -- 0 0 2>&1) && break
    if (( attempt >= 50 )); then
        printf 'ydotoold did not become ready:\n%s\n' "$ydotool_error" >&2
        echo "Check 'systemctl --user status ydotool.service'." >&2
        exit 1
    fi
    sleep 0.1
done
format_duration() {
    local total=$1
    printf '%dh %dm %ds' "$((total / 3600))" "$((total % 3600 / 60))" "$((total % 60))"
}
if (( DURATION_SECONDS > 0 )); then
    DURATION=$(format_duration "$DURATION_SECONDS")
else
    DURATION="an unlimited time"
fi
START_TIME=$SECONDS
while true; do
    ydotool mousemove -- 2 0 || exit 1
    sleep 1
    ydotool mousemove -- -2 0 || exit 1
    ELAPSED=$((SECONDS - START_TIME))
    TIME_LEFT=''
    if (( DURATION_SECONDS > 0 )); then
        REMAINING=$((DURATION_SECONDS - ELAPSED))
        TIME_LEFT=" Time Left $(format_duration "$((REMAINING > 0 ? REMAINING : 0))")."
    fi
    printf 'Jiggling mouse... %s elapsed. Runtime set for %s.%s\n' "$(format_duration "$ELAPSED")" "$DURATION" "$TIME_LEFT"
    if (( DURATION_SECONDS > 0 && ELAPSED >= DURATION_SECONDS )); then
        break
    fi
    sleep 1
done

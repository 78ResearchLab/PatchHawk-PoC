#!/bin/sh
# Run one API sequence on both instrumented release builds.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mode=${1:?usage: run-common.sh control|reset-remove|remove-current}
image=${IMAGE:-patchhawk-freerdp-linkedlist:ghsa-76c4}
case "$mode" in
  control|reset-remove|remove-current) ;;
  *) echo "unknown mode: $mode" >&2; exit 2 ;;
esac
mkdir -p "$root/output"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
for ver in 3.33.0 3.33.1; do
    log="$root/output/$mode-$ver.txt"
    set +e
    docker run --rm --network none --read-only --user "$(id -u):$(id -g)" \
        --cpus=2 --memory=1g --pids-limit=128 --ulimit core=0 \
        --cap-drop ALL --security-opt no-new-privileges \
        "$image" "/opt/$ver/linked_list" "$mode" \
        >"$tmp/stdout" 2>"$tmp/stderr"
    status=$?
    set -e
    {
        printf '[runner] release=%s input=%s\n' "$ver" "$mode"
        printf '[runner] target_exit_status=%s\n' "$status"
        printf '%s\n' '[target stdout]'
        cat "$tmp/stdout"
        printf '%s\n' '[target stderr]'
        cat "$tmp/stderr"
    } >"$log"
    ok=1
    if [ "$ver" = 3.33.0 ] && [ "$mode" != control ]; then
        [ "$status" -eq 134 ] || ok=0
        [ ! -s "$tmp/stdout" ] || ok=0
        grep -q 'ERROR: AddressSanitizer: heap-use-after-free' "$tmp/stderr" || ok=0
        grep -q 'READ of size 8' "$tmp/stderr" || ok=0
        grep -Eq '#0 .*libwinpr3\.so\.3\+' "$tmp/stderr" || ok=0
    else
        [ "$status" -eq 0 ] || ok=0
        [ ! -s "$tmp/stderr" ] || ok=0
        if [ "$mode" = remove-current ]; then
            printf '2\n' | cmp - "$tmp/stdout" || ok=0
        else
            printf '1\n2\n' | cmp - "$tmp/stdout" || ok=0
        fi
    fi
    if [ "$ok" -ne 1 ]; then
        printf '%s\n' '[runner] assertion=FAILED' | tee -a "$log" >&2
        echo "Unexpected $ver $mode outcome: $log" >&2
        exit 1
    fi
    printf '%s\n' '[runner] assertion=passed' >>"$log"
    printf '%s %s exit=%s assertion=passed\n' "$ver" "$mode" "$status"
done

#!/bin/sh
# Resolve the first ASan library frame for both 3.33.0 faulting sequences.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
image=${IMAGE:-patchhawk-freerdp-linkedlist:ghsa-76c4}
log="$root/output/addr2line-3.33.0.txt"
: >"$log"
for mode in reset-remove remove-current; do
    case "$mode" in
        reset-remove) function=LinkedList_Enumerator_Current; line=326 ;;
        remove-current) function=LinkedList_Enumerator_MoveNext; line=341 ;;
    esac
    offset=$(grep -m1 -oE 'libwinpr3\.so\.3\+0x[[:xdigit:]]+' \
        "$root/output/$mode-3.33.0.txt" | cut -d+ -f2)
    [ -n "$offset" ] || { echo "missing fault offset for $mode" >&2; exit 1; }
    mapping=$(docker run --rm --network none --read-only \
        --user "$(id -u):$(id -g)" --cpus=2 --memory=1g --pids-limit=128 \
        --cap-drop ALL --security-opt no-new-privileges \
        --entrypoint /usr/bin/addr2line "$image" \
        -f -e /opt/3.33.0/build/winpr/libwinpr/libwinpr3.so.3 "$offset")
    if [ "$mapping" != "$(printf '%s\n/src/3.33.0/winpr/libwinpr/utils/collections/LinkedList.c:%s' "$function" "$line")" ]; then
        echo "unexpected $mode symbol: $mapping" >&2
        exit 1
    fi
    printf '[runner] input=%s offset=%s\n%s\n' "$mode" "$offset" "$mapping" >>"$log"
done
printf '%s\n' '[runner] assertion=passed' >>"$log"

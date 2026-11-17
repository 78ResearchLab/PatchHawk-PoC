#!/bin/sh
# Download, hash-check and build both release sources only inside Docker.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
image=patchhawk-freerdp-linkedlist:ghsa-76c4
cd "$root"
docker build --resource memory=4g --resource cpu-quota=200000 \
    -t "$image" -f build/Dockerfile .
"$root/run-control.sh"
"$root/run-reset-remove.sh"
"$root/run-remove-current.sh"
"$root/run-map.sh"
printf '%s\n' '[runner] all six assertions and symbol mappings passed'

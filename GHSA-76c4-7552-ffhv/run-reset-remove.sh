#!/bin/sh
# Advisory sequence 1: Reset, remove/reinsert head, then first MoveNext/Current.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec "$root/run-common.sh" reset-remove

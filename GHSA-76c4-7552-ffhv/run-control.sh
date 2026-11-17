#!/bin/sh
# Enumerate without modifying the list.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec "$root/run-common.sh" control

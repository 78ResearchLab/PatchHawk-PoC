#!/bin/sh
# Advisory sequence 2: MoveNext, remove current node, then MoveNext again.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec "$root/run-common.sh" remove-current

#!/usr/bin/env bash
# Valid two-index LINE_LOOP: both releases must import two faces.
set -euo pipefail
source "$(dirname "$0")/run-common.sh"
run_one pre control two_faces "$case_dir/output/control-6.0.5-asan.txt"
run_one post control two_faces "$case_dir/output/control-6.0.6-asan.txt"

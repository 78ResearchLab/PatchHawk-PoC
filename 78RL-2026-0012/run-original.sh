#!/usr/bin/env bash
# One-index LINE_LOOP: the original out-of-bounds read and the v6.0.6 guard.
set -euo pipefail
source "$(dirname "$0")/run-common.sh"
run_one pre poc overread "$case_dir/output/original-6.0.5-asan.txt"
run_one post poc zero_faces "$case_dir/output/original-6.0.6-asan.txt"

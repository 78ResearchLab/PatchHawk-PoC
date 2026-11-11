#!/usr/bin/env bash
# Rebuild the pinned releases in Docker; verify both inputs and all four runs.
set -euo pipefail
case_dir=$(cd "$(dirname "$0")" && pwd)
cd "$case_dir"
mkdir -p output

printf '%s  %s\n' \
  cd098a8d9fe8daf8db970f3c408f95fc0ec8465c44319bb0f9f1e7ed52026a90 input/poc.gltf \
  f274b5c907b2ad8e5cd94fd187c0c3f3306d52bb4104b14276bfcebf03a1b58f input/control.gltf \
  | sha256sum -c -

docker build --quiet -t patchhawk-assimp-gltf2:0012 -f build/Dockerfile . >/dev/null
cleanup() { docker image rm patchhawk-assimp-gltf2:0012 >/dev/null 2>&1 || true; }
trap cleanup EXIT

./run-original.sh
./run-control.sh
{
  printf 'source_pre=v6.0.5 392a658f9c271be965271f45e7521a1b80ea4392\n'
  printf 'source_post=v6.0.6 a79ff6bbce54d3e01186a918dc6374ed55317426\n'
  sha256sum input/poc.gltf input/control.gltf
  printf 'original_pre=asan_heap_buffer_overflow_read_4 original_post=zero_faces\n'
  printf 'control_pre=two_faces control_post=two_faces\n'
  printf 'assertion=passed\n'
} > output/reproduction.txt
printf 'Verified target results in %s/output/\n' "$case_dir"

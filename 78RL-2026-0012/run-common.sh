#!/usr/bin/env bash
# Shared, asserted Docker invocation for original and control input.
set -euo pipefail
case_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
image=patchhawk-assimp-gltf2:0012
mkdir -p "$case_dir/output"

run_one() {  # version input expected_outcome log
  local version=$1 input=$2 expected=$3 log=$4 actual=0
  if docker run --rm --network none --read-only \
      --cpus 2 --memory 1g --memory-swap 1g --pids-limit 128 \
      --tmpfs /tmp:rw,size=32m --ulimit core=0 \
      -v "$case_dir:/inputs:ro" "$image" \
      sh -ec '
        test "$(git -C /src/pre rev-parse HEAD)" = 392a658f9c271be965271f45e7521a1b80ea4392
        test "$(git -C /src/post rev-parse HEAD)" = a79ff6bbce54d3e01186a918dc6374ed55317426
        python3 /inputs/make_poc.py /tmp/generated
        cmp /tmp/generated/poc.gltf /inputs/input/poc.gltf
        cmp /tmp/generated/control.gltf /inputs/input/control.gltf
        printf "[runner] source_commits=verified generator_match=passed\n"
        exec timeout 20s "/case/import-$1" "/inputs/input/$2.gltf"
      ' sh "$version" "$input" > "$log" 2>&1; then
    actual=0
  else
    actual=$?
  fi
  printf '[runner] target_exit_status=%s\n' "$actual" >> "$log"
  case "$expected" in
    overread)
      if [ "$actual" -ne 134 ] || \
         ! grep -q 'ERROR: AddressSanitizer: heap-buffer-overflow' "$log" || \
         ! grep -q 'READ of size 4' "$log" || \
         ! grep -q 'glTF2Importer.cpp:752' "$log" || \
         ! grep -q 'in aiImportFile ' "$log"; then
        printf '[runner] assertion=failed\n' >> "$log"
        printf '%s: expected ASan four-byte read and exit 134, got exit %s\n' "$version" "$actual" >&2
        return 1
      fi ;;
    zero_faces|two_faces)
      local faces=0
      if [ "$expected" = two_faces ]; then faces=2; fi
      if [ "$actual" -ne 0 ] || \
         grep -q 'AddressSanitizer' "$log" || \
         ! grep -q "^imported: meshes=1 first_mesh_faces=$faces$" "$log"; then
        printf '[runner] assertion=failed\n' >> "$log"
        printf '%s: expected %s, got exit %s\n' "$version" "$expected" "$actual" >&2
        return 1
      fi ;;
    *) printf 'unknown outcome: %s\n' "$expected" >&2; return 64 ;;
  esac
  if ! grep -q '^\[runner\] source_commits=verified generator_match=passed$' "$log"; then
    printf '[runner] assertion=failed\n' >> "$log"
    printf 'source or input check failed: %s\n' "$log" >&2
    return 1
  fi
  printf '[runner] assertion=passed\n' >> "$log"
  printf '%s %s: %s, exit=%s\n' "$version" "$input" "$expected" "$actual"
}

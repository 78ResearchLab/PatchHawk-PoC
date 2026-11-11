# 78RL-2026-0012

## Assimp: a one-index glTF2 line loop reads a second index

| | |
|---|---|
| **Affected** | Assimp v6.0.5 for the tested one-index glTF2 `LINE_LOOP` file; other releases not tested here |
| **Fixed in** | Assimp v6.0.6 skips this primitive before reading a missing index; the import still returns a mesh with zero faces |
| **Advisory** | [Upstream issue #6634](https://github.com/assimp/assimp/issues/6634) reported the read before this case. `78RL-2026-0012` is a project-assigned reproducer ID, not an advisory or a CVE |
| **Severity** | Not assigned by upstream for this reproducer |
| **Class** | CWE-125, heap out-of-bounds **read** of four bytes; no write or code execution demonstrated |
| **Where** | `code/AssetLib/glTF2/glTF2Importer.cpp`, `glTF2Importer::ImportMeshes()` |
| **Entry point** | Exported library API `aiImportFile(path, 0)` on a local, untrusted `.gltf` file; an application must import the file |

## At a glance

The [trigger](input/poc.gltf) is the upstream v6.0.6 regression asset for an indexed `LINE_LOOP` with one index. Assimp v6.0.5 allocates a one-element index buffer and reads `indexBuffer[1]`. Our Docker ASan build reports a four-byte heap out-of-bounds read and exits 134. With the same file, v6.0.6 returns normally: one mesh, zero faces.

A [two-index control](input/control.gltf) imports on both releases with two faces. The fix protects the missing-index read, but it does not reject the whole file when a primitive is dropped. This case tests a public library call, not an internal importer function or a network service.

## Root cause

In v6.0.5, `ImportMeshes()` selects the indexed line branch using the glTF file's primitive mode. It uses `count` to size `faces`, then unconditionally reads the first two indices:

```cpp
                case PrimitiveMode_LINE_LOOP:
                case PrimitiveMode_LINE_STRIP: {
                    nFaces = count - ((prim.mode == PrimitiveMode_LINE_STRIP) ? 1 : 0);
                    facePtr = faces = new aiFace[nFaces];
                    SetFaceAndAdvance2(facePtr, aim->mNumVertices, indexBuffer[0], indexBuffer[1]);
```

The trigger's index accessor has `count: 1`, so `indexBuffer[1]` is one four-byte element beyond the allocated vector. The file's three POSITION vertices do not make a second index appear; the index accessor controls the indexed branch. The [pre-fix log](output/original-6.0.5-asan.txt) points to `glTF2Importer.cpp:752` and reaches it through exported `aiImportFile()`.

### The fix

[Commit `1d935885`](https://github.com/assimp/assimp/commit/1d935885a1ccec06f58c678b3e731459b21e33a4), merged in [PR #6746](https://github.com/assimp/assimp/pull/6746), adds this guard before face creation and the two-index read in the v6.0.6 source:

```cpp
                case PrimitiveMode_LINE_LOOP:
                case PrimitiveMode_LINE_STRIP: {
                    if (count < 2) {
                        ASSIMP_LOG_WARN("The number of indices was not compatible with the LINE_LOOP/LINE_STRIP mode. The primitive was dropped.");
                        break;
                    }
                    nFaces = count - ((prim.mode == PrimitiveMode_LINE_STRIP) ? 1 : 0);
                    facePtr = faces = new aiFace[nFaces];
                    SetFaceAndAdvance2(facePtr, aim->mNumVertices, indexBuffer[0], indexBuffer[1]);
```

The `break` skips this primitive's face creation. With `aiImportFile(path, 0)` the importer can still return a mesh with no faces, as the post-fix run shows. The same commit also guards other short line/triangle modes and changes line-loop closure; those other inputs are not claimed as reproduced by this public case. A separate [PR #6856](https://github.com/assimp/assimp/pull/6856) proposed throwing on undersized primitives and was still open on 2026-11-11; its proposed behavior is **not** v6.0.6's behavior.

## How the proof of concept works

[`make_poc.py`](make_poc.py) independently creates both checked-in files from a tiny POSITION buffer and 16-bit index values. The one-index file is byte-for-byte identical (SHA-256 `cd098a8d9fe8daf8db970f3c408f95fc0ec8465c44319bb0f9f1e7ed52026a90`) to [Assimp's v6.0.6 fixture](https://github.com/assimp/assimp/blob/v6.0.6/test/models/glTF2/DegeneratePrimitives/LineLoopOneIndex.gltf). The control adjusts the accessor count, index buffer-view length, and embedded data for two valid indices, `0` and `1`.

[`import.cpp`](import.cpp) calls exported `aiImportFile()`, prints mesh and face counts, then calls `aiReleaseImport()`; it never calls `ImportMeshes()` directly. Each runner generates both files inside Docker and compares their bytes with the checked-in inputs before executing either target:

- [`run-original.sh`](run-original.sh) asserts the four-byte ASan heap read on v6.0.5, then a clean one-mesh/zero-face return on v6.0.6.
- [`run-control.sh`](run-control.sh) asserts a clean one-mesh/two-face return for both releases.
- [`run.sh`](run.sh) checks the input hashes, builds both exact release commits, runs the two scripts, and writes an asserted summary. Its build image is removed on exit.

## Which versions are affected

All four rows below are **Docker runs**, not source-only inferences. Each invokes the same exported API. The expected result is also asserted by the runner, not inferred from the source excerpt.

| Release (Git commit, ASan/UBSan Debug) | Input | Expected; observed | Exit | Evidence |
|---|---|---|---|---|
| v6.0.5 (`392a658f9c27…`) | one-index trigger | Four-byte heap out-of-bounds read at `glTF2Importer.cpp:752`; observed | 134 | [Raw log](output/original-6.0.5-asan.txt) |
| v6.0.6 (`a79ff6bbce54…`) | same trigger | Imports one mesh with zero faces, no sanitizer finding; observed | 0 | [Raw log](output/original-6.0.6-asan.txt) |
| v6.0.5 (`392a658f9c27…`) | valid two-index control | Imports one mesh with two faces, no sanitizer finding; observed | 0 | [Raw log](output/control-6.0.5-asan.txt) |
| v6.0.6 (`a79ff6bbce54…`) | same control | Imports one mesh with two faces, no sanitizer finding; observed | 0 | [Raw log](output/control-6.0.6-asan.txt) |

Older releases, downstream packages, untested primitive modes, and an ordinary unsanitized build are outside this case's tested scope. This release comparison does not establish an affected-version range beyond the tested tag.

## How to reproduce

From this case directory, with Docker, `sha256sum`, and network access for the build:

```bash
./run.sh
```

The [Dockerfile](build/Dockerfile) shallow-fetches `v6.0.5` and `v6.0.6` from the official Assimp Git repository with sparse checkout (the test/model corpus is excluded), then refuses a changed tag: it checks the full Git commit IDs `392a658f9c271be965271f45e7521a1b80ea4392` and `a79ff6bbce54d3e01186a918dc6374ed55317426` before compiling. The [v6.0.6 release](https://github.com/assimp/assimp/releases/tag/v6.0.6) includes fix commit `1d935885`; the v6.0.5 tag predates it. These are commit-pinned source checkouts, not unverified tar downloads.

Both libraries and the public-API harness are built **inside Docker** with Ubuntu 24.04, CMake Debug, GCC, `-O0 -g1 -fsanitize=address,undefined -fno-omit-frame-pointer`. Only the glTF importer is enabled, while tests, tools, exporters, bundled zlib and Draco are disabled. Container runs use no network, a read-only root and input mount, two CPUs, a 1 GiB memory+swap limit, 128 processes, no core dumps, and a 20-second timeout. The Ubuntu base **tag** and packages are not digest-pinned; rebuilds may vary in their exact toolchain. The runner checks for the four-byte ASan read and exit 134 in this build. If a later toolchain changes that exit status, it fails closed rather than treating another process outcome as proof.

To run one script independently, first build an image without `run.sh`'s cleanup:

```bash
docker build -t patchhawk-assimp-gltf2:0012 -f build/Dockerfile .
./run-original.sh
./run-control.sh
docker image rm patchhawk-assimp-gltf2:0012
```

## Results

### Assimp v6.0.5: one-index trigger

The [raw ASan log](output/original-6.0.5-asan.txt) records `READ of size 4` immediately past a four-byte allocation; its stack includes `aiImportFile()`. The stable excerpt is:

```text
SUMMARY: AddressSanitizer: heap-buffer-overflow /src/pre/code/AssetLib/glTF2/glTF2Importer.cpp:752 in Assimp::glTF2Importer::ImportMeshes(glTF2::Asset&)
[runner] target_exit_status=134
[runner] assertion=passed
```

The address is incidental; the vector is four bytes, and the read begins immediately after it. No bytes are written by this observed fault.

### Assimp v6.0.6: same trigger

The [post-fix log](output/original-6.0.6-asan.txt) records a clean return with no faces, as expected when the guard skips the primitive:

```text
imported: meshes=1 first_mesh_faces=0
[runner] target_exit_status=0
[runner] assertion=passed
```

### Valid two-index control

On both v6.0.5 and v6.0.6 the same [control](input/control.gltf) imports with `first_mesh_faces=2` and exit 0: [pre log](output/control-6.0.5-asan.txt), [post log](output/control-6.0.6-asan.txt). [All four assertions passed](output/reproduction.txt).

## Impact and limitations

A program that accepts a glTF file and hands it to `aiImportFile()` can reach a four-byte heap out-of-bounds **read** in this v6.0.5 build. AddressSanitizer stops the process; no memory disclosure, write, remote entry point, code execution, or unsanitized process crash is shown here. v6.0.6 prevents this particular read but accepts the file as a scene with a zero-face mesh. The two-index control shows normal line-loop imports are still possible. This is not a post-fix bypass case.

This is one tested input from a larger upstream fix. The publicly reported [issue #6634](https://github.com/assimp/assimp/issues/6634) used a GLB fuzz input; this case uses the upstream `.gltf` regression asset and the public C API. Other malformed primitives and the precise effects of enabling additional Assimp postprocessing flags are not covered by these four Docker runs.

## Credit

[Issue #6634](https://github.com/assimp/assimp/issues/6634) was reported by `TYGLS` in May 2026. The merged [PR #6746](https://github.com/assimp/assimp/pull/6746) is by `Alb3e3`; the merged commit also credits Kim Kulling. PatchHawk's automated run stopped at source analysis with `adapter_exit` before any PoC ran. This input, Docker build, and pre/post reproduction were prepared manually from the public upstream regression file and the report's earlier Docker evidence. No new-discovery credit is claimed.

## Author

Automatically generated by PatchHawk.

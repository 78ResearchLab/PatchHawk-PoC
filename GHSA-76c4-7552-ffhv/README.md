# GHSA-76c4-7552-ffhv

## FreeRDP: WinPR's linked-list enumerator reads a freed node after list mutation

| | |
|---|---|
| **Affected** | FreeRDP 3.33.0 for the tested public-API call sequences; upstream lists `<= 3.33.0` |
| **Fixed in** | FreeRDP 3.33.1 for both tested sequences |
| **Advisory** | [GHSA-76c4-7552-ffhv](https://github.com/FreeRDP/FreeRDP/security/advisories/GHSA-76c4-7552-ffhv); no CVE ID in the checked [upstream advisory record](https://api.github.com/repos/FreeRDP/FreeRDP/security-advisories/GHSA-76c4-7552-ffhv) |
| **Severity** | Medium, CVSS 3.1 score 4.0 (upstream) |
| **Class** | CWE-416 use after free: ASan reports an eight-byte heap **read**, not a write |
| **Where** | `winpr/libwinpr/utils/collections/LinkedList.c`, `LinkedList_Enumerator_Current()` and `LinkedList_Enumerator_MoveNext()` |
| **Entry point** | Exported WinPR `wLinkedList` functions in `<winpr/collections.h>`; the caller must remove a node after resetting or advancing the enumerator |

## At a glance

WinPR 3.33.0 retains a node pointer in its list enumerator after that node has been removed and freed. A later `Current()` or `MoveNext()` reads the freed node. Both call sequences here are already described in the [upstream advisory](https://github.com/FreeRDP/FreeRDP/security/advisories/GHSA-76c4-7552-ffhv). This case tests them against the exact 3.33.0 and 3.33.1 release sources through the exported WinPR API.

Both sequences produce an ASan heap-use-after-free read and exit 134 on 3.33.0. They complete without an ASan report on 3.33.1. Ordinary enumeration without changing the list works on both versions. No remote trigger or ordinary-build crash has been shown.

## Root cause

In 3.33.0, `Reset()` stores the head node in `list->current`. The removal path in `LinkedList_FreeNode()` frees that node without changing the enumerator's `current` pointer. The relevant released code includes:

```c
list->initial = 1;
list->current = list->head;
```

After `Reset → RemoveFirst → AddFirst`, the first `MoveNext()` clears `initial` and accepts the dangling `current`; `Current()` reads its `value` field. After `Reset → MoveNext → Remove(current)`, the next `MoveNext()` reads its `next` field. These are pointer-sized (eight-byte) reads in the instrumented x86-64 build. The new node in the first sequence holds the same *value* as the old head, but is not the old node.

### The fix

[Commit `247c0379`](https://github.com/FreeRDP/FreeRDP/commit/247c0379a17f9a8a2e742c929517397dd1989dbf) is present in the 3.33.1 tag and absent from 3.33.0. In the released 3.33.1 source, removal of the enumerator's current node moves `current` back to the preceding node (or sets `initial` when there is none):

```c
if (node == list->current)
{
    list->current = prev;
    if (!prev)
        list->initial = 1;
}
```

`Reset()` also sets `current = nullptr` instead of caching the head. The first `MoveNext()` now loads the current head. These changes prevent both demonstrated stale-node reads; this case does not assess every possible list mutation.

## How the proof of concept works

[`linked_list.c`](linked_list.c) creates a two-element list and calls only public WinPR functions. The mode argument selects an API sequence: `reset-remove` removes and reinserts the head after `Reset` but before the first `MoveNext`; `remove-current` removes the current node after the first `MoveNext`; `control` enumerates without mutation. These are function-call sequences rather than a file or network request, so there is no separate payload file or generator. The exact mode arguments and calls are visible in the C source.

[`run-reset-remove.sh`](run-reset-remove.sh) and [`run-remove-current.sh`](run-remove-current.sh) separately assert the advisory's two trigger sequences on both releases. [`run-control.sh`](run-control.sh) asserts the normal-use control. Their shared [`run-common.sh`](run-common.sh) checks the exact exit status, ASan diagnostic and read size, first faulting library frame, empty pre-fix stdout, and exact post-fix/control output. [`run-map.sh`](run-map.sh) resolves both fault offsets against the 3.33.0 binary and checks their source locations. Each run has its own raw log under `output/`.

## Which versions are affected

These six observations are Docker executions, not deductions from the source. The entry point in every row is the exported WinPR linked-list API through `linked_list.c`.

| Release | Input | Expected symptom; observed result | Exit | Evidence |
|---|---|---|---|---|
| 3.33.0 (ASan) | `reset-remove` | Heap-use-after-free READ of size 8 in `Current()`; observed | 134 | [Raw log](output/reset-remove-3.33.0.txt) |
| 3.33.1 (ASan) | `reset-remove` | Clean output `1`, `2`; observed | 0 | [Raw log](output/reset-remove-3.33.1.txt) |
| 3.33.0 (ASan) | `remove-current` | Heap-use-after-free READ of size 8 in `MoveNext()`; observed | 134 | [Raw log](output/remove-current-3.33.0.txt) |
| 3.33.1 (ASan) | `remove-current` | Clean output `2`; observed | 0 | [Raw log](output/remove-current-3.33.1.txt) |
| 3.33.0 (ASan) | `control` | Clean output `1`, `2`; observed | 0 | [Raw log](output/control-3.33.0.txt) |
| 3.33.1 (ASan) | `control` | Clean output `1`, `2`; observed | 0 | [Raw log](output/control-3.33.1.txt) |

The [advisory](https://github.com/FreeRDP/FreeRDP/security/advisories/GHSA-76c4-7552-ffhv) lists `<= 3.33.0` as affected and 3.33.1 as patched. Other releases, downstream builds and current branch heads were **not** tested or source-inspected for this case.

## How to reproduce

Run from this case directory with Docker and network access for the image build:

```sh
./run.sh
```

The [Dockerfile](build/Dockerfile) downloads the upstream Git commit archives for release tags `3.33.0` (`5a10d7b6b79a2fbc62e8eba77085cd356dc303a6`) and `3.33.1` (`65bcca1913a28cbdd7eb913599f692bd2b707991`). It verifies SHA-256 `ef82e7ecc38226300cd0811723808e2d8981926732fe960b24ca02de35d39559` and `97771fc4b967b4262bbe690f9b666402ad4c717717527c006b4acea8e21fffb8`, respectively, before extracting either source. Those archive hashes identify the exact downloaded bytes, while the pinned commits identify the source trees. No FreeRDP source is built or tested on the host.

Both builds use the same pinned Ubuntu 24.04 base image (`sha256:73b999393d07f2bf65a40373778a44dc9a6d54ad7718d29247d8ff9413c4d6a8`), Clang, CMake Debug, `-O1 -g -fsanitize=address -fno-omit-frame-pointer`, and `-fsanitize=address` on the shared library link. Only WinPR is built; optional client/server/channels and unused dependencies are disabled with the identical CMake options in the Dockerfile. The caller is also built with ASan against each release's headers and shared library. The build limits itself to two parallel jobs, 4 GiB of build memory and a two-core CPU quota. Package versions are not pinned separately from Ubuntu's package repository, so later rebuilds may use another toolchain.

Runs use `--network none`, a read-only container, a non-root UID, dropped capabilities, no privilege escalation, two CPUs, 1 GiB memory, 128 processes, a 15-second target timeout and no core dump file. No daemon or host port is involved. After `./run.sh` builds the image, the three individual scripts above can also be run on their own.

## Results

### FreeRDP 3.33.0: reset then remove and reinsert

The [raw log](output/reset-remove-3.33.0.txt) has the first ASan faulting frame in `libwinpr3.so.3+0x17627a`. Its source location is `LinkedList_Enumerator_Current()` at `LinkedList.c:326` in this build. The following lines appear in that log:

```text
[runner] target_exit_status=134
READ of size 8 at 0x503000000040 thread T0
[runner] assertion=passed
```

### FreeRDP 3.33.0: remove the current node

The [second raw log](output/remove-current-3.33.0.txt) reports the same ASan fault type and read size. Here the first library frame is `libwinpr3.so.3+0x176398`, at `LinkedList_Enumerator_MoveNext()` (`LinkedList.c:341`):

```text
[runner] target_exit_status=134
READ of size 8 at 0x503000000050 thread T0
[runner] assertion=passed
```

The archived logs contain an external-symbolizer warning; the source locations above were resolved against the instrumented library with `addr2line` inside Docker. See the [checked mappings](output/addr2line-3.33.0.txt). The `134` exit is an ASan abort, not evidence of a crash in an unsanitized binary.

### FreeRDP 3.33.1 and normal-use controls

The same inputs on 3.33.1 exit 0 with empty stderr: [reset/reinsert](output/reset-remove-3.33.1.txt) prints `1` then `2`, and [remove-current](output/remove-current-3.33.1.txt) prints `2`. The [3.33.0 control](output/control-3.33.0.txt) and [3.33.1 control](output/control-3.33.1.txt) each print `1` then `2`, with exit 0 and empty stderr.

## Impact and limitations

The observed memory access is an eight-byte read of a freed list node, stopped by AddressSanitizer in the 3.33.0 build. No write, memory disclosure, code execution, ordinary-build crash, or network reachability is demonstrated. The caller has to modify a list between enumerator operations. The [reporter explicitly raised](https://github.com/FreeRDP/FreeRDP/security/advisories/GHSA-76c4-7552-ffhv) the question of whether this is API misuse: .NET enumerators invalidate on list mutation, but WinPR's public header does not state that rule. Enumeration without mutation is unaffected in these tests.

## Credit

The [upstream advisory](https://github.com/FreeRDP/FreeRDP/security/advisories/GHSA-76c4-7552-ffhv) requests credit for Pu Cheng; its [GitHub record](https://api.github.com/repos/FreeRDP/FreeRDP/security-advisories/GHSA-76c4-7552-ffhv) lists `GeekQAQ` as reporter. [Armin Novak](https://github.com/FreeRDP/FreeRDP/commit/247c0379a17f9a8a2e742c929517397dd1989dbf) authored the fix. Both trigger sequences were published in that advisory before this release-to-release reproduction; no new-discovery credit is claimed.

## Author

Automatically generated by PatchHawk.

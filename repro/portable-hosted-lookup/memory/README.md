# Retained allocation for the hosted-layer index

On Linux x86-64 with Swift 6.3.3 and glibc 2.41, a scrambled sweep retained **4,208 additional bytes per populated view with 128 layers** and **33,104 bytes with 1,024 layers**. The ordered sweep and first out-of-order query each left zero additional bytes in both versions.

| Layers per view | Views per process | Original scan, bytes/view | Submitted, bytes/view | Submitted after reset, bytes/view |
| ---: | ---: | ---: | ---: | ---: |
| 16 | 8 | 0 | 0 | 0 |
| 17 | 8 | 0 | 592 | −6 |
| 128 | 8 | 0 | 4,208 | 0 |
| 1,024 | 4 | 0 | 33,104 | 0 |

Every value is relative to that process's populated views before queries. The two middle columns use the first scrambled sweep. In the main single-arena series, each entry repeated in all six pairs. One-view controls at 128 and 1,024 layers returned the same first-sweep increments. With default glibc settings the 128 × 8 and 1,024 × 4 groups reproduced the results, including reset.

## Fixed cost per view

Before any queries, each `LoomView` requests **24 extra bytes** in these builds. Swift's allocation size grew from 3,224 bytes (`0xc98`) to 3,248 bytes (`0xcb0`). This cost applies even when the dictionary stays empty and is already present in the initial reading. Allocator rounding can change the actual block size.

After the [split build](../split/README.md), run the following from this folder with GNU `objdump` from binutils on PATH.

```bash
python3 -B instance-size.py | cmp - instance-size.log
```

The script reads the existing `PortableLoomView.swift.o` files in `../split/.local` or `$SPLIT_OBJECTS`. It checks the size argument in `%esi` at the first `swift_allocObject` call in `LoomView.init(frame:)` against the size passed to `swift_deallocClassInstance` in the destructor. The symbol names and calling sequence are specific to this Swift 6.3.3 Linux x86-64 build.

## What the probe measures

The probe reads glibc `mallinfo2().uordblks + hblkhd` at ten checkpoints, subtracts the initial reading in the same process and divides by the number of views. The initial reading includes the new fixed fields, views, mounted layers, both probe orders and reserved observation storage. The differences estimate incremental retained allocator bytes including rounding. They exclude the cost of constructing a view, and cannot establish peak or resident memory, a drop in OS memory after reset or a per-layer cost on other allocators.

Each fresh process warms up a separate view, then mounts distinct views of keyed, nonplaying media with every row hosted. The first sweep visits layers in document order. A single query for the middle tile follows. The scrambled sweep uses `(149 × i + 37) mod n` and triggers a second mismatch. A duplicate sweep retains no additional bytes. Each reset excludes the last tile, checks it has no host and restores the full list. The probe then repeats ordered and scrambled sweeps, resets again and verifies all elements. All sweeps returned every expected hit.

Reset also remounts one layer per view. Small residuals occur in controls. At 17 layers the original and submitted builds ended 4 and 6 bytes per view below the starting reading. At 128 layers in a single view both ended 16 bytes above it. The second scrambled sweep after reset added the same 592, 4,208 or 33,104 bytes relative to the new ordered reading, depending on size.

## Verify or rerun

From this directory, use Python 3.8+ and the standard library to summarize `samples.csv` and compare against `results.log`. A successful comparison is silent.

```bash
set -euo pipefail
python3 -B analyze.py | cmp - results.log
```

To repeat the probe, follow the [split timing study](../split/README.md) through its build step first. Keep the resulting Release dependencies, the two compiled LoomUI modules and the exported absolute `LOOM_ROOT` checkout path. The link step builds only the small probe against those existing objects. It requires Bash, Git, Swift 6.3.3 on PATH, Linux x86-64, glibc 2.33 or newer with development headers, zlib and `taskset`. The default object directory is `../split/.local`. If CPU 7 is unavailable, choose an allowed CPU.

```bash
set -euo pipefail
# Run from the memory directory after the split build.
export LOOM_ROOT=/absolute/path/to/clean/Loom
export SPLIT_OBJECTS="$PWD/../split/.local"
bash build.sh
out=$(mktemp -d)
echo "$out"
nice -n 15 taskset -c 7 python3 -B run.py > "$out/samples.csv"
python3 -B analyze.py "$out/samples.csv" | tee "$out/results.log"
```

The runner starts six alternating pairs per configuration, one process at a time. The main series uses one glibc arena with the thread cache disabled. Two repeat configurations use default allocator settings. The 96 processes produce 960 checkpoint rows. Exact byte counts may differ with the Swift runtime and allocator. The probe collects no timing data.

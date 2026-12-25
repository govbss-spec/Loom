# Portable LoomUI hosted media lookup

The benchmark compares [the original scan](https://github.com/TelegramMessenger/Loom/commit/fef016128edad62a2a11ccd38a5e9430ed1f95d2) with [the cursor and optional index](https://github.com/govbss-spec/Loom/commit/0994722d8c668c3a3ef729e2f51c7567a3ec3d60) in `LoomView.hostsContent(of:)`. It measures synthetic views on Linux x86-64. It excludes media decoding, rendering and presentation.

## Verify the archived measurements

Run from this directory in Bash on Linux with Python 3.8 or newer. No Swift build is needed. A successful `cmp` prints nothing.

```bash
set -euo pipefail
kit=$PWD
samples=$(mktemp -d)
tar -xzf observations.tar.gz -C "$samples"
(cd "$samples" && python3 -B "$kit/aggregate.py") | cmp - results.csv
```

The archive contains 28 text files. Each line gives the operation, probe order, row count, sample number, µs per pass and hit count. Each run discarded 10 warmups and recorded 60 samples per case. Across 40 cases, two builds and 14 alternating pairs, that gives 67,200 observations. The scripts check sample order and hit counts.

`results.csv` reports the first eight pairs (`main`), six more (`repeat`) and all 14 (`combined`). Combined medians and inclusive p95 pool 840 samples per build per case. Positive changes mean longer times. The last column counts pairs with a lower p95.

## What changed

At 1,024 rows, the combined median for ordered queries fell from 462.84 to 67.57 µs. Including `updateNow()`, it fell from 2,451.78 to 2,120.43 µs. Some cases got slower. With updates and only half of 128 rows hosted, p95 rose 77.0% in the first series and 19.0% in the repeat (+59.2% pooled). With updates and 1,024 scrambled probes, p95 rose 21.0% then fell 2.1% (+4.8% pooled). A single lookup after shifting 1,024 rows took 1.08 µs instead of 1.03 µs at the median.

`query` times the probes alone. `update` includes an update before each pass. After shifting a list by one row, `cold` times just the probes and `churn` includes the state change and update. Actual times depend on the machine and load.

## Updating a half-hosted view

A [separate timing study](split/README.md) measured the update and query phases of the 128-row half-hosted workload. In 128 pairs, update p95 increased from 204.60 to 239.04 µs and lookup p95 fell from 17.78 to 14.71 µs. The combined p95 of this instrumented workload increased by 14.2%. Its raw samples, analysis and build commands are in the same directory.

A [balanced three-way comparison](field-order/README.md) then reused the same two binaries and tested a change to field order. In this series the combined p95 of the existing patch fell 8.4% relative to baseline, with a paired 95% interval from −20.4% to +6.0%. The alternative field order improved this p95 in 48 of 96 blocks relative to the patch and was discarded. Ordered lookups at 1,024 rows improved in all 96 blocks.

## Sticker grid from the packaged desktop app

The [sticker-grid replay](sticker-scene/README.md) used the order in which the Linux package first visited 70 distinct media tiles for the seeded scene. Replaying those 70 warm lookups with all 100 mounted media elements hosted reduced the median from 5.63 to 4.35 µs in 16 alternating pairs. The CLI renders fallback pictures and omits the embedded view callback. The timing measures the separate lookup replay.

## Retained memory

In a [separate Linux allocation probe](memory/README.md), scrambled queries retained 4,208 additional bytes per populated view at 128 layers and 33,104 bytes at 1,024 layers. Ordered queries added zero bytes after setup. Repeated lookups added no more, and replacing the mounted list released the index in the multi-view controls. After setup we measure retained glibc allocator bytes. The fixed Swift allocation request for one view also grew by 24 bytes (3,224 → 3,248), independent of lookup order.

## Run both revisions

The recorded runs used Swift 6.3.3 with SwiftPM, Release batch compilation without whole-module optimization and `swiftc -O` for both harnesses. Use Git, Bash, Python, `taskset` and zlib development headers. Choose an available CPU if CPU 4 is unavailable. Each run writes to a new directory.

```bash
set -euo pipefail
kit=$PWD
cpu=4
run=$(mktemp -d)
echo "$run"
base=fef016128edad62a2a11ccd38a5e9430ed1f95d2
patch=0994722d8c668c3a3ef729e2f51c7567a3ec3d60
git init -q "$run/source"
git -C "$run/source" fetch --depth=1 --no-tags https://github.com/TelegramMessenger/Loom.git "$base"
git -C "$run/source" worktree add --detach "$run/before" "$base"
git -C "$run/source" fetch --depth=1 --no-tags https://github.com/govbss-spec/Loom.git "$patch"
git -C "$run/source" worktree add --detach "$run/cursor" "$patch"
for tag in before cursor; do
    bash link.sh "$tag" "$run/$tag" "$run/bin"
    test "$("$run/bin/check-$tag")" = "274581 161216 2896215556663414336"
done
taskset -c "$cpu" bash run-pairs.sh "$run/bin" "$run/results" 8
taskset -c "$cpu" bash run-pairs.sh "$run/bin" "$run/results/confirmation" 6
(cd "$run/results" && python3 -B "$kit/aggregate.py") > "$run/results.csv"
```

`check.swift` uses a fixed seed for 1,200 updates across two views. The three expected values are the query count, hit count and rolling checksum.

# Half-hosted media on Linux

**The higher p95 repeated in the update phase.** With 128 rows and 64 hosted layers, the combined p95 rose 14.2% in this focused run. The earlier 14-pair study found a 59.2% increase. Both found little change in the combined median. The lookup itself was faster here, including at p95.

Times are microseconds per pass, summarized across 7,680 eight-pass batches per version. Each pass updates the same view and queries all 128 media elements.

| Measurement | Median before → submitted | p95 before → submitted | p95 change | Paired 95% interval |
|---|---:|---:|---:|---:|
| `updateNow()` | 135.68 → 138.85 | 204.60 → 239.04 | +16.8% | +4.1% to +30.0% |
| `hostsContent(of:)` sweep | 9.02 → 6.98 | 17.78 → 14.71 | −17.3% | −22.4% to −12.2% |
| Whole pass, elapsed | 145.95 → 146.93 | 221.90 → 253.30 | +14.2% | +2.4% to +26.2% |
| Whole pass, thread CPU | 146.05 → 147.04 | 219.39 → 248.22 | +13.1% | +2.7% to +23.8% |

Of the 384 slowest submitted batches by elapsed time, 365 were also among the 384 slowest updates. The combined p95 increased 4.3% when the baseline ran first and 24.6% in the opposite order. The size is sensitive to run order and host conditions. The CPU-time increase makes scheduling delays alone an incomplete explanation.

**Next diagnostic.** Compare updates alone with updates followed by a sweep. Time layout and `mountMedia()` separately and count changes to the mounted array and index rebuilds after warm-up. This would distinguish a cost present without lookups from work carried over from the previous sweep. This experiment does not identify the responsible instruction or establish a change in frame latency.

## Method

Linux x86_64, AMD EPYC 9V74 virtual CPU, Swift 6.3.3. Rebuilt both portable LoomUI variants serially with `-O` in batch mode against the same Release dependencies. Only `PortableLoomView.swift` differed, Git blobs `9ff1013` and `c416b72`. No concurrent builds or GPU rendering.

Ran 128 consecutive pairs of fresh processes on CPU 4, alternating which version ran first. Both received fixed decimal keys 0–127 in order, a zero-spacing stack of 20 × 1 rows in a 200 × 1,024 window, and nonplaying artwork for even IDs. Each process discarded 10 warm-up batches and recorded 60 batches. Every one of 122,880 measured passes returned 64 hits. Each process checked all 128 final answers individually.

Monotonic timestamps bracketed each update and sweep. Per batch, each phase is its eight durations summed and divided by eight. Elapsed time is the last end minus the first start, divided by eight, including inter-pass gaps. Percentiles are computed separately and do not add. The thread CPU timer brackets the whole batch slightly more widely. The intervals use 5,000 paired bootstrap resamples of entire process pairs, seed 20261225. They describe variability within this run on one host.

## Reproduce

Run `python3 analyze.py` beside `samples.csv.gz` to verify the raw data and regenerate `result.log` (Python 3.12.16, NumPy 2.3.5). To rerun the timing, use a fresh copy of this folder and a separate clean checkout of TelegramMessenger/Loom at `fef016128edad62a2a11ccd38a5e9430ed1f95d2`. Keep the patch uncommitted so the build script can read the baseline from HEAD.

```sh
export LOOM_ROOT=/absolute/path/to/clean/Loom
git -C "$LOOM_ROOT" apply "$PWD/lookup.patch"
(cd "$LOOM_ROOT" && LOOM_PORTABLE=1 swift build -j 5 --target LoomUI -c release \
  -Xswiftc -no-whole-module-optimization -Xswiftc -enable-batch-mode)
bash build.sh
taskset -c 4 python3 run.py
python3 analyze.py
```

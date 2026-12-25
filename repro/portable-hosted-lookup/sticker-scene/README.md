# Sticker grid on Linux

A warm sweep of 70 hosted media lookups took **5.63 µs before and 4.35 µs with the patch** at the median. The order comes from the packaged desktop renderer. The timings come from a separate portable LoomView replay. They measure only the lookup.

## What the desktop app did

I ran the [Ubuntu 24.04 CI package](https://github.com/govbss-spec/Loom/actions/runs/51710236253/artifacts/17821045837) from `0994722d8` (Swift 6.2.3). The headless fixture used the shipped `sticker-grid-fling.loom`, its 520 × 1,360 viewport and all 1,500 rows from LoomBenchScenes, seed 42.

The CLI logged **missing sticker media** and drew placeholders. To identify individual tiles I repeated each shot with only the media name suffix changed from the repeated hue to the unique row ID. At each position the seeded and labelled shots had byte-identical PNGs and equal inspector trees **on the same executable**. This checks the diagnostic labels against the fallback rendering. It establishes neither visual parity across revisions nor decoded sticker playback.

| Shot | Media in tree | Marked visible | Distinct seeded names | Distinct labelled IDs |
|---|---:|---:|---:|---:|
| Initial | 100 | 65 | 33 | 70 |
| One scroll step | 105 | 70 | 34 | 75 |

`Painter.swift` routes media elements to `media(_:_:_:_:)` and logs unresolved names via `Log.missing`. `Theme.swift` logs each message once per process. The labelled IDs therefore capture **first visits to the fallback**. They omit repeat calls and frame boundaries. The scrolled process includes earlier visits. Its 75 IDs include five additions to the initial 70. In both cases the IDs matched a prefix of the inspector's media order. Restoring the original hues and deduplicating reproduced the seeded logs in order.

The desktop CLI constructs a standalone `Screen` in `Program/Program.swift` and `Bench.swift`. The latter configures an image provider. Only the `Screen(LoomViewSurfaceRequest)` initializer in `DesktopStage.swift` installs the optional `painter.hostsContent` callback used at `Painter.swift:2088`. These CLI paths bypass that callback. On this headless host `--bench sticker-grid-fling --frames 12 --json …` also timed out after 10 s without a report. There is no desktop frame-time comparison here.

## Portable replay

I compiled the same scene and loaded the original seeded rows into a portable LoomView with 100 nonplaying hosted layers. The harness checked numeric ancestor keys, media names and the initial 70-ID prefix. Only that prefix was replayed. Each variant returned all **8,601,600** measured hits and passed a final check of every mounted element.

| µs per 70 lookups | Before | Submitted | Change | Faster process pairs |
|---|---:|---:|---:|---:|
| Median | 5.6293 | 4.3528 | −22.7% | 16/16 |
| p95 | 7.5661 | 6.0343 | −20.2% | 12/16 |

Swift 6.3.3, Linux x86_64, CPU 4. I linked against existing optimized LoomUI objects with identical Release dependencies. Only `PortableLoomView.swift` differed (Git blobs `9ff1013` and `c416b72`). I ran 16 fresh process pairs serially, alternating order. Each process discarded 10 warm-up batches and timed 60 batches of 128 sweeps. The table pools 960 batch averages per variant. The p95 uses linear interpolation and varied across pairs. The timer excludes view setup, initial indexing, updates, layout, drawing and GPU work. The result does not cover unhosted misses, scrolling updates or latency per frame.

## Reproduce

Run `python3 analyze.py` to check the raw CSV and regenerate the summary. The four shot logs, image digests in `orders.log`, and first-visit lists are included. Use a fresh copy for reruns. No binaries or screenshots are bundled.

For the headless check save the linked artifact as `.build/packaged.zip` and run the following commands from this directory.

```sh
echo 'a3f38d842734b8214e2afde3d5b2870e7cd8148e085aedc645829468ab9f2847  .build/packaged.zip' | sha256sum -c -
unzip -p .build/packaged.zip LoomDesktop.tar.gz | tar -xz --no-same-owner -C .build
python3 paint-orders.py
```

The script runs this command in the unpacked LoomDesktop folder, first with the seed and then with the diagnostic labels. It repeats both with `--scroll 230,540,0,-160`.

```sh
./LoomDesktop Loom_LoomBenchScenes.resources/Scenarios/sticker-grid-fling.loom \
  --mock ../stickers.json --size 520x1360 --fixture --shot ../shot.png --tree ../tree.json --verbose
```

For the replay use a fresh checkout of TelegramMessenger/Loom at `fef016128edad62a2a11ccd38a5e9430ed1f95d2` with Swift 6.3.3 on PATH. The packaged scene and kit matched that checkout byte for byte. If the artifact has expired, the copy step supplies those two files for the replay. The supplied `stickers.json` and `initial-ids.txt` suffice without running the desktop app. Keep the patch uncommitted so `prepare.sh` reads the baseline from HEAD.

```sh
export LOOM_ROOT=/absolute/path/to/clean/Loom
scene=.build/LoomDesktop/Loom_LoomBenchScenes.resources/Scenarios
mkdir -p "$scene"
cp "$LOOM_ROOT"/Benchmarks/LoomLayoutBench/Scenes/Scenarios/{sticker-grid-fling,kit}.loom "$scene/"
git -C "$LOOM_ROOT" apply "$PWD/lookup.patch"
(cd "$LOOM_ROOT" && LOOM_PORTABLE=1 swift build -j 5 --target LoomUI -c release \
  -Xswiftc -no-whole-module-optimization -Xswiftc -enable-batch-mode)
bash prepare.sh
bash link.sh
taskset -c 4 python3 run-replay.py
python3 analyze.py
```

To regenerate the seed separately, run `LOOM_PORTABLE=1 swift build --target LoomBenchScenes` in that checkout, then `bash seed.sh` from this directory and compare `.build/stickers.json` with `stickers.json`.

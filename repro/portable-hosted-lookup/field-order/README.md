# Does moving the three lookup fields help?

**Keep the submitted layout.** Restoring the original positions of existing fields produced no reliable improvement. For 128 half-hosted rows, the candidate beat the submitted combined p95 in 48 of 96 blocks. The pooled change was +7.9%, with a 95% paired interval from −7.7% to +22.5%.

The submitted build’s combined p95 rose 14.2% in the earlier focused experiment. Here it fell 8.4% against baseline, with an interval from −20.4% to +6.0%. These runs used identical baseline and submitted binaries for this case. The direction changed between runs. The reason for the original p95 increase remains unresolved.

## Measurements

Microseconds per pass, median / p95. The update and lookup phases were timed within the same combined pass.

| Work | Baseline | Submitted | Fields moved | Moved vs submitted p95, paired 95% interval |
|---|---:|---:|---:|---:|
| 128 half-hosted, update + lookup | 149.55 / 249.19 | 149.38 / 228.14 | 151.04 / 246.13 | +7.9% [−7.7%, +22.5%] |
| Update phase | 139.07 / 230.72 | 141.61 / 216.46 | 142.81 / 232.10 | +7.2% [−7.4%, +20.2%] |
| Lookup phase | 9.13 / 19.30 | 7.02 / 14.51 | 7.00 / 14.81 | +2.1% [−3.8%, +8.8%] |
| 128 half-hosted, update only | 142.25 / 242.11 | 140.77 / 225.25 | 140.17 / 227.79 | +1.1% [−9.3%, +13.6%] |
| 1,024 hosted, ordered lookup only | 466.72 / 683.24 | 66.13 / 108.56 | 67.19 / 109.14 | +0.5% [−6.4%, +8.1%] |

Both implementations improved ordered lookup p95 over baseline in all 96 blocks. The submitted implementation also improved the lookup phase p95 by 24.9% on 128 half-hosted rows. No comparison supports attributing the earlier combined p95 increase to field offsets.

## Experiment

The candidate moved `nextLayer`, `searchedLayers` and `layerPositions` after `declinedEvent`, preserving every method and the original location of `mountedLayers`. Of 140 comparable direct field offsets in the compiled LoomView objects, 120 changed in the submitted build and zero in the candidate relative to baseline. The check used the compiler's offset symbols, without instrumenting the binaries. Private fields with no such symbol are outside this count.

On the same Linux host and Swift 6.3.3 Release toolchain, CPU 4 ran 96 blocks of three modes. Each mode used three fresh processes, with each of the six version orders used 16 times. Mode order was balanced too. Each process discarded 10 batches and kept 60 batches of eight passes, giving 5,760 samples per version per mode. Elapsed time spans the first start to the eighth end, divided by eight. Each phase sums its eight individual intervals and divides by eight. The 5,000 bootstrap draws resampled entire paired blocks within each version order, seed 20261225.

The combined run and update-only control used fixed IDs 0–127 and hosted even IDs. The ordered control hosted all IDs 0–1023. Every measured lookup pass returned the expected 64 or 1,024 hits. The update-only control omitted timed lookups. Every process checked each element’s expected result after timing. These CPU measurements exclude GPU painting and apply to this host and workload.

## Reproduce

The offset inspection script requires Python 3.9 or newer and GNU `readelf` from binutils. Use `python3 analyze.py` with the three compressed CSV files to recompute `results.log`. To rebuild, first follow the [split benchmark instructions](../split/README.md) through its build step. Keep that folder’s generated `.local` directory and `LOOM_ROOT` setting. From this folder run the following in order.

```sh
bash build.sh
python3 offsets.py > offsets.log
taskset -c 4 python3 run.py
python3 analyze.py > results.log
```

`move.patch` records the experimental change against the submitted source. It was applied only in a private build directory. No production file was changed.

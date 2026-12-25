import csv
import gzip
import statistics
from pathlib import Path

import numpy as np

pairs, blocks, loops = 128, 60, 8
shape = pairs, 2, blocks, loops
raw = np.zeros((*shape, 5), dtype=np.int64)
seen = np.zeros(shape, dtype=bool)
with gzip.open(Path(__file__).with_name("samples.csv.gz"), "rt") as f:
    reader = csv.DictReader(f)
    for row in reader:
        i = int(row["pair"])
        j = ("before","submitted").index(row["version"])
        assert int(row["position"]) == (i % 2) ^ j
        index = (i, j, int(row["batch"]), int(row["iteration"]))
        assert not seen[index] and int(row["hits"]) == 64
        seen[index] = True
        raw[index] = [int(row[k]) for k in ("start_ns", "updated_ns", "end_ns", "batch_cpu_start_ns", "batch_cpu_end_ns")]
assert seen.all()
start, updated, end, cpu0, cpu1 = np.moveaxis(raw, -1, 0)
assert ((start < updated) & (updated < end) & (cpu0 < cpu1)).all()
assert (end[..., :-1] <= start[..., 1:]).all()
assert (cpu0 == cpu0[..., :1]).all() and (cpu1 == cpu1[..., :1]).all()
assert (end[:, :, :-1, -1] < start[:, :, 1:, 0]).all()
for i in range(pairs):
    assert end[i,i%2,-1,-1] < start[i,1-i%2,0,0]
    if i > 0:
        assert end[i-1,i%2,-1,-1] < start[i,i%2,0,0]

total = (end[..., -1] - start[..., 0]) / 8000
update = (updated - start).sum(axis=-1) / 8000
lookup = (end - updated).sum(axis=-1) / 8000
gap = (start[..., 1:] - end[..., :-1]).sum(axis=-1) / 8000
cpu = (cpu1[..., 0] - cpu0[..., 0]) / 8000
assert np.allclose(total, update + lookup + gap)
print("128 alternating pairs, 7680 batches of eight per side. All 122880 per-pass hit counts matched.")
print("Microseconds per pass. Effects are relative differences of the indicated pooled percentiles.")
rng = np.random.default_rng(20261225)
draws = rng.integers(0, pairs, size=(5000, pairs))
def bounds(values):
    boot = []
    for chunk in np.array_split(draws, 100):
        both = np.percentile(values[chunk], 95, axis=(1,3), method='linear')
        boot.extend(100*(both[:,1] / both[:,0]-1))
    return np.percentile(boot,[2.5,97.5])
for name, values in [("update",update), ("lookup",lookup), ("elapsed",total), ("threadCPU",cpu), ("gaps",gap)]:
    q50, q95, q99 = np.percentile(values,[50,95,99],axis=(0,2), method="linear")
    pair95 = np.percentile(values,95,axis=2)
    lower, upper = bounds(values)
    print(f"{name:10} median {q50[0]:8.3f} -> {q50[1]:8.3f} ({(q50[1]/q50[0]-1)*100:+.2f}%)  p95 {q95[0]:8.3f} -> {q95[1]:8.3f} ({(q95[1]/q95[0]-1)*100:+.2f}%)  95% paired bootstrap [{lower:+.2f}%, {upper:+.2f}%]  p99 {q99[0]:.3f} -> {q99[1]:.3f}  p95 lower in {sum(pair95[:,1] < pair95[:,0])}/128 pairs")
    if name in ("update","lookup","elapsed","threadCPU"):
        for label, subset in [("AB",values[::2]),("BA",values[1::2])]:
            a,b=np.percentile(subset,95,axis=(0,2))
            print(f"  {label} p95 {a:.2f} -> {b:.2f} ({(b/a-1)*100:+.2f}%)")
for side, label in enumerate(("before","submitted")):
    v = [a[:,side,:].ravel() for a in [total,update,lookup,gap,cpu]]
    tails = [np.argsort(a)[-384:] for a in v]
    print(label, "overlap with slowest 384 elapsed batches", *(len(set(tails[0]) & set(t)) for t in tails[1:]), "(update, lookup, gaps, cpu)")
    print("  aggregate wall breakdown of slowest 384 elapsed batches (%s)" % ", ".join(f"{a[tails[0]].sum()/v[0][tails[0]].sum()*100:.2f}%" for a in v[1:4]))
    print("  avg per pass in slowest 384 elapsed batches (total, update, lookup, gaps, cpu)", *(round(float(a[tails[0]].mean()),3) for a in v))
    print("  batches >236.13 us, >375.82 us:", (v[0]>236.13).sum(),(v[0]>375.82).sum())
    print("  wall minus thread CPU, median/p95 (us):",np.percentile(v[0]-v[-1],[50,95]))

import csv
from collections import defaultdict
from pathlib import Path
from statistics import median, quantiles

samples = defaultdict(list)
groups = defaultdict(list)
def p95(values):
    return quantiles(values, n=20, method='inclusive')[-1]
with (Path(__file__).resolve().parent/'replay.csv').open() as source:
    for row in csv.DictReader(source):
        variant, pair = row['variant'], int(row['pair'])
        assert variant in ['before', 'submitted'] and int(row['order']) == (pair % 2) ^ (variant == 'submitted')
        assert int(row['hits']) == 70 * 128 and int(row['mounted']) == 100
        assert int(row['batch']) == len(groups[variant, pair])
        us = int(row['nanoseconds']) / 128 / 1000
        groups[variant, pair].append(us)
        samples[variant].append(us)
for name in ['before', 'submitted']:
    assert len(samples[name]) == 16 * 60 and all(len(groups[name, p]) == 60 for p in range(16))
    print(f"{name} {len(samples[name])} batches, {len(samples[name])*128*70} hits")
for metric in [median,p95]:
    a, b = (metric(samples[v]) for v in ['before', 'submitted'])
    ratios = [metric(groups['before', p]) / metric(groups['submitted', p]) for p in range(16)]
    print(f"{metric.__name__} us per sweep, pooled batches: {a:.4f} -> {b:.4f}, ratio {a/b:.3f}, delta {(b/a-1)*100:.2f}%")
    print(f"paired median ratio {median(ratios):.3f}, range {min(ratios):.3f} to {max(ratios):.3f}, faster in {sum(x>1 for x in ratios)}/16")

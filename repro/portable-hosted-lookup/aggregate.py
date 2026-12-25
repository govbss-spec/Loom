"""Compute results.csv for two recorded series and their pooled observations."""
import csv
import sys
from collections import defaultdict
from pathlib import Path

from summary import describe, pairs


def collect():
    data = defaultdict(list)
    for folder, count in [(Path('.'), 8), (Path('confirmation'), 6)]:
        for key, before, after in pairs(folder, count):
            data[key].append((before, after))
    if len(data) != 40 or any(len(seq) != 14 for seq in data.values()):
        raise ValueError("Inconsistent cases across the two sets")
    return data


def summarize(seq):
    before, after = ([x for pair in seq for x in pair[side]] for side in (0, 1))
    results = [len(seq), len(before)]
    for metric in (0, 1):
        source = describe(before)[metric]
        result = describe(after)[metric]
        faster = sum(describe(y)[metric] < describe(x)[metric] for x, y in seq)
        results.extend([round(source, 5), round(result, 5), round(100 * (result / source - 1), 4), faster])
    return results


def main():
    data = collect()
    writer = csv.writer(sys.stdout)
    writer.writerow(['series', 'operation', 'order', 'rows', 'pairs', 'samples_per_build',
                     'median_before_us', 'median_after_us', 'median_change_pct', 'median_faster_pairs',
                     'p95_before_us', 'p95_after_us', 'p95_change_pct', 'p95_faster_pairs'])
    for name, subset in [('main', slice(0, 8)), ('repeat', slice(8, 14)), ('combined', slice(0, 14))]:
        for key, seq in data.items():
            writer.writerow([name, *key, *summarize(seq[subset])])


if __name__ == '__main__':
    main()

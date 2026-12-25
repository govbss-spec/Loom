"""Recompute pooled medians and inclusive p95 for one set of Loom data."""
import argparse
import math
import statistics as stats
from collections import defaultdict
from pathlib import Path


def series(path):
    groups = defaultdict(list)
    for line_no, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        phase, mode, count, iteration, us, hits = line.split()
        group = groups[phase, mode, int(count)]
        sample = float(us)
        if int(iteration) != len(group) or not math.isfinite(sample) or sample <= 0:
            raise ValueError(f"Invalid sample at {path}:{line_no}")
        group.append((sample, int(hits)))
    if len(groups) != 40 or any(len(group) != 60 for group in groups.values()):
        raise ValueError(f"Expected 40 cases and 60 samples per case in {path}")
    return groups


def pairs(directory, count):
    if count < 1:
        raise ValueError("Specify a positive number of pairs")
    cases = None
    for i in range(count):
        before = series(directory / f"before-{i}.txt")
        after = series(directory / f"cursor-{i}.txt")
        if cases is None:
            cases = before.keys()
        if cases != before.keys() or cases != after.keys():
            raise ValueError(f"Different cases in pair {i}")
        for key in before:
            if [h for _, h in before[key]] != [h for _, h in after[key]]:
                raise ValueError(f"Different hit counts in pair {i}, case {key}")
            yield key, [v for v, _ in before[key]], [v for v, _ in after[key]]


def arguments():
    parser = argparse.ArgumentParser()
    parser.add_argument("directory", type=Path, nargs="?", default=Path("."))
    parser.add_argument("count", type=int, nargs="?", default=8)
    return parser.parse_args()


def describe(values):
    return stats.median(values), stats.quantiles(values, n=20, method="inclusive")[-1]


def main():
    args = arguments()
    pooled = defaultdict(lambda: ([], []))
    for key, before, after in pairs(args.directory, args.count):
        pooled[key][0].extend(before)
        pooled[key][1].extend(after)
    for key, (before, after) in pooled.items():
        ma, pa = describe(before)
        mb, pb = describe(after)
        print("%-7s %-13s %4d  %7.2f -> %7.2f  %+6.1f%%   %7.2f -> %7.2f   %+6.1f%%   n=%d"
              % (*key, ma, mb, 100 * (mb / ma - 1), pa, pb, 100 * (pb / pa - 1), len(before)))


if __name__ == "__main__":
    main()

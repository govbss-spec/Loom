"""Report changes in within-run medians, one percentage per pair."""
from collections import defaultdict
from statistics import median
from summary import arguments, pairs


def main():
    args = arguments()
    diffs = defaultdict(list)
    for key, before, after in pairs(args.directory, args.count):
        diffs[key].append((median(after) / median(before) - 1) * 100)
    for key, changes in diffs.items():
        print("%-7s %-13s %4d %6.1f%% [%6.1f%%,%6.1f%%] %d/%d"
              % (*key, median(changes), min(changes), max(changes),
                 sum(change < 0 for change in changes), len(changes)))


if __name__ == "__main__":
    main()

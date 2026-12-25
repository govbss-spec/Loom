"""Summarize the ten recorded checkpoints without running either binary."""
from collections import defaultdict
import csv
import sys
from pathlib import Path
from statistics import median

groups = defaultdict(lambda: defaultdict(dict))
stages = ("populated", "ordered", "first_mismatch", "scrambled", "repeat", "reset",
          "reordered", "rebuilt", "reset_again", "finished")
source = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).with_name("samples.csv")
with source.open() as handle:
    for row in csv.DictReader(handle):
        n, count, p, slot = (int(row[k]) for k in ("layers", "views", "pair", "slot"))
        stage, version = row["stage"], row["version"]
        assert version == ("before","submitted")[(p % 2) ^ slot]
        hits = 0 if stage in ("populated","reset","reset_again") else (count if stage=="first_mismatch" else count*n)
        assert int(row["hits"]) == hits
        target = groups[row["allocator"], n, count, version][p]
        assert stage not in target
        target[stage] = int(row["uordblks"]) + int(row["hblkhd"])
assert len(groups) == 16
print("Allocated bytes per view relative to populated. Median [min, max] of six fresh processes.")
print("A single value means every observation was identical.")
print("allocator layers views version", *stages[1:], sep=",")
for (mode, n, count, tag), pairs in groups.items():
    assert set(pairs) == set(range(6)) and all(tuple(values)==stages for values in pairs.values())
    def summary(stage):
        data = [(v[stage]-v["populated"])/count for v in pairs.values()]
        if min(data)==max(data):
            return f"{data[0]:g}"
        return f'"{median(data):g} [{min(data):g}, {max(data):g}]"'
    print(f"{mode} {n} {count} {tag}", *(summary(stage) for stage in stages[1:]), sep=",")

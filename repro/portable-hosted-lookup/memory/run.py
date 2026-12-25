"""Collect paired, serial heap snapshots. Do not treat process time as a benchmark."""
import csv
import os
from pathlib import Path
import subprocess
import sys

kit = Path(__file__).resolve().parent
stages = ("populated", "ordered", "first_mismatch", "scrambled", "repeat", "reset",
          "reordered", "rebuilt", "reset_again", "finished")
sides = ("before", "submitted")
writer = csv.writer(sys.stdout, lineterminator="\n")
writer.writerow(("allocator","pair","slot","version","layers","views","stage","uordblks","hblkhd","hits"))
for mode in ("single_arena","default"):
    env = os.environ.copy()
    for key in tuple(env):
        if key.startswith("MALLOC_") or key in {"GLIBC_TUNABLES", "SWIFT_DETERMINISTIC_HASHING"}:
            del env[key]
    if mode == "single_arena":
        env["GLIBC_TUNABLES"] = "glibc.malloc.arena_max=1:glibc.malloc.tcache_count=0"
    configs = [(16,8),(17,8),(128,1),(128,8),(1024,1),(1024,4)] if mode == "single_arena" else [(128,8),(1024,4)]
    for n, views in configs:
        for pair in range(6):
            for slot, tag in enumerate(sides if pair % 2 == 0 else sides[::-1]):
                out = subprocess.run([str(kit / ".local" / tag),str(n),str(views)],
                                     check=True, capture_output=True, text=True, env=env)
                rows = list(csv.reader(out.stdout.splitlines()))
                assert [r[0] for r in rows] == list(stages)
                for stage, heap, mapped, hits in rows:
                    expect = 0 if stage in ("populated","reset","reset_again") else (views if stage=="first_mismatch" else views*n)
                    assert int(hits) == expect
                    writer.writerow((mode,pair,slot,tag,n,views,stage,heap,mapped,hits))

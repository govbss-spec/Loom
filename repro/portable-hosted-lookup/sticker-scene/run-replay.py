import csv
import os
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parent
assert len(os.sched_getaffinity(0)) == 1, 'Run with taskset -c <CPU>'
print('affinity', os.sched_getaffinity(0))
with (root/'replay.csv').open('w') as out:
    writer = csv.writer(out, lineterminator='\n')
    writer.writerow(['pair', 'order', 'variant', 'batch', 'nanoseconds', 'hits', 'mounted'])
    for pair in range(16):
        order = ['before', 'submitted']
        if pair % 2:
            order.reverse()
        for position, variant in enumerate(order):
            raw = subprocess.check_output([f'.build/replay-{variant}'], cwd=root, text=True)
            samples = raw.splitlines()
            assert len(samples) == 60
            for index, line in enumerate(samples):
                i, elapsed, hits, mounted = map(int, line.split(','))
                assert i == index and elapsed > 0 and hits == 70 * 128 and mounted == 100
                writer.writerow([pair, position, variant, i, elapsed, hits, mounted])
            out.flush()
        print('completed pair', pair+1, *order, flush=True)

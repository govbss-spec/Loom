import gzip
import os
from pathlib import Path
import subprocess
import time

os.chdir(Path(__file__).resolve().parent)
assert os.sched_getaffinity(0) == {4}, "use taskset -c 4 python3 run.py"
os.environ.pop("SWIFT_DETERMINISTIC_HASHING", None)
sides = ("before", "submitted")
rows = []
start = time.monotonic()
for pair in range(128):
    for position, tag in enumerate(sides if pair % 2 == 0 else sides[::-1]):
        proc = subprocess.run([f".local/{tag}/measure"], check=True, capture_output=True, text=True)
        lines = proc.stdout.splitlines()
        assert len(lines) == 480
        prefix = f"{pair},{position},{tag},"
        rows.extend(prefix + line for line in lines)
    if (pair + 1) % 16 == 0:
        print(pair + 1, "pairs", round(time.monotonic() - start, 1), "seconds", flush=True)
with gzip.open("samples.csv.gz", "wt", compresslevel=6) as out:
    out.write("pair,position,version,batch,iteration,start_ns,updated_ns,end_ns,hits,batch_cpu_start_ns,batch_cpu_end_ns\n")
    out.write("\n".join(rows) + "\n")

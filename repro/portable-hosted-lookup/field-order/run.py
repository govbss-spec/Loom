import gzip
import itertools
import os
from pathlib import Path
import random
import subprocess
import time

os.chdir(Path(__file__).resolve().parent)
assert os.sched_getaffinity(0) == {4}
os.environ.pop("SWIFT_DETERMINISTIC_HASHING",None)
rng = random.Random(20261225)
sides = ("before","submitted","moved")
modes = ("split","update","ordered")
def schedule(items):
    out = []
    for _ in range(16):
        cycle = list(itertools.permutations(items))
        rng.shuffle(cycle)
        out.extend(cycle)
    return out
mode_order = schedule(modes)
side_order = {mode:schedule(sides) for mode in modes}
start = time.monotonic()
tables = {mode:[] for mode in modes}
for block in range(96):
    for mode in mode_order[block]:
        for slot,tag in enumerate(side_order[mode][block]):
            exe = "split" if mode=="split" else "control"
            args = [f".local/{tag}/{exe}"]
            if mode != "split": args.append(mode)
            proc = subprocess.run(args, check=True, text=True, capture_output=True)
            lines = proc.stdout.splitlines()
            assert len(lines)==480
            prefix = f"{block},{slot},{tag},"
            tables[mode].extend(prefix+line for line in lines)
    if (block+1)%6==0: print(block+1,"blocks",round(time.monotonic()-start,1),"seconds",flush=True)
for mode in modes:
    with gzip.open(f"{mode}.csv.gz","wt") as out:
        out.write("block,slot,version,batch,iteration,start_ns,updated_ns,end_ns,hits,batch_cpu_start_ns,batch_cpu_end_ns\n")
        out.write("\n".join(tables[mode])+"\n")

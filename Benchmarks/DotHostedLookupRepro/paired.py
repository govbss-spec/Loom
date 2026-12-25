import json
import math
import os
from pathlib import Path
import re
import statistics
import subprocess
import sys

binaries, dest = map(Path, sys.argv[1:])
cores = sorted(os.sched_getaffinity(0))
cpu = cores[min(1, len(cores) - 1)]
all_rows = []

def run(variant, rep, focused, smoke=False):
    env = dict(os.environ)
    env.update(LOOM_COUNTS="128" if focused else "8,16,32,128,512,1024",
               LOOM_SAMPLES="6" if smoke else "60", LOOM_WARMUP="2" if smoke else "10")
    if focused:
        env["LOOM_SCENARIOS"] = "128-half-ordered-update-steady"
    else:
        env.pop("LOOM_SCENARIOS", None)
    command = ["taskset", "-c", str(cpu), str(binaries/variant)]
    result = subprocess.run(command, env=env, capture_output=True, text=True, timeout=300)
    name = f"{variant}-{rep}-{'focus' if focused else 'all'}-{'smoke' if smoke else 'measure'}"
    (dest/(name+".stdout")).write_text(result.stdout)
    (dest/(name+".stderr")).write_text(result.stderr)
    if result.returncode:
        raise RuntimeError(f"{name} exited {result.returncode}: {result.stderr[-1600:]}")
    rows=[json.loads(line) for line in result.stdout.splitlines() if line.startswith("{")]
    assert len(rows)==(1 if focused else 56), (name,len(rows))
    for row in rows:
        row.update(variant=variant,rep=rep,focused=focused)
        assert len(row["samples"])==int(env["LOOM_SAMPLES"])
        assert all(math.isfinite(x) and x>0 for x in row["samples"])
    print(name, "cases",len(rows),flush=True)
    return rows

for variant in ("baseline","candidate"):
    run(variant, -1, True, True)

for focused, pairs in ((False, 6), (True, 8)):
    for rep in range(pairs):
        variants=("baseline","candidate") if rep%2==0 else ("candidate","baseline")
        pair=[]
        for variant in variants:
            pair.extend(run(variant,rep,focused))
        base=[x for x in pair if x["variant"]=="baseline"]
        cand=[x for x in pair if x["variant"]=="candidate"]
        assert [(x["case"],x["hits"],x["loops"]) for x in base] == [(x["case"],x["hits"],x["loops"]) for x in cand]
        all_rows.extend(pair)
        (dest/"paired-results.json").write_text(json.dumps(all_rows,indent=2))
def percentile(values,q):
    values=sorted(values)
    return values[max(0,math.ceil(q*len(values))-1)]

summary=[]
for key in sorted({r["case"] for r in all_rows}):
    rows=[r for r in all_rows if r["case"]==key]
    a=[r for r in rows if r["variant"]=="baseline"]
    b=[r for r in rows if r["variant"]=="candidate"]
    av=[x for r in a for x in r["samples"]]
    bv=[x for r in b for x in r["samples"]]
    a50,b50=percentile(av,.5),percentile(bv,.5)
    a95,b95=percentile(av,.95),percentile(bv,.95)
    result={"case":key,"pairs":len(a),"p50_base_us":a50,"p50_candidate_us":b50,"p95_base_us":a95,"p95_candidate_us":b95,
            "p50_delta_pct":(b50/a50-1)*100,"p95_delta_pct":(b95/a95-1)*100,
            "p95_candidate_faster_pairs":sum(y["p95_us"]<x["p95_us"] for x,y in zip(a,b))}
    summary.append(result)
    print(json.dumps(result,sort_keys=True),flush=True)
(dest/"summary.json").write_text(json.dumps(summary,indent=2))

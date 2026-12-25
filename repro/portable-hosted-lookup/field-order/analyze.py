import csv
import gzip
import itertools
from pathlib import Path
import numpy as np

root=Path(__file__).resolve().parent
tags=("before","submitted","moved")
modes=("split","update","ordered")
nsamples=96
rng=np.random.default_rng(20261225)

def load(mode):
    expected={"split":64,"update":0,"ordered":1024}[mode]
    dims=(nsamples,3,60,8)
    raw=np.zeros((*dims,5),dtype=np.int64)
    seen=np.zeros(dims,dtype=bool)
    order=np.full((nsamples,3),-1)
    last=0
    with gzip.open(root/f"{mode}.csv.gz","rt") as f:
        for row in csv.DictReader(f):
            v=tags.index(row["version"])
            i,slot=int(row["block"]),int(row["slot"])
            assert order[i,slot] in (-1,v)
            order[i,slot]=v
            k=(i,v,int(row["batch"]),int(row["iteration"]))
            assert not seen[k] and int(row["hits"])==expected
            seen[k]=True
            raw[k]=[int(row[key]) for key in ("start_ns","updated_ns","end_ns","batch_cpu_start_ns","batch_cpu_end_ns")]
            assert last<raw[k][0]<raw[k][1]<raw[k][2]
            last=raw[k][2]
    assert seen.all()
    start,updated,end,cpu0,cpu1=np.moveaxis(raw,-1,0)
    assert (cpu0==cpu0[...,0:1]).all() and (cpu1==cpu1[...,0:1]).all() and (cpu1>cpu0).all()
    values={"elapsed":(end[...,-1]-start[...,0])/8000,"thread_cpu":(cpu1[...,0]-cpu0[...,0])/8000}
    if mode=="split":
        values["update_phase"]=(updated-start).sum(axis=-1)/8000
        values["lookup_phase"]=(end-updated).sum(axis=-1)/8000
    strata=[]
    for seq in itertools.permutations(range(3)):
        chosen=np.flatnonzero((order==seq).all(axis=1))
        assert len(chosen)==16
        strata.append(chosen)
    return values,strata

def bootstrap(values,draws):
    out=[]
    for d in np.array_split(draws,100):
        out.append(np.percentile(values[d],95,axis=(1,3)))
    return np.concatenate(out)

def triple(vals):
    return '  '.join(f"{x:8.3f}" for x in vals)

for mode in modes:
    times,strata=load(mode)
    draws=np.hstack([rng.choice(stratum,size=(5000,16),replace=True) for stratum in strata])
    print(mode,"96 blocks x 3 processes x 60 batches x 8 passes, all checks passed")
    for metric,values in times.items():
        q50,q95,q99=np.percentile(values,[50,95,99],axis=(0,2))
        pair95=np.percentile(values,95,axis=2)
        boot=bootstrap(values,draws)
        print(f"  {metric} before/submitted/moved: median {triple(q50)}  p95 {triple(q95)}  p99 {triple(q99)}")
        for a,b in ((0,1),(0,2),(1,2)):
            low,high=np.percentile(100*(boot[:,b]/boot[:,a]-1),[2.5,97.5])
            change=100*(pair95[:,b]/pair95[:,a]-1)
            print(f"    {tags[a]} -> {tags[b]}  median {(q50[b]/q50[a]-1)*100:+.2f}%  p95 {(q95[b]/q95[a]-1)*100:+.2f}%  95% interval [{low:+.2f}%, {high:+.2f}%]  median paired p95 {np.median(change):+.2f}%  p95 lower in {sum(change<0)}/96")
        if metric in ("elapsed","update_phase"):
            for order,idx in zip(itertools.permutations("BSM"),strata):
                q=np.percentile(values[idx],95,axis=(0,2))
                print(f"    {''.join(order)} p95 {triple(q)}   submitted -> moved {(q[2]/q[1]-1)*100:+.2f}%")

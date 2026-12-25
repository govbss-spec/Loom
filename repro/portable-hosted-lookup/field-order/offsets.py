import re
import subprocess
from pathlib import Path

def offsets(tag):
    root=Path(".local") if tag=="moved" else Path("../split/.local")
    obj=root/tag/"objects"/"PortableLoomView.swift.o"
    sections=subprocess.check_output(["readelf","-SW",str(obj)],text=True)
    bases={k:int(v,16) for k,v in re.findall(r"\[\s*(\d+)\]\s+\S+\s+PROGBITS\s+\S+\s+([a-fA-F0-9]+)",sections)}
    symbols=subprocess.check_output(["readelf","-sW",str(obj)],text=True)
    data=obj.read_bytes()
    result={}
    for line in symbols.splitlines():
        cols=line.split()
        if len(cols)!=8 or not cols[7].startswith("$s6LoomUI0A4ViewC") or not cols[7].endswith("Wvd"): continue
        if cols[2]!="8" or cols[6] not in bases: continue
        base=bases[cols[6]]+int(cols[1],16)
        raw=cols[7].removeprefix("$s6LoomUI0A4ViewC")
        n=re.match(r"\d+",raw)
        if not n: continue
        name=raw[n.end():n.end()+int(n.group())]
        assert name not in result
        result[name]=int.from_bytes(data[base:base+8],"little")
    return result

a,b,c=map(offsets,["before","submitted","moved"])
common=set(a)&set(b)&set(c)
print("Common direct-field offset symbols",len(common),"count changed vs before",sum(a[k]!=b[k] for k in common),sum(a[k]!=c[k] for k in common))
print("name before submitted moved")
for key in sorted(common,key=lambda k:a[k]):
    print(key,a[key],b[key],c[key])

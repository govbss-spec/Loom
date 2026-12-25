"""Read the byte count requested for LoomView from Linux x86-64 Swift 6.3.3 objects."""
from pathlib import Path
import os
import re
import subprocess

kit = Path(__file__).resolve().parent
objects = Path(os.environ.get("SPLIT_OBJECTS", kit.parent / "split" / ".local"))
constructor = ".text.$s6LoomUI0A4ViewC5frameAC10Foundation6CGRectV_tcfC"
destructor = ".text.$s6LoomUI0A4ViewCfD"


def size(obj, section, runtime):
    code = subprocess.check_output(
        ["objdump", "-drw", "--section=" + section, str(obj)], text=True)
    lines = code.splitlines()
    # The first allocation in init(frame:) is the view. Later calls allocate other objects.
    stop = next(i for i, line in enumerate(lines) if "R_X86_64_PLT32" in line and runtime in line)
    nearby = "\n".join(lines[stop - 5:stop])
    size_args = re.findall(r"\bmov\s+\$(0x[\da-f]+),%esi\b", nearby)
    if len(size_args) != 1 or not re.search(r"\bmov\s+\$0x7,%edx\b", nearby):
        raise ValueError("Unexpected calling sequence for " + runtime)
    return int(size_args[0], 16)


values = []
for tag in ("before", "submitted"):
    obj = objects / tag / "objects" / "PortableLoomView.swift.o"
    alloc = size(obj, constructor, "swift_allocObject")
    dealloc = size(obj, destructor, "swift_deallocClassInstance")
    if alloc != dealloc:
        raise ValueError("Allocation and deallocation sizes differ")
    print(f"{tag}: swift_allocObject {alloc:#x}, swift_deallocClassInstance {dealloc:#x}, {alloc} bytes")
    values.append(alloc)
print(f"Requested size change per LoomView: {values[1] - values[0]:+d} bytes")

"""Record deduplicated media fallback names on the packaged desktop renderer."""
import hashlib
import json
import re
import subprocess
from pathlib import Path

base = Path(__file__).resolve().parent
work = base / ".build"
root = work / "LoomDesktop"
source = "Loom_LoomBenchScenes.resources/Scenarios/sticker-grid-fling.loom"
raw = (base / "stickers.json").read_bytes()
(work / "stickers.json").write_bytes(raw)
seed = json.loads(raw)["state"]["items"]
assert len(seed) == 1500 and all(row["id"] == i for i, row in enumerate(seed))
labelled = json.loads(raw)
for row in labelled["state"]["items"]:
    row["hue"] = row["id"]
(work / "labelled.json").write_text(json.dumps(labelled, ensure_ascii=False))

for state, actions in [("initial", []), ("scroll", ["--scroll", "230,540,0,-160"])]:
    snapshots = []
    for label in ["stickers", "labelled"]:
        name = f"{state}-{label}"
        png = work / (name + ".png")
        tree = work / (name + ".json")
        cmd = ["./LoomDesktop", source, "--mock", f"../{label}.json", "--size", "520x1360",
               "--fixture", "--shot", str(png), "--tree", str(tree), "--verbose", *actions]
        run = subprocess.run(cmd, cwd=root, check=True, capture_output=True, text=True, timeout=60)
        (base / (name + ".log")).write_text(run.stdout + run.stderr)
        items = json.loads(tree.read_text())
        media = [e for e in items if e["kind"] == "media"]
        visible = [e for e in media if e.get("visible")]
        observed = list(map(int, re.findall(r"missing media: sticker:(\d+)", run.stderr)))
        snapshots.append((items, png.read_bytes(), observed))
        print(name, len(items), "elements", len(media), "media", len(visible), "visible",
              len(observed), "distinct paint names")
        print("image", hashlib.sha256(png.read_bytes()).hexdigest())
        if label == "labelled":
            print("labelled order", observed)
            print("visible paths", [e["path"] for e in visible[:3] + visible[-3:]])
    print("trees equal", snapshots[0][0] == snapshots[1][0],
          "pixels and encoding equal", snapshots[0][1] == snapshots[1][1])
    ids = snapshots[1][2]
    projected = list(dict.fromkeys(seed[i]["hue"] for i in ids))
    print("ordered deduplicated seeded names matched", projected == snapshots[0][2])
    assert snapshots[0][:2] == snapshots[1][:2] and projected == snapshots[0][2]
    assert len(media) == (100 if state == "initial" else 105)
    assert len(visible) == (65 if state == "initial" else 70)
    assert len(ids) == (70 if state == "initial" else 75)
    paths = [int(e["path"].split(".")[4]) for e in media]
    assert paths == [row["id"] for row in seed if not row["header"]][:len(paths)]
    assert ids == paths[:len(ids)]
    (base / (state + "-ids.txt")).write_text("".join(f"{i}\n" for i in ids))

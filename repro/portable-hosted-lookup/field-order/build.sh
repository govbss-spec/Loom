#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
base="$PWD"
prev="$base/../split/.local"
repo="${LOOM_ROOT:-$(cd ../Loom && pwd)}"
release="$repo/.build/x86_64-unknown-linux-gnu/release"
if [[ -x ../toolchain/usr/bin/swiftc ]]; then export PATH="$(cd ../toolchain/usr/bin && pwd):$PATH"; fi
work="$base/.local"
mkdir -p "$work"/{tmp,cache,before,submitted,moved}
export TMPDIR="$work/tmp" SWIFTPM_MODULECACHE_OVERRIDE="$work/cache" LOOM_PORTABLE=1
src=Sources/LoomUI/Portable
file=PortableLoomView.swift
dir="$work/moved"
if [[ "${1:-all}" != "link" ]]; then
    swiftc --version
    mkdir -p "$dir"/{sources,objects,Modules}
    cp "$prev/submitted/sources"/*.swift "$dir/sources/"
    python3 - "$dir" "$prev" <<'PY'
import json, pathlib, sys
d,prev=map(pathlib.Path,sys.argv[1:])
names=[pathlib.Path(p).name for p in (prev/'submitted/sources.txt').read_text().splitlines()]
assert len(set(names))==len(names)==687
(d/'sources.txt').write_text(''.join(str(d/'sources'/name)+'\n' for name in names))
(d/'objects.json').write_text(json.dumps({str(d/'sources'/name):{'object':str(d/'objects'/(name+'.o'))} for name in names}))
path=d/'sources/PortableLoomView.swift'
data=path.read_text()
fields='''    private var nextLayer = 0
    private var searchedLayers = false
    private var layerPositions: [ObjectIdentifier: Int] = [:]
'''
last='    private weak var declinedEvent: LoomInputEvent?\n'
assert data.count(fields)==data.count(last)==1
path.write_text(data.replace(fields,'').replace(last,last+fields))
PY
    git hash-object "$dir/sources/$file"
    diff -u --label "a/$src/$file" --label "b/$src/$file" "$prev/submitted/sources/$file" "$dir/sources/$file" > move.patch || test $? == 1
    swiftc -module-name LoomUI -emit-module -emit-module-path "$dir/Modules/LoomUI.swiftmodule" \
      -emit-dependencies -emit-object -output-file-map "$dir/objects.json" @"$dir/sources.txt" \
      -I "$release/Modules" -target x86_64-unknown-linux-gnu -O -j5 -DSWIFT_PACKAGE \
      -DSWIFT_MODULE_RESOURCE_BUNDLE_UNAVAILABLE -module-cache-path "$work/cache" -parse-as-library \
      -swift-version 5 -DLOOM_PORTABLE -g -no-whole-module-optimization -enable-batch-mode \
      -Xcc -fPIC -Xcc -g -package-name loom -Xcc -fno-omit-frame-pointer > "$dir/compiler.log" 2>&1 \
      || { tail -30 "$dir/compiler.log"; exit 1; }
    echo "moved $(find "$dir/objects" -name '*.swift.o' | wc -l) module objects"
fi
shopt -s nullglob
dependencies=()
for mod in LoomNavigation LoomCoreAnimation LoomGeometry LoomGame LoomPortableSIMD LoomSIMD LoomLayoutPlans LoomWireBytes LoomTiledImport LoomAsepriteImport LoomCore LoomCompiler; do
    files=("$release/$mod.build/"*.swift.o)
    if (( ${#files[@]} == 0 )); then files=("$release/$mod-tool.build/"*.swift.o); fi
    (( ${#files[@]} > 0 ))
    dependencies+=("${files[@]}")
done
for tag in before submitted moved; do
    dir="$prev/$tag"
    if [[ "$tag" == moved ]]; then dir="$work/moved"; fi
    for harness in split control; do
        if [[ "$tag" != moved && "$harness" == split ]]; then
            cp "$dir/measure" "$work/$tag/split"
            continue
        fi
        swiftc -O -swift-version 5 -module-cache-path "$work/cache" -I "$dir/Modules" -I "$release/Modules" \
           -I "$release/Modules-tool" -I "$repo/Sources/LoomZlib" -DLOOM_PORTABLE "$harness.swift" \
           "${dependencies[@]}" "$dir"/objects/*.swift.o -lz -o "$work/$tag/$harness"
    done
done

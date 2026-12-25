#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
base="$PWD"
repo="${LOOM_ROOT:-$(cd ../Loom && pwd)}"
release="$repo/.build/x86_64-unknown-linux-gnu/release"
if [[ -x ../toolchain/usr/bin/swiftc ]]; then export PATH="$(cd ../toolchain/usr/bin && pwd):$PATH"; fi
work="$base/.local"
mkdir -p "$work"/{tmp,cache}
export TMPDIR="$work/tmp" SWIFTPM_MODULECACHE_OVERRIDE="$work/cache" LOOM_PORTABLE=1
src=Sources/LoomUI/Portable
file=PortableLoomView.swift
if [[ "${1:-all}" != "link" ]]; then
    swiftc --version
    cmp <(git -C "$repo" show "HEAD:$src/$file") "$repo/$src/$file" >/dev/null && { echo "No source change relative to HEAD"; exit 1; }
    python3 - "$repo" "$work" <<'PY'
import json, pathlib, sys
root,work=map(pathlib.Path,sys.argv[1:])
rel=root/'.build/x86_64-unknown-linux-gnu/release'
command=json.loads((rel/'description.json').read_text())['swiftCommands']['C.LoomUI-x86_64-unknown-linux-gnu-release.module']
names=[pathlib.Path(p).name for p in command['sources']]
assert len(set(names))==len(names)
for label in ['before','submitted']:
    d=work/label
    (d/'Modules').mkdir(parents=True,exist_ok=True)
    (d/'objects').mkdir(exist_ok=True)
    (d/'sources.txt').write_text(''.join(str(d/'sources'/name)+'\n' for name in names))
    (d/'objects.json').write_text(json.dumps({str(d/'sources'/name):{'object':str(d/'objects'/(name+'.o'))} for name in names}))
PY
    for tag in before submitted; do
        dir="$work/$tag"
        mkdir -p "$dir/sources"
        cp "$repo/$src"/*.swift "$dir/sources/"
        if [[ "$tag" == "before" ]]; then git -C "$repo" show "HEAD:$src/$file" > "$dir/sources/$file"; fi
        printf '%s %s ' "$tag" "$file"
        git hash-object "$dir/sources/$file"
        swiftc -module-name LoomUI -emit-module -emit-module-path "$dir/Modules/LoomUI.swiftmodule" \
          -emit-dependencies -emit-object -output-file-map "$dir/objects.json" @"$dir/sources.txt" \
          -I "$release/Modules" -target x86_64-unknown-linux-gnu -O -j5 -DSWIFT_PACKAGE \
          -DSWIFT_MODULE_RESOURCE_BUNDLE_UNAVAILABLE -module-cache-path "$work/cache" -parse-as-library \
          -swift-version 5 -DLOOM_PORTABLE -g -no-whole-module-optimization -enable-batch-mode \
          -Xcc -fPIC -Xcc -g -package-name loom -Xcc -fno-omit-frame-pointer > "$dir/compiler.log" 2>&1 \
          || { tail -30 "$dir/compiler.log"; exit 1; }
        echo "$tag $(find "$dir/objects" -name '*.swift.o' | wc -l) module objects"
    done
fi
shopt -s nullglob
dependencies=()
for mod in LoomNavigation LoomCoreAnimation LoomGeometry LoomGame LoomPortableSIMD LoomSIMD LoomLayoutPlans LoomWireBytes LoomTiledImport LoomAsepriteImport LoomCore LoomCompiler; do
    files=("$release/$mod.build/"*.swift.o)
    if (( ${#files[@]} == 0 )); then files=("$release/$mod-tool.build/"*.swift.o); fi
    (( ${#files[@]} > 0 ))
    dependencies+=("${files[@]}")
done
for tag in before submitted; do
    dir="$work/$tag"
    swiftc -O -swift-version 5 -module-cache-path "$work/cache" -I "$dir/Modules" -I "$release/Modules" \
      -I "$release/Modules-tool" -I "$repo/Sources/LoomZlib" -DLOOM_PORTABLE split.swift \
      "${dependencies[@]}" "$dir"/objects/*.swift.o -lz -o "$dir/measure"
done

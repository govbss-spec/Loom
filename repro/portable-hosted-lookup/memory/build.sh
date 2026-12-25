#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
kit=$PWD
repo=${LOOM_ROOT:?Set LOOM_ROOT to the absolute path of the Loom checkout used by ../split}
split=${SPLIT_OBJECTS:-"$kit/../split/.local"}
release="$repo/.build/x86_64-unknown-linux-gnu/release"
if [[ ! -d "$release/Modules" || ! -d "$split/submitted/objects" || ! -d "$split/before/objects" ]]; then
    echo 'Run the build steps in ../split/README.md first.' >&2
    exit 1
fi
mkdir -p "$kit/.local"/{tmp,cache}
export TMPDIR="$kit/.local/tmp" SWIFTPM_MODULECACHE_OVERRIDE="$kit/.local/cache"
shopt -s nullglob
dependencies=()
for mod in LoomNavigation LoomCoreAnimation LoomGeometry LoomGame LoomPortableSIMD LoomSIMD LoomLayoutPlans LoomWireBytes LoomTiledImport LoomAsepriteImport LoomCore LoomCompiler; do
    files=("$release/$mod.build/"*.swift.o)
    if (( ${#files[@]} == 0 )); then files=("$release/$mod-tool.build/"*.swift.o); fi
    (( ${#files[@]} > 0 ))
    dependencies+=("${files[@]}")
done
swiftc --version
getconf GNU_LIBC_VERSION
for tag in before submitted; do
    dir="$split/$tag"
    blob=$(git hash-object "$dir/sources/PortableLoomView.swift")
    objects=("$dir"/objects/*.swift.o)
    echo "$tag $blob ${#objects[@]} objects"
    [[ ${#objects[@]} == 687 ]]
    case "$tag" in
        before) [[ $blob == 9ff1013ff82637228c7754e411957374d414fd7b ]] ;;
        submitted) [[ $blob == c416b72911c772e5c95037a5c7459e554f7ba938 ]] ;;
    esac
    swiftc -O -swift-version 5 -module-cache-path "$kit/.local/cache" -I "$kit" \
      -I "$dir/Modules" -I "$release/Modules" -I "$release/Modules-tool" -I "$repo/Sources/LoomZlib" \
      -DLOOM_PORTABLE memory.swift "${dependencies[@]}" "${objects[@]}" -lz -o "$kit/.local/$tag"
done

#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
base=aee0f2dc779e8b875625a5560fb0f5f337f9317a
git merge-base --is-ancestor "$base" HEAD
dest="$PWD/Benchmarks/DotHostedLookupRepro/results"
mkdir -p "$dest"
swift --version | tee "$dest/swift-version.txt"
export DOT_HOSTED_BENCH=1 LOOM_PORTABLE=1
file=Sources/LoomUI/Portable/PortableLoomView.swift
temp=$(mktemp -d)
cp "$file" "$temp/candidate.swift"
trap 'cp "$temp/candidate.swift" "$file"' EXIT
flags=(-c release -j 2 -Xswiftc -no-whole-module-optimization)
git show "$base:$file" > "$file"
swift build "${flags[@]}" --product DotHostedLookupBench > "$dest/baseline-build.log" 2>&1 || { tail -n 80 "$dest/baseline-build.log"; exit 1; }
cp .build/release/DotHostedLookupBench "$temp/baseline"
cp "$temp/candidate.swift" "$file"
swift build "${flags[@]}" --product DotHostedLookupBench > "$dest/candidate-build.log" 2>&1 || { tail -n 80 "$dest/candidate-build.log"; exit 1; }
cp .build/release/DotHostedLookupBench "$temp/candidate"
python3 Benchmarks/DotHostedLookupRepro/paired.py "$temp" "$dest"

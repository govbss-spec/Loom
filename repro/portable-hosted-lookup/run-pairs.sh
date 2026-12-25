#!/usr/bin/env bash
set -euo pipefail
if (( $# < 2 || $# > 3 )); then
    echo "Usage: bash run-pairs.sh BIN_DIRECTORY NEW_RESULT_DIRECTORY [PAIR_COUNT]" >&2
    exit 2
fi
kit=$(cd -- "$(dirname -- "$0")" && pwd -P)
bin=$(cd -- "$1" && pwd -P)
dest=$2
pairs=${3:-8}
if [[ ! $pairs =~ ^[1-9][0-9]*$ ]]; then
    echo "Expected a positive number of pairs" >&2
    exit 2
fi
for tag in before cursor; do
    if [[ ! -x "$bin/bench-$tag" ]]; then
        echo "Missing $bin/bench-$tag" >&2
        exit 1
    fi
done
# A new directory keeps the archived samples separate from each rerun.
mkdir -- "$dest"
{
    for ((i=0; i<pairs; i++)); do
        if ((i % 2 == 0)); then
            order=(before cursor)
        else
            order=(cursor before)
        fi
        for tag in "${order[@]}"; do
            file="$dest/$tag-$i.txt"
            "$bin/bench-$tag" > "$file"
            echo "$tag $i $(wc -l < "$file")"
        done
    done
    python3 -B "$kit/summary.py" "$dest" "$pairs"
} | tee "$dest/cursor-pairs.log"
python3 -B "$kit/paired-results.py" "$dest" "$pairs" > "$dest/paired-results.log"

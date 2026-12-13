#!/usr/bin/env bash
# Local-mode Hadoop Streaming. Parallel row blocks share a read-only rating matrix.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
training=$(realpath "${1:?Pass the notebook training.tsv}")
work=$(realpath -m "${2:?Pass a fresh work directory}")
mkdir -p "$work" "$root/results"
cd "$work"
g++ -std=c++17 -O3 -fopenmp "$root/hadoop/neighbors.cpp" -o neighbors
for mode in items users; do
  case "$mode" in
    items) n=10653 ;;
    users) n=69878 ;;
  esac
  for ((start=0; start<n; start+=1024)); do
    end=$((start+1024))
    echo "$start $((end<n ? end : n))"
  done > "$mode.ranges"
  mapred streaming -D mapreduce.framework.name=local -D fs.defaultFS=file:/// \
    -D mapreduce.job.reduces=0 -D mapreduce.task.timeout=1800000 \
    -input "file://$work/$mode.ranges" -output "file://$work/$mode.out" \
    -cmdenv "OMP_NUM_THREADS=${THREADS:-8}" \
    -mapper "$work/neighbors $mode $training"
  cat "$mode.out"/part-* | gzip -n > "$root/results/hadoop-$mode-top30.tsv.gz"
done

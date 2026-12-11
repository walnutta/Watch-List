#!/usr/bin/env bash
set -euo pipefail

if (( $# != 4 )) || [[ $1 != users && $1 != items ]]; then
    echo "Usage: bash hadoop/run.sh {users|items} TRAIN_TSV OUTPUT_DIR FOCAL_ID_FILE" >&2
    exit 2
fi

mode=$1
input=$2
output=${3%/}
focal=$(realpath "$4")
script=$(realpath "$(dirname "${BASH_SOURCE[0]}")/cosine.py")
reducers=${REDUCERS:-2}
temp_dir=$(mktemp -d)
trap 'rm -f "$temp_dir/norms.tsv"; rmdir "$temp_dir"' EXIT

if [[ ! -s $focal || -z $output || ! $reducers =~ ^[1-9][0-9]*$ ]]; then
    echo "Provide a nonempty focal ID file, an output path, and a positive REDUCERS value." >&2
    exit 2
fi

mapred streaming \
    -D "mapreduce.job.reduces=$reducers" \
    -files "$script" \
    -input "$input" -output "$output/norms" \
    -mapper "python3 cosine.py map-norms $mode" \
    -combiner "python3 cosine.py sum-norms" \
    -reducer "python3 cosine.py sum-norms"

hadoop fs -cat "$output/norms/part-*" > "$temp_dir/norms.tsv"

mapred streaming \
    -D "mapreduce.job.reduces=$reducers" \
    -files "$script,$focal#focal-ids.txt" \
    -input "$input" -output "$output/contributions" \
    -mapper "python3 cosine.py map-coordinates $mode" \
    -reducer "python3 cosine.py reduce-coordinates focal-ids.txt"

mapred streaming \
    -D "mapreduce.job.reduces=$reducers" \
    -files "$script,$temp_dir/norms.tsv" \
    -input "$output/contributions" -output "$output/similarities" \
    -mapper cat \
    -combiner "python3 cosine.py combine-pairs" \
    -reducer "python3 cosine.py score-pairs norms.tsv"

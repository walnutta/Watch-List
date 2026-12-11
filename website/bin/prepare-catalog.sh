#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

complete_catalog() {
  [[ -s "$1" ]] && ruby -rjson -e 'exit(JSON.parse(File.read(ARGV[0])).fetch("movies").length >= 10681)' "$1"
}

output=storage/catalog.json
if complete_catalog "$output" || complete_catalog "${MOVIELENS_CATALOG_PATH:-}"; then
  exit 0
fi

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
python3 -m venv "$scratch/python"
"$scratch/python/bin/python" -m pip install --disable-pip-version-check --no-input numpy pandas scipy certifi

archive=${MOVIELENS_ARCHIVE:-"$scratch/ml-10m.zip"}
if [[ -z ${MOVIELENS_ARCHIVE:-} ]]; then
  ca_bundle=$("$scratch/python/bin/python" -m certifi)
  curl --fail --location --retry 3 --connect-timeout 15 --max-time 180 --cacert "$ca_bundle" \
    --output "$archive" https://files.grouplens.org/datasets/movielens/ml-10m.zip
fi
"$scratch/python/bin/python" script/export_catalog.py "$archive" "$archive" "$output"

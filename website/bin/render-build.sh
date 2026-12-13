#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

bundle install
mkdir -p storage
g++ -std=c++17 -O3 script/recommend.cpp -o storage/recommend

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
case "$(uname -m)" in
  x86_64|aarch64) platform="$(uname -m)-unknown-linux-gnu" ;;
  *) printf 'Unsupported architecture for the catalog build.\n' >&2; exit 1 ;;
esac
release=https://github.com/astral-sh/uv/releases/download/0.9.18
package="uv-$platform.tar.gz"
curl --fail --location --retry 3 "$release/$package" -o "$scratch/$package"
curl --fail --location --retry 3 "$release/$package.sha256" -o "$scratch/$package.sha256"
(cd "$scratch" && sha256sum -c "$package.sha256")
tar -xzf "$scratch/$package" -C "$scratch"
uv_bin="$scratch/uv-$platform/uv"

archive="$scratch/ml-10m.zip"
# Render exports Python settings that conflict with uv's managed interpreter.
python_env=(env -i PATH=/usr/bin:/bin HOME="$scratch" "$uv_bin" --no-config run --no-project --managed-python --python 3.12
  --with numpy==2.2.6 --with scipy==1.15.3 --with certifi)
ca_bundle=$("${python_env[@]}" python -m certifi)
curl --fail --location --retry 3 --connect-timeout 15 --max-time 180 \
  --cacert "$ca_bundle" https://files.grouplens.org/datasets/movielens/ml-10m.zip -o "$archive"

"${python_env[@]}" script/export_catalog.py "$archive" "$archive" storage/catalog.json

#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

bundle install

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
if command -v uv >/dev/null 2>&1; then
  uv_bin=$(command -v uv)
else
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
fi

archive="$scratch/ml-10m.zip"
python_env=("$uv_bin" run --no-project --python 3.12
  --with numpy==2.2.6 --with pandas==2.3.3 --with scipy==1.15.3 --with certifi)
ca_bundle=$("${python_env[@]}" python -m certifi)
curl --fail --location --retry 3 --connect-timeout 15 --max-time 180 \
  --cacert "$ca_bundle" https://files.grouplens.org/datasets/movielens/ml-10m.zip -o "$archive"

"${python_env[@]}" script/export_catalog.py "$archive" "$archive" storage/catalog.json

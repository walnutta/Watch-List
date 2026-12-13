"""Package the notebook training matrix and validated Hadoop rows for Rails."""
import argparse
import hashlib
import io
import json
from pathlib import Path
from zipfile import ZipFile

import numpy as np
from scipy.sparse import csr_matrix


def training(path, test_path=None):
    if path.suffix != ".zip":
        return np.loadtxt(path, dtype=np.float32).T
    with ZipFile(path) as z, z.open("ml-10M100K/ratings.dat") as source:
        data = np.loadtxt((line.replace(b"::", b" ") for line in source),
                          usecols=(0, 1, 2), dtype=np.float32)
    order = np.random.RandomState(42).permutation(len(data))
    cut = (len(data) + 4) // 5
    if test_path:
        np.savetxt(test_path, data[order[:cut]], fmt="%d %d %.1f")
    return data[order[cut:]].T


def indexed(values):
    ids = values.astype(np.int32)
    keys = np.unique(ids)
    index = np.full(keys.max() + 1, -1, dtype=np.int32)
    index[keys] = np.arange(len(keys))
    return keys, index[ids]


def export(args):
    with ZipFile(args.movies) as archive, archive.open("ml-10M100K/movies.dat") as source:
        metadata = {}
        for line in io.TextIOWrapper(source, encoding="utf8", errors="replace"):
            key, title, genres = line.strip().split("::")
            metadata[int(key)] = dict(id=int(key), title=title, genres=genres.split("|"))
    u, m, stars = training(args.training, args.test_output)
    users, rows = indexed(u)
    movies, cols = indexed(m)
    matrix = csr_matrix((stars, (cols, rows)), shape=(len(movies), len(users)))
    if matrix.nnz != 8000043 or not set(movies) <= metadata.keys():
        raise ValueError("Expected the MovieLens 10M notebook split")
    counts = dict(zip(movies, np.diff(matrix.indptr)))
    ordered = sorted(metadata, key=lambda i: (-int(counts.get(i, 0)), i))
    out = args.output
    out.parent.mkdir(parents=True, exist_ok=True)
    temp = out.with_suffix(".part")
    with temp.open("wb") as f, np.load(args.results / "top30.npz") as archive:
        digest = hashlib.sha256(np.column_stack((u,m,stars)).tobytes()).hexdigest()
        if archive["digest"].item() != digest:
            raise ValueError("Training ratings differ from the Hadoop input")
        f.write(b"TOP30v01")
        for array in ([len(users), len(movies), matrix.nnz], users, movies, matrix.indptr,
                      matrix.indices * 16 + (matrix.data * 2).astype(np.int32)):
            np.asarray(array, dtype="<i4").tofile(f)
        for mode, keys in (("items", movies), ("users", users)):
            if not np.array_equal(keys, archive[mode]):
                raise ValueError(f"Hadoop {mode} IDs differ from the training split")
            indices = np.searchsorted(keys, archive[mode+"_neighbors"])
            indices.astype("<i4").tofile(f)
            archive[mode+"_weights"].astype("<f8").tofile(f)
    temp.replace(out.with_suffix(".bin"))
    out.write_text(json.dumps(dict(movies=[metadata[i] for i in ordered],
                                   full_model=True, hadoop_top30=True, users=len(users), items=len(movies))))
    print(len(users), len(movies), matrix.nnz)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for name in ("training", "movies", "output"):
        parser.add_argument(name, type=Path)
    parser.add_argument("--results", type=Path, default=Path(__file__).resolve().parents[1] / "db")
    parser.add_argument("--test-output", type=Path, help="Export held-out rows when using the ZIP")
    export(parser.parse_args())
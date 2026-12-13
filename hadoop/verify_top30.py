"""Validate Hadoop rows, compare reference rows to SciPy and package for Rails."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import numpy as np
from scipy.sparse import csr_matrix

root = Path(__file__).resolve().parents[1]
results = root / "results"
target = root / "website/db"


def verify(mode, keys, matrix):
    size = len(keys)
    neighbors = np.empty((size, 30), dtype=np.int32)
    scores = np.empty((size, 30), dtype=np.float64)
    seen = set()
    with gzip.open(results / f"hadoop-{mode}-top30.tsv.gz", "rt") as rows:
        for line in rows:
            key, count, *pairs = line.split()
            key = int(key)
            assert int(count) == size - 1 and len(pairs) == 30 and key not in seen
            seen.add(key)
            idx = np.searchsorted(keys, key)
            assert keys[idx] == key
            ids, weights = zip(*(pair.split(":") for pair in pairs))
            neighbors[idx] = ids
            scores[idx] = weights
            assert len(set(ids)) == 30 and str(key) not in ids
    assert len(seen) == size and np.isin(neighbors, keys).all()
    assert ((scores>=0) & (scores<=1+1e-12)).all()
    assert (np.diff(scores,axis=1)<=0).all()
    # Compare full rows, including neighbors that did not make the saved cut.
    sample = np.random.default_rng(42).choice(size, 64, replace=False)
    norms = np.sqrt(matrix.multiply(matrix).sum(axis=1).A1)
    cosine = (matrix[sample] @ matrix.T).toarray() / (norms[sample,None] * norms)
    cosine[np.arange(len(sample)), sample] = -1
    order = np.argsort(-cosine, axis=1, kind="stable")[:, :30]
    assert np.array_equal(keys[order], neighbors[sample])
    difference = np.abs(np.take_along_axis(cosine, order, 1) - scores[sample]).max()
    assert difference < 1e-12
    summary = dict(entities=size, pairs=size*(size-1)//2, checked_rows=len(sample),
                   max_error=float(difference), positive_neighbors=int((scores>0).sum()))
    print(mode, summary)
    return summary, neighbors, scores


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("training", type=Path)
    args = parser.parse_args()
    values = np.loadtxt(args.training, dtype=np.float32)
    assert values.shape == (8000043,3)
    users, u = np.unique(values[:,0].astype(np.int32), return_inverse=True)
    movies, m = np.unique(values[:,1].astype(np.int32), return_inverse=True)
    a = csr_matrix((values[:,2].astype(float), (u,m)))
    assert a.nnz == len(values)
    arrays = {"digest": hashlib.sha256(values.tobytes()).hexdigest()}
    summary = {}
    for mode, keys, matrix in (("items", movies, a.T.tocsr()), ("users", users, a)):
        summary[mode], ids, weights = verify(mode, keys, matrix)
        arrays[mode] = keys
        arrays[mode+"_neighbors"] = ids
        arrays[mode+"_weights"] = weights
    np.savez_compressed(target / "top30.npz", **arrays)
    (results / "hadoop-all-pairs.json").write_text(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()

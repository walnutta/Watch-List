"""Export the Rails catalog from the notebook's training split and MovieLens 10M."""

import argparse
import base64
import gzip
import io
import json
from pathlib import Path
from zipfile import ZipFile

import numpy as np
import pandas as pd
from scipy.sparse import csr_matrix


def read_movies(path):
    if path.suffix == ".zip":
        with ZipFile(path) as archive, archive.open("ml-10M100K/movies.dat") as movies:
            return parse_movies(io.TextIOWrapper(movies, encoding="utf-8", errors="replace"))
    with path.open(encoding="utf-8", errors="replace") as movies:
        return parse_movies(movies)


def parse_movies(lines):
    movies = {}
    for line in lines:
        movie_id, title, genres = line.rstrip("\r\n").split("::")
        movies[int(movie_id)] = (title, genres.split("|"))
    return movies


def read_training(path):
    types = {"user": "int32", "movie": "int32", "rating": "float32"}
    if path.suffix != ".zip":
        return pd.read_csv(path, sep="\t", names=list(types), dtype=types)

    # Match the notebook's rating-level 80/20 split without writing a training TSV.
    names = ["user", "separator1", "movie", "separator2", "rating", "separator3", "timestamp"]
    with ZipFile(path) as archive, archive.open("ml-10M100K/ratings.dat") as source:
        ratings = pd.read_csv(source, sep=":", names=names, usecols=list(types), dtype=types)
    order = np.random.RandomState(42).permutation(len(ratings))
    test_count = (len(ratings) + 4) // 5
    return ratings.iloc[order[test_count:]]


def export(training_path, movies_path):
    metadata = read_movies(movies_path)
    training = read_training(training_path)
    counts = training["movie"].value_counts().rename_axis("movie").reset_index(name="count")
    counts = counts.loc[counts["movie"].isin(metadata)]
    ranked_ids = counts.sort_values(["count", "movie"], ascending=[False, True])["movie"]
    movie_ids = pd.Index(ranked_ids.head(500))
    rows = training.loc[training["movie"].isin(movie_ids)]
    del training
    user_ids = pd.Index(rows["user"].unique())
    matrix = csr_matrix(
        (rows["rating"].to_numpy(),
         (user_ids.get_indexer(rows["user"]), movie_ids.get_indexer(rows["movie"]))),
        shape=(len(user_ids), len(movie_ids)),
    )
    vectors = matrix.T.tocsr()
    lengths = np.sqrt(np.asarray(vectors.multiply(vectors).sum(axis=1)).ravel())
    normalized = vectors.multiply((1 / lengths)[:, None]).tocsr()
    cosine = (normalized @ normalized.T).toarray()
    np.fill_diagonal(cosine, 0)
    movies = []
    for row, movie_id in enumerate(movie_ids):
        title, genres = metadata[movie_id]
        indices = np.argsort(-cosine[row], kind="stable")[:32]
        movies.append({
            "id": int(movie_id),
            "title": title,
            "genres": genres,
            "related": [
                {"id": int(movie_ids[index]), "score": round(float(cosine[row, index]), 4)}
                for index in indices if cosine[row, index] > 0
            ],
        })
    remaining_ids = list(ranked_ids.iloc[500:]) + sorted(metadata.keys() - set(ranked_ids))
    for movie_id in remaining_ids:
        title, genres = metadata[movie_id]
        movies.append({"id": int(movie_id), "title": title, "genres": genres})
    rating_counts = matrix.getnnz(axis=1)
    eligible = np.flatnonzero((rating_counts >= 50) & (rating_counts <= 200))
    references = np.random.default_rng(42).choice(eligible, size=min(60, len(eligible)), replace=False)
    profiles = []
    for index, row in enumerate(references, 1):
        ratings = matrix.getrow(row)
        profiles.append({
            "label": f"MovieLens viewer {index:02d}",
            "ratings": [[int(movie_ids[col]), float(stars)] for col, stars in zip(ratings.indices, ratings.data)],
        })
    return {"movies": movies, "profiles": profiles}


if __name__ == "__main__":
    arguments = argparse.ArgumentParser(description=__doc__)
    arguments.add_argument("training", type=Path)
    arguments.add_argument("movies", type=Path)
    arguments.add_argument("output", type=Path)
    arguments.add_argument("--render-secret", type=Path, help="Also write a compressed plaintext Render Secret File.")
    options = arguments.parse_args()
    catalog = export(options.training, options.movies)
    payload = json.dumps(catalog, separators=(",", ":")).encode("utf-8")
    options.output.parent.mkdir(parents=True, exist_ok=True)
    partial = options.output.with_suffix(".json.part")
    partial.write_bytes(payload)
    partial.replace(options.output)
    if options.render_secret:
        encoded = base64.b64encode(gzip.compress(payload, mtime=0))
        options.render_secret.parent.mkdir(parents=True, exist_ok=True)
        options.render_secret.write_bytes(encoded)
        print(f"Wrote Render Secret File ({len(encoded):,} bytes) to {options.render_secret}.")
    print(f"Wrote {len(catalog['movies'])} movies and {len(catalog['profiles'])} reference viewers.")

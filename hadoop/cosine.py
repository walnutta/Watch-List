"""Hadoop Streaming stages for MovieLens user and item cosine similarity."""

import argparse
from itertools import groupby
from math import sqrt
from pathlib import Path
import sys


def ratings(lines, mode):
    for line in lines:
        user, movie, rating = line.rstrip("\n").split("\t")
        scaled = 2 * float(rating)
        if not scaled.is_integer() or not 1 <= scaled <= 10:
            raise ValueError(f"Expected a MovieLens half-star rating, got {rating!r}")
        entity, coordinate = (user, movie) if mode == "users" else (movie, user)
        yield int(entity), int(coordinate), int(scaled)


def groups(lines):
    rows = (line.rstrip("\n").split("\t", 1) for line in lines)
    for key, rows_with_key in groupby(rows, key=lambda row: row[0]):
        yield key, (value for _, value in rows_with_key)


def map_norms(lines, mode):
    for entity, _, rating in ratings(lines, mode):
        yield f"{entity}\t{rating * rating}"


def sum_norms(lines):
    for entity, values in groups(lines):
        yield f"{entity}\t{sum(map(int, values))}"


def map_coordinates(lines, mode):
    for entity, coordinate, rating in ratings(lines, mode):
        yield f"{coordinate}\t{entity}\t{rating}"


def reduce_coordinates(lines, focal_ids):
    for _, values in groups(lines):
        vector = [tuple(map(int, value.split("\t"))) for value in values]
        for entity, rating in vector:
            if entity not in focal_ids:
                continue
            for other, other_rating in vector:
                if entity == other or (other in focal_ids and other < entity):
                    continue
                first, second = sorted((entity, other))
                yield f"{first}:{second}\t{rating * other_rating}\t1"


def pair_totals(lines):
    for pair, values in groups(lines):
        dot_product = shared = 0
        for value in values:
            dot, count = map(int, value.split("\t"))
            dot_product += dot
            shared += count
        yield pair, dot_product, shared


def combine_pairs(lines):
    for pair, dot, shared in pair_totals(lines):
        yield f"{pair}\t{dot}\t{shared}"


def score_pairs(lines, norms):
    for pair, dot, shared in pair_totals(lines):
        first, second = map(int, pair.split(":"))
        cosine = dot / sqrt(norms[first] * norms[second])
        yield f"{first}\t{second}\t{cosine:.12g}\t{shared}"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage", choices=(
        "map-norms", "sum-norms", "map-coordinates", "reduce-coordinates",
        "combine-pairs", "score-pairs",
    ))
    parser.add_argument("argument", nargs="?")
    args = parser.parse_args()
    lines = sys.stdin
    if args.stage in ("map-norms", "map-coordinates"):
        if args.argument not in ("users", "items"):
            parser.error("the mapper requires users or items")
        mapper = map_norms if args.stage == "map-norms" else map_coordinates
        output = mapper(lines, args.argument)
    elif args.stage == "sum-norms":
        output = sum_norms(lines)
    elif args.stage == "reduce-coordinates":
        focal_ids = set(map(int, Path(args.argument).read_text().split()))
        if not focal_ids:
            parser.error("the focal ID file is empty")
        output = reduce_coordinates(lines, focal_ids)
    elif args.stage == "combine-pairs":
        output = combine_pairs(lines)
    else:
        with Path(args.argument).open() as norms_file:
            norms = dict(tuple(map(int, line.split())) for line in norms_file)
        output = score_pairs(lines, norms)

    for row in output:
        print(row)


if __name__ == "__main__":
    main()

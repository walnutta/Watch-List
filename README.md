# MovieLens 10M recommendations

Run `eda.ipynb` on the Colab kernel through **Compare prediction accuracy**. The notebook fits both models using the same 80/20 split and writes MAE and RMSE to `results/accuracy.csv`. The saved CSV records the 2,000-rating evaluation with up to 30 neighbors per model.

The watchList Rails website includes Google sign-in, rated movies, and item- and user-based recommendations. Choose [localhost with SQLite](website/README.md#run-locally) or [Render Free with PostgreSQL](website/README.md#deploy-on-render). The [website guide](website/README.md) also explains how to load the trained MovieLens catalog.

## Full Hadoop analysis and website model

The website and the full test-set evaluation use the same scorer and Hadoop neighborhoods. Each Hadoop Streaming job runs in local mode with a map-only C++17 mapper. A query block contains at most 1,024 rows. The mapper indexes the training file by row and coordinate, accumulates dot products through shared coordinates and computes cosine against every other training ID. Zero overlap gives zero similarity. A bounded heap retains 30 neighbors per row, breaking ties by ascending ID. Each unordered pair is visited in both directions. No full dense matrix is written.

The jobs cover 69,878 users and 10,653 movies with training ratings. The compressed output records the row ID, number of comparisons and 30 tab-separated neighborID:cosine fields. The verifier checks all rows and compares 64 complete rows per mode to independently computed SciPy results. It packages the rankings and a digest of the training data for the site. The exporter checks the digest before joining them.

To reproduce, run the notebook through **Export inputs for Hadoop**. From the project root on Linux use Hadoop Streaming with `mapred`, g++ with OpenMP, Python, NumPy and SciPy. Set `ZIP` to the MovieLens 10M ZIP path. Use a fresh working directory without spaces, on the same host as the training file.

```bash
bash hadoop/all_pairs.sh exports/training.tsv "$(mktemp -d)"
python hadoop/verify_top30.py exports/training.tsv
mkdir -p website/storage website/tmp
g++ -std=c++17 -O3 website/script/recommend.cpp -o website/storage/recommend
python website/script/export_catalog.py "$ZIP" "$ZIP" website/storage/catalog.json --test-output website/tmp/test-ratings.tsv
website/storage/recommend website/storage/catalog.bin --evaluate <website/tmp/test-ratings.tsv >results/hadoop-accuracy.csv
```

The fixed-list models predict using positive similarities and available ratings within each top 30. For fair coverage, both use the training mean when no vote is possible in evaluation. The evaluator rejects any test pair present in training. See `results/hadoop-accuracy.csv` for all 2,000,011 held-out ratings. The earlier notebook experiment in `accuracy.csv` selects neighbors separately per prediction on a 2,000-rating sample. The scores from these protocols are not directly comparable.

## Original Hadoop Streaming validation

Run **Export inputs for Hadoop** in the notebook to create the input files. Download them from the runtime's `exports` folder if you are running Hadoop on another machine.

The job uses a headerless, tab-separated training file with columns `userId`, `movieId`, and `rating`. The focal files list one user or movie ID per line. The notebook exports 10 focal IDs per mode. Each run computes positive cosine similarities between each focal ID and every entity that shares at least one rating coordinate with it.

With Hadoop and Python 3 available on your Linux client and worker nodes, upload the training file to HDFS and launch both modes. Choose a fresh output path for each run.

```bash
hadoop fs -mkdir -p movielens-input
hadoop fs -put exports/training.tsv movielens-input/

bash hadoop/run.sh users movielens-input/training.tsv movielens-users exports/focal-users.txt
bash hadoop/run.sh items movielens-input/training.tsv movielens-items exports/focal-items.txt

hadoop fs -cat 'movielens-items/similarities/part-*' | head
```

The output columns are `entity_a`, `entity_b`, `cosine`, and `shared_coordinates`. The norm job uses all of an entity's training ratings. The coordinate job groups by movie for user similarities and by user for item similarities. The final job adds each pair's dot-product contributions and divides by the two full norms. Set `REDUCERS` to change the number of reducers.

The local-mode run on all 8,000,043 training ratings produced `results/hadoop-users-similarities.tsv.gz` and `results/hadoop-items-similarities.tsv.gz`. The pair counts and maximum difference from a direct sparse-matrix calculation are in `results/hadoop-validation.csv`.

Dataset and license information are available from [GroupLens](https://grouplens.org/datasets/movielens/10m/). The Streaming command format follows [Apache Hadoop's documentation](https://hadoop.apache.org/docs/stable/hadoop-streaming/HadoopStreaming.html).

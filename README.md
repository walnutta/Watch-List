# MovieLens 10M recommendations

Run `eda.ipynb` on the Colab kernel through **Compare prediction accuracy**. The notebook fits both models using the same 80/20 split and writes MAE and RMSE to `results/accuracy.csv`. The saved CSV records the 2,000-rating evaluation with up to 30 neighbors per model.

The Afterframe Rails website includes Google sign-in, rated movies, and item- and user-based recommendations. Choose [localhost with SQLite](website/README.md#run-locally) or [Render Free with PostgreSQL](website/README.md#deploy-on-render). The [website guide](website/README.md) also explains how to load the trained MovieLens catalog.

## Hadoop Streaming

Run **Export inputs for Hadoop** in the notebook to create the input files. Download them from the runtime?s `exports` folder if you are running Hadoop on another machine.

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

# Afterframe

Afterframe is the Rails interface for the CSE 482 MovieLens project. Its signed-out page shows three popular films. Once signed in, a user can browse and rate movies, see saved ratings, get item-based picks, and browse movies and anonymized profiles with similar ratings.

## Run locally

Use Ruby 3.4 and Bundler. The app uses SQLite locally and on the single-instance AWS deployment. PostgreSQL can be configured with `DATABASE_URL`.

```bash
bundle install
bundle exec ruby bin/rails db:prepare
bundle exec ruby bin/rails server
```

Open `http://localhost:3000`. The signed-out page works before you configure Google. Create a Google OAuth **Web application** client and register `http://localhost:3000/auth/google_oauth2/callback` as an authorized redirect URI. Set `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` in the server environment. Restart Rails and use the same hostname as the redirect URI.

## Load the MovieLens catalog

Run **Export inputs for Hadoop** in the project notebook to produce `training.tsv`. With NumPy, pandas, and SciPy installed in a Python environment, run the exporter from this directory. The second argument accepts GroupLens's original ZIP or `movies.dat`.

```bash
python script/export_catalog.py ../exports/training.tsv /path/to/ml-10m.zip storage/catalog.json
```

Restart Rails after generating the catalog. The trained catalog ranks 500 titles from the notebook’s training split and includes 60 anonymized reference profiles for user matches. The starter catalog provides title browsing and rating forms while you prepare the trained data. Keep MovieLens source data, reference profiles, and the generated catalog outside public version control.

## Deploy to AWS

Follow the [AWS deployment guide](../deploy/aws/README.md) to run Rails, HTTPS, and Google OAuth on one EC2 instance. GitHub stores the source.

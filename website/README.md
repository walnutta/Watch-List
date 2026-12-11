# watchList

watchList is the Rails interface for the CSE 482 MovieLens project. After signing in, you can browse and rate movies, see your saved ratings, and get item-based and similar-viewer recommendations.

The application database stores Google account identifiers, display names, and ratings entered in watchList. The MovieLens catalog is a server-side file. It contains 10,681 browsable and rateable titles. The recommender uses its 500 most-rated training titles and 60 anonymized reference viewers.

Popular titles include verified movie posters from TMDB. For poster lookup across the catalog, set `TMDB_READ_TOKEN` to a TMDB API Read Access Token in your local environment or in **Render → Environment**. Search matches the movie title and release year. A movie with no verified poster has an empty poster frame and its title. [TMDB API and attribution](https://developer.themoviedb.org/docs/faq)

## Run locally

Install Git, Ruby 3.4, and Bundler. On Windows, you can use RubyInstaller with DevKit and PowerShell, or use Ruby in WSL. The local app uses SQLite and needs no hosting account.

```bash
git clone https://github.com/walnutta/Watch-List.git
cd Watch-List/website
bundle install
bundle exec ruby bin/rails db:prepare
bundle exec ruby bin/rails server -b 127.0.0.1
```

Open `http://localhost:3000` to preview the signed-out page. To enable sign-in, create a Google OAuth **Web application** client and register `http://localhost:3000/auth/google_oauth2/callback` under **Authorized redirect URIs**. Leave **Authorized JavaScript origins** blank. Use credentials from a Google OAuth client you control.

Stop Rails with **Ctrl+C**, then set the credentials in the terminal you use to start Rails.

PowerShell:

```powershell
$env:GOOGLE_CLIENT_ID = 'your-client-id'
$env:GOOGLE_CLIENT_SECRET = 'your-client-secret'
bundle exec ruby bin/rails server -b 127.0.0.1
```

Bash or Zsh:

```bash
export GOOGLE_CLIENT_ID='your-client-id'
export GOOGLE_CLIENT_SECRET='your-client-secret'
bundle exec ruby bin/rails server -b 127.0.0.1
```

Visit `http://localhost:3000` again and click **Sign in with Google**. Enter the credentials only in your local environment. If you use the same OAuth client for Render, register both callback URLs on that client.

## Load the MovieLens catalog

For local development, download the [MovieLens 10M ZIP](https://grouplens.org/datasets/movielens/10m/). With NumPy, pandas, and SciPy available, run the exporter from this directory. Pass the ZIP twice to rebuild the notebook's 80/20 training split automatically, or pass the notebook's `training.tsv` as the first argument.

```bash
python script/export_catalog.py /path/to/ml-10m.zip /path/to/ml-10m.zip storage/catalog.json
```

Restart Rails after generating the catalog. Local runs without the generated file use eight sample titles. Keep the archive and generated catalog outside public version control.

## Deploy on Render

1. In the [Render dashboard](https://dashboard.render.com/), use **New → Blueprint** and connect `walnutta/Watch-List`. Choose **Free** for the Rails web service and PostgreSQL database. The repository's `render.yaml` configures both. After the first deploy, copy the web service's HTTPS `onrender.com` URL.
2. In the [Google Auth Platform](https://console.cloud.google.com/auth/overview), set up the app's branding and audience. For a class demo, use **External** with testing settings and add accounts that need access as test users.
3. Under **Clients**, create an OAuth client of type **Web application**. Add your exact Render URL plus `/auth/google_oauth2/callback` under **Authorized redirect URIs**. For example, `https://afterframe-example.onrender.com/auth/google_oauth2/callback`.
4. On the Render web service, open **Environment**. Add `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` from that Google client, then save and redeploy. The app uses Render's generated URL automatically. Set `APP_ORIGIN` only if you are switching to a custom HTTPS origin.
5. Open the app, click **Sign in with Google**, pick an account, and check that you land back on watchList. **Sign out** ends your watchList session. Your browser stays signed in to Google.

The Render blueprint generates the full catalog from the MovieLens 10M archive and the notebook's reproducible training split. If Blueprint auto-sync is off, set the web service's **Build Command** to `bash bin/render-build.sh` and select **Manual Deploy → Deploy latest commit**. The build uses an isolated Python environment through uv. Rails startup only reads the finished catalog.

Alternatively, keep **Build Command** set to `bundle install` and provide a compressed catalog as a Render Secret File:

```bash
python script/export_catalog.py /path/to/ml-10m.zip /path/to/ml-10m.zip storage/catalog.json --render-secret storage/catalog.json.gz.b64
```

In the Render web service, go to **Environment → Secret Files → Add Secret File**, name it `catalog.json.gz.b64`, and paste the contents of the generated file. Save and redeploy. Rails finds the file under `/etc/secrets` automatically. Keep the catalog and Google credentials out of Git.

For either setup, use **Start Command** `bundle exec ruby bin/rails db:prepare && bundle exec puma -b "tcp://0.0.0.0:$PORT"`. The catalog page labels the sample catalog when the full file is missing.

The Free web service can idle between visits, and the Free PostgreSQL database expires after 30 days. [Render free tiers](https://render.com/docs/free) · [Google OAuth clients](https://developers.google.com/identity/protocols/oauth2/web-server)

# Afterframe

Afterframe is the Rails interface for the CSE 482 MovieLens project. Its signed-out page shows three popular films. Once signed in, a user can browse and rate movies, see saved ratings, get item-based picks, and browse movies and anonymized profiles with similar ratings.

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

Run **Export inputs for Hadoop** in the project notebook to produce `training.tsv`. With NumPy, pandas, and SciPy installed in a Python environment, run the exporter from this directory. The second argument accepts GroupLens's original ZIP or `movies.dat`.

```bash
python script/export_catalog.py ../exports/training.tsv /path/to/ml-10m.zip storage/catalog.json
```

Restart Rails after generating the catalog. The trained catalog ranks 500 titles from the notebook’s training split and includes 60 anonymized reference profiles for user matches. The starter catalog provides title browsing and rating forms while you prepare the trained data. Keep MovieLens source data, reference profiles, and the generated catalog outside public version control.

## Deploy on Render

1. In the [Render dashboard](https://dashboard.render.com/), use **New → Blueprint** and connect `walnutta/Watch-List`. Choose **Free** for the Rails web service and PostgreSQL database. The repository's `render.yaml` configures both. After the first deploy, copy the web service's HTTPS `onrender.com` URL.
2. In the [Google Auth Platform](https://console.cloud.google.com/auth/overview), set up the app's branding and audience. For a class demo, use **External** with testing settings and add accounts that need access as test users.
3. Under **Clients**, create an OAuth client of type **Web application**. Add your exact Render URL plus `/auth/google_oauth2/callback` under **Authorized redirect URIs**. For example, `https://afterframe-example.onrender.com/auth/google_oauth2/callback`.
4. On the Render web service, open **Environment**. Add `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` from that Google client, then save and redeploy. The app uses Render's generated URL automatically. Set `APP_ORIGIN` only if you are switching to a custom HTTPS origin.
5. Open the app, click **Sign in with Google**, pick an account, and check that you land back on Afterframe. **Sign out** ends your Afterframe session. Your browser stays signed in to Google.

To enable trained recommendations, upload the generated catalog in **Environment → Secret Files** with the filename `catalog.json` and redeploy. The blueprint already points Rails to that file. Keep Google credentials and the catalog out of Git.

The Free web service can idle between visits, and the Free PostgreSQL database expires after 30 days. [Render free tiers](https://render.com/docs/free) · [Google OAuth clients](https://developers.google.com/identity/protocols/oauth2/web-server)

#!/usr/bin/env bash
set -euo pipefail
umask 077

root=/opt/afterframe
source "$root/config.env"
export AWS_DEFAULT_REGION
install -d -m 0700 -o 10001 -g 10001 "$root/storage"

google_id=$(aws ssm get-parameter --name "$PARAMETER_PREFIX/google-client-id" --with-decryption --query Parameter.Value --output text)
google_secret=$(aws ssm get-parameter --name "$PARAMETER_PREFIX/google-client-secret" --with-decryption --query Parameter.Value --output text)
[[ $google_id =~ ^[a-zA-Z0-9._-]+$ && $google_secret =~ ^[a-zA-Z0-9._-]+$ ]]

if [[ ! -s $root/session-key ]]; then
  openssl rand -hex 64 > "$root/session-key"
fi

if [[ -n $CATALOG_BUCKET ]]; then
  aws s3 cp "s3://$CATALOG_BUCKET/$CATALOG_KEY" "$root/storage/catalog.json" --only-show-errors
  chown 10001:10001 "$root/storage/catalog.json"
  chmod 0600 "$root/storage/catalog.json"
fi

printf 'APP_ORIGIN=https://%s\nSQLITE_DATABASE_PATH=/app/storage/production.sqlite3\nGOOGLE_CLIENT_ID=%s\nGOOGLE_CLIENT_SECRET=%s\nSECRET_KEY_BASE=%s\n' \
  "$APP_HOST" "$google_id" "$google_secret" "$(< "$root/session-key")" > "$root/app.env"

docker build -t afterframe:local "$root/source/website"
docker network inspect afterframe >/dev/null 2>&1 || docker network create afterframe
if docker container inspect afterframe-app >/dev/null 2>&1; then
  docker rm -f afterframe-app
fi
docker run -d --name afterframe-app --network afterframe --restart unless-stopped \
  --env-file "$root/app.env" --mount "type=bind,src=$root/storage,dst=/app/storage" afterframe:local

printf '%s {\n  reverse_proxy afterframe-app:3000\n}\n' "$APP_HOST" > "$root/Caddyfile"
if docker container inspect afterframe-proxy >/dev/null 2>&1; then
  docker rm -f afterframe-proxy
fi
docker run -d --name afterframe-proxy --network afterframe --restart unless-stopped \
  -p 80:80 -p 443:443 -v afterframe-caddy-data:/data -v afterframe-caddy-config:/config \
  --mount "type=bind,src=$root/Caddyfile,dst=/etc/caddy/Caddyfile,readonly" caddy:2-alpine

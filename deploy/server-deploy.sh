#!/usr/bin/env bash
set -Eeuo pipefail

# Install a reviewed copy as /usr/local/sbin/diaetgurken-deploy (root-owned).
# The GitLab runner may invoke that installed copy without sudo arguments.
app_dir=/home/flo/diaetgurken-app
env_file="$app_dir/.env.demo"
compose_file="$app_dir/compose.demo.yml"
source_dir="$(pwd -P)"

if [[ "$(id -u)" -ne 0 || "$source_dir" == "$app_dir" ]]; then
    echo "Run via the GitLab deploy job from its checkout." >&2
    exit 1
fi

for path in "$env_file" "$compose_file" \
    "$source_dir/compose.demo.yml" \
    "$source_dir/deploy/ki-tunnel/Dockerfile" \
    "$source_dir/deploy/nginx.demo.conf" \
    "$source_dir/deploy/nginx.ki-proxy.conf" \
    "$source_dir/backend/Dockerfile" \
    "$source_dir/frontend/app/build/web/index.html"; do
    if [[ ! -f "$path" ]]; then
        echo "Missing required file: $path" >&2
        exit 1
    fi
done

backup_dir=/home/flo/diaetgurken-backups
install -d -o root -g root -m 0700 "$backup_dir"
backup_file="$(mktemp "$backup_dir/$(date -u +%Y%m%dT%H%M%SZ)-XXXXXX.dump")"

docker compose --env-file "$env_file" -f "$compose_file" \
    exec -T postgres sh -c \
    'PGPASSWORD="$POSTGRES_PASSWORD" pg_dump -U diaetgurken -d diaetgurken -Fc' \
    > "$backup_file"
if [[ ! -s "$backup_file" ]]; then
    echo "Database backup is empty; deployment stopped." >&2
    exit 1
fi
echo "Database backup created: $backup_file"

rsync -a --delete --chown=flo:flo \
    --exclude='.env*' --exclude='node_modules/' --exclude='secrets/' \
    "$source_dir/backend/" "$app_dir/backend/"
rsync -a --delete --chown=flo:flo \
    "$source_dir/frontend/app/build/web/" "$app_dir/frontend/app/build/web/"

install -d -o flo -g flo "$app_dir/deploy/ki-tunnel"
install -o flo -g flo -m 0644 "$source_dir/compose.demo.yml" "$compose_file"
install -o flo -g flo -m 0644 "$source_dir/deploy/ki-tunnel/Dockerfile" \
    "$app_dir/deploy/ki-tunnel/Dockerfile"
install -T -o flo -g flo -m 0644 "$source_dir/deploy/nginx.demo.conf" \
    "$app_dir/deploy/nginx.demo.conf"
proxy_conf="$app_dir/deploy/nginx.ki-proxy.conf"
if [[ -d "$proxy_conf" ]]; then
    # Docker creates a directory for a bind source that does not exist yet.
    # Keep its contents for inspection, then put the real file at this path.
    misplaced_dir="${proxy_conf}.directory-$(date -u +%Y%m%dT%H%M%SZ)-$$"
    mv -T -- "$proxy_conf" "$misplaced_dir"
    echo "Moved misplaced proxy directory to: $misplaced_dir"
fi
install -T -o flo -g flo -m 0644 "$source_dir/deploy/nginx.ki-proxy.conf" \
    "$proxy_conf"

cd "$app_dir"
docker compose --env-file "$env_file" -f "$compose_file" up -d --build
# The web Nginx resolves backend when it starts. Refresh that address after a
# backend container replacement, even when the web image/config is unchanged.
docker compose --env-file "$env_file" -f "$compose_file" \
    up -d --no-deps --force-recreate web

for attempt in $(seq 1 12); do
    if curl --fail --silent --show-error --max-time 10 \
        http://127.0.0.1:8080/api/health; then
        printf '\nDeployment healthy after attempt %s.\n' "$attempt"
        exit 0
    fi
    sleep 5
done

echo "Deployment did not become healthy. Backup: $backup_file" >&2
exit 1

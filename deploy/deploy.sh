#!/usr/bin/env bash
# Build Homebox from the current checkout and (re)start the local stack.
# Backs up deploy/data first; keeps the 5 most recent backups.
set -euo pipefail

cd "$(dirname "$0")"
repo_root="$(git rev-parse --show-toplevel)"

if [[ ! -f .env ]]; then
  echo "deploy/.env is missing (needs HBOX_AUTH_API_KEY_PEPPER at minimum)" >&2
  exit 1
fi

if [[ -n "$(git -C "$repo_root" status --porcelain)" ]]; then
  echo "warning: working tree has uncommitted changes; they will be included in the build" >&2
fi

export HBOX_BUILD_VERSION="$(git -C "$repo_root" describe --tags --always 2>/dev/null || echo local)"
export HBOX_BUILD_COMMIT="$(git -C "$repo_root" rev-parse --short HEAD)"
export HBOX_BUILD_TIME="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

# Build first so a broken build never takes the running instance down.
docker-compose build homebox

if [[ -d data ]]; then
  mkdir -p backups
  stamp="$(date +%Y-%m-%d-%H%M%S)"
  echo "backing up data -> backups/data-$stamp.tar.gz"
  tar -czf "backups/data-$stamp.tar.gz" data
  ls -1t backups/data-*.tar.gz | tail -n +6 | xargs -r rm --
fi

docker-compose up -d

echo "deployed $HBOX_BUILD_COMMIT ($(git -C "$repo_root" rev-parse --abbrev-ref HEAD))"
docker-compose ps

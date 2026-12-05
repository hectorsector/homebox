# AGENTS.md: local setup

This is a personal fork of Homebox that runs on this Mac. This file covers the fork itself: branches, deployment, and tooling quirks on this machine.
For the codebase's own conventions (structure, migrations, tests, docs), follow the maintainer's
guide in [`.github/AGENTS.md`](.github/AGENTS.md) and `.github/instructions/`.

This file only exists on the `local` branch. Never include it in an upstream PR.

## Repo and branches

- Remotes: `origin` = `hectorsector/homebox` (our fork, **public**); `upstream` = `sysadminsmedia/homebox`.
  Never push to `upstream`.
- `main` mirrors `upstream/main`, with no local commits. Fast-forward it only:
  `git fetch upstream && git checkout main && git merge --ff-only upstream/main && git push origin main`.
- `feat/*` each hold one tweak, kept so it can be offered upstream later. The existing ones are stacked
  (`multi-barcode-import` → `barcode-speech` → `upcitemdb-tokens` → `profit-margin-tile`).
  New work that might go upstream should branch from `main` and contain no `deploy/` or `AGENTS.md` changes.
- `local` = upstream + all tweaks + `deploy/` + this file. This is what's deployed. Merge or cherry-pick
  feature work into it, then deploy.
- Ask before force-pushing, rebasing a pushed branch, or opening PRs against upstream.

## Deployment

- Everything lives in `deploy/`: `docker-compose.yml` builds from this checkout, Caddy terminates TLS.
- Deploy with `./deploy/deploy.sh`. It builds first so a failed build never takes the site down,
  then tars `deploy/data` into `deploy/backups/` (keeps 5) and recreates the containers.
- The app is at `https://<mac>:7443` through Caddy, with self-signed certs in `deploy/certs`. Phones trust `/rootCA.pem`
  for the camera scanner. Plain HTTP on `127.0.0.1:7745`.
- Verify after deploying: `docker ps --filter name=homebox` shows healthy, and
  `curl -s http://127.0.0.1:7745/api/v1/status` reports the expected `build.commit`.
- `deploy/data` is the **live database** (SQLite, used daily). Back it up before anything that touches it, and
  never delete it. Watch for new migrations in `backend/internal/data/migrations` when merging upstream.
- Secrets: `deploy/.env` (API key pepper, barcode API tokens) and `deploy/certs/` are gitignored, as are
  `data/` and `backups/`. Never commit, print, or paste their contents; the fork is public.
  `deploy/` is also in `.dockerignore` so live data stays out of the build context.
- Rollback: check out the previous commit and run `./deploy/deploy.sh`, or restore a tarball from `deploy/backups/`.

## Tooling on this machine

- Docker runs in **colima**. Use `docker-compose` (standalone). `docker compose` is not installed.
  The `docker-buildx` plugin is installed and required, because the Dockerfile uses BuildKit cache mounts.
- `task`, `pnpm`, and `swag` are **not** on PATH, so the Taskfile commands in `.github/AGENTS.md` won't run as written:
  - Frontend tools: `cd frontend && ./node_modules/.bin/eslint …` / `./node_modules/.bin/nuxi typecheck`.
  - The frontend typecheck already has ~190 errors, all from existing code (192 as of Dec 2026). Check that the count doesn't
    increase and that none are in files you touched; don't try to fix them all.
  - Swagger/TS types: `swag` isn't installed, so update `frontend/lib/api/types/data-contracts.ts` by hand
    for small API changes, and regenerate properly (`go install github.com/swaggo/swag/cmd/swag@latest`)
    before any upstream PR.
- Backend tests: `cd backend && go test ./internal/data/repo/ -run <Name>`.

## Working style

- Docker builds take several minutes on a cold cache. Run them (and any long command) **in the background**,
  send output to a log file, and give the user a short status update instead of going quiet or blocking.
- Prefer short commands that print progress. Tell the user what's happening before and after long steps.
- Brief downtime during deploys is fine, but say when it starts and confirm health when it ends.

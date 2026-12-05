# Local deployment

This is how the `local` branch runs on this machine. It isn't part of upstream Homebox.

- `./deploy.sh` builds the image from the current checkout, backs up `data/`, and restarts the stack.
- The app runs at https://<this-mac>:7443 through Caddy. `127.0.0.1:7745` is direct and plain HTTP.
- `.env`, `certs/`, `data/` and `backups/` are gitignored.

## Branches

- `main` mirrors `upstream/main` (sysadminsmedia/homebox) and is the base for upstream PRs.
- `feat/*` are individual tweaks, kept so they can be offered upstream.
- `local` is upstream plus every tweak plus this folder. It's what gets deployed.

To pull in upstream changes:

    git fetch upstream
    git checkout main && git merge --ff-only upstream/main && git push origin main
    git checkout local && git rebase main      # or merge, if you prefer
    ./deploy/deploy.sh

# ddev-nights

DDEV add-on for Nights Drupal projects. It installs:

- **Hooks** (`config.nights.yaml`): on every start, it copies `settings.local.php`, the drush site alias and the VS Code workspace into place, then fills in the alias and workspace from `web_environment`. It also turns on Drupal development settings (Twig debug, no render cache). After `ddev import-db`, it runs the post-import steps: cache rebuild, enable stage_file_proxy, turn off maintenance mode, and print a login link.
- **Templates** (`nights/templates/`): `settings.local.php`, `settings.local.project.php`, `starterkit.site.yml` and `starterkit.code-workspace`.
- **Optional services** (opt-in for each project) with `ddev nights`: Redis, Solr, and a Browsersync setup tuned for Drupal.
- **Dependency**: [ddev-drupal-code-quality](https://github.com/UltraBob/ddev-drupal-code-quality).

## Requirements

- DDEV v1.24.3 or later.
- The project requires `drupal/stage_file_proxy` in Composer. The post-import hook enables it.
- This repo is private. Use one of these to install it:
  - a GitHub token that can read the repo, exported as `DDEV_GITHUB_TOKEN`
  - a local clone of the repo

## Install

```bash
export DDEV_GITHUB_TOKEN=github_pat_xxx   # put this in your shell profile
ddev add-on get <owner>/ddev-nights
# or from a local clone:
ddev add-on get /path/to/ddev-nights
```

Then add the variables the hooks need to `.ddev/config.yaml`:

```yaml
web_environment:
  - STAGE_FILE_PROXY_URL=https://example.com
  - DRUSH_REMOTE_ALIAS=live
  - REMOTE_HOST=1.2.3.4
  - REMOTE_ROOT=/path/to/webapp
  - REMOTE_USER=deploy
  - REMOTE_PORT=22
  - REMOTE_URI=example.com
  - LOCAL_ROOT=/absolute/path/to/project
```

Then run `ddev restart`.

If any of these variables is missing, `replace` puts an empty string where the value should go in the drush alias or the workspace. It doesn't show an error.

## Pull and push: `drush` provider

`providers/drush.yaml` copies the database and files between DDEV and the remote site. It uses the drush alias `@<project>.<DRUSH_REMOTE_ALIAS>`, which the start hooks create, and the `REMOTE_*` variables.

```bash
ddev auth ssh                 # needed first (the post-start hook already runs it)
ddev pull drush               # remote DB + files -> local
ddev pull drush --skip-files  # DB only (stage_file_proxy serves files anyway)
ddev push drush               # local DB + files -> REMOTE, then cim + cr there
```

- **`ddev pull drush`:** dumps the remote database to `${REMOTE_ROOT}/db/<project>.sql.gz`, so that folder must exist on the server. It then downloads the dump over scp and deletes it from the server.
- **Files:** pulling skips files that already exist locally. Pushing and pulling both skip generated folders (styles, css, js, php, translations, …).
- **`ddev push drush`** overwrites the remote database. Only use it on sites where that's intended.

## Optional services: `ddev nights`

Redis, Solr and Browsersync are **off** unless you turn them on in a project. Turning one on or off changes files in that project's `.ddev`. Commit those files so everyone working on the repo gets the same setup.

```bash
ddev nights                              # same as `ddev nights status`
ddev nights redis on|off                 # runs `ddev add-on get ddev/ddev-redis` / `ddev add-on remove redis`
ddev nights solr on|off                  # runs `ddev add-on get ddev/ddev-solr` / `ddev add-on remove solr`
ddev nights browsersync on [--autostart]|off
ddev restart
```

**Redis**: turning it off with `ddev add-on remove redis` also deletes `web/sites/default/settings.ddev.redis.php`, so Drupal stops trying to connect to Redis. Don't delete the Redis files by hand.

**Solr**: Nights uses [ddev/ddev-solr](https://github.com/ddev/ddev-solr), which runs Solr in Cloud mode and needs DDEV v1.25.5 or later. `ddev nights solr on` does three things:

- pins the Solr version to `solr:9` in `.ddev/.env.solr` (commit this file). It also adds the `scripting` module to `SOLR_MODULES`, because Search API Solr configsets use `solr.XSLTResponseWriter`, which Solr 9 moved into that module. To change either setting, edit that file and run `ddev nights solr on` again.
- installs the add-on.
- adds `.ddev/config.nights-solr.yaml`, which sets `SOLR_CONNECTOR=solr_cloud_basic_auth`, `SOLR_USERNAME=solr`, `SOLR_PASSWORD=SolrRocks` and `SOLR_VERSION=9` for the web container. These are read by `web/sites/default/settings.solr.php`, so DDEV connects to the Solr container while production keeps its own settings.

**If the project loads `.env` and lets it override existing variables** (for example `load.environment.php` with `bootEnv(..., TRUE)`), any `SOLR_*` lines in `.env` replace the values from `config.nights-solr.yaml`. In that case, put the Cloud values in the project's local `.env`, which is git-ignored, so production keeps its own:

```
SOLR_CONNECTOR=solr_cloud_basic_auth
SOLR_USERNAME=solr
SOLR_PASSWORD=SolrRocks
SOLR_VERSION=9
```

`SOLR_VERSION` is used by `settings.solr.php` to pin `solr_version` on the Search API server. If it isn't set, Search API Solr tries to detect the version from the collection. Before the collection exists, that fails, and the module builds the configset from Solr 8 templates. Solr 9 then refuses to create the core (`Caused by: solr.XSLTResponseWriter`).

Then, one time per project:

```bash
ddev drush en search_api_solr_admin -y
ddev solr-update-config --reindex   # upload configset + reindex (server ID defaults to solr)
```

Whenever you update `search_api_solr`, upload the configset again:

```bash
ddev solr-update-config               # Search API server "solr"
ddev solr-update-config solr --reindex
```

You don't need to download a zip or restart DDEV.

**Switching from `ddev/ddev-drupal-solr`.** When you change Solr's major version, the old index can't be reused, so delete its volume:

```bash
ddev nights solr off
rm -rf .ddev/solr                       # old standalone conf
ddev utility delete-volume solr
ddev nights solr on
ddev restart
```

Then follow the one-time steps above.

**Browsersync**: once it's on, start it with `ddev browsersync` and open `https://<project>.ddev.site:3443`. It watches CSS, JS and Twig files in custom themes and modules. To change what it watches, edit `.ddev/nights/browsersync/browser-sync.cjs` and delete the `#ddev-generated` line so the next install doesn't overwrite your changes. Don't install this together with `ddev/ddev-browsersync`. If that add-on is already in the project, remove it first: `ddev add-on remove ddev-browsersync`.

## Customizing per project

Every file this add-on installs begins with a `#ddev-generated` line. Files that `ddev nights` turns on (the browsersync and solr config files and the Dockerfile) are marked `#nights-managed` instead. `ddev nights … off` only deletes a file that still has that marker. Running `ddev add-on get` again overwrites those files. If you want to keep your own version of a file, delete that line from it. The add-on will then leave the file alone.

`settings.local.project.php` is not copied automatically. If a project needs it, copy it to `web/sites/default/`. `settings.local.php` includes it when it exists.

## Updating

Tag releases (`v1.0.0`, …). Projects can then pin a version:

```bash
ddev add-on get <owner>/ddev-nights --version v1.0.0
```

## GitHub workflows and Renovate (shared)

This repo also contains two reusable workflows and a Renovate preset. They are not installed by `ddev add-on get`. Each project references them from its own files.

**Deploy**: `.github/workflows/deploy.yml` in the project:

```yaml
name: Deploy
on:
  push:
    branches: [main]
  workflow_dispatch:
concurrency:
  group: deploy-production
  cancel-in-progress: false
jobs:
  deploy:
    uses: layalk/ddev-nights/.github/workflows/deploy.yml@v1.1.0
    secrets: inherit
```

The workflow needs these in the calling repo:

- secrets: `DEPLOY_HOST`, `DEPLOY_PATH`, `DEPLOY_SSH_KEY`
- variables: `DEPLOY_USER`, `DEPLOY_PORT`, `DEPLOY_PHP_BIN`

It deploys to the `production` environment by default. Pass inputs to change the environment or branch: `with: { environment: staging, branch: develop }`.

**Renovate**: `.github/workflows/renovate.yml` in the project:

```yaml
name: Renovate
on:
  schedule:
    - cron: "45 22 * * *"
  workflow_dispatch:
jobs:
  renovate:
    uses: layalk/ddev-nights/.github/workflows/renovate.yml@v1.1.0
    secrets: inherit
```

The workflow needs these in the calling repo:

- secret: `RENOVATE_APP_PRIVATE_KEY`
- variables: `RENOVATE_APP_CLIENT_ID`, `RENOVATE_GIT_AUTHOR`

The Renovate GitHub App must be installed on the project repo and on `ddev-nights`.

`renovate.json` in the project:

```json
{
  "$schema": "https://docs.renovatebot.com/renovate-schema.json",
  "extends": ["local>layalk/ddev-nights//renovate/drupal"]
}
```

Put rules that only apply to one project (for example `ignoreDeps`) in that project's `renovate.json`.

**One-time setup**: this repo is private, so other repos can't use its workflows until you allow it. Go to Settings → Actions → General → Access and choose **"Accessible from repositories owned by 'layalk'"**.

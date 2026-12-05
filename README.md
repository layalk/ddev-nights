# ddev-nights

DDEV add-on for Nights Drupal projects. It installs:

- **Hooks** (`config.nights.yaml`): on every start, it copies `settings.local.php`, the drush site alias and the VS Code workspace into place, then fills in the alias and workspace from `web_environment`. It also turns on Drupal development settings (Twig debug, no render cache). After `ddev import-db`, it runs the post-import steps: cache rebuild, enable stage_file_proxy, turn off maintenance mode, and print a login link.
- **Templates** (`nights/templates/`): `settings.local.php`, `settings.local.project.php`, `starterkit.site.yml` and `starterkit.code-workspace`.
- **Browsersync** (opt-in for each project): its own browser-sync setup tuned for Drupal, controlled by `ddev nights-browsersync`.
- **Dependencies**: [ddev-redis](https://github.com/ddev/ddev-redis), [ddev-drupal-solr](https://github.com/ddev/ddev-drupal-solr) and [ddev-drupal-code-quality](https://github.com/UltraBob/ddev-drupal-code-quality).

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

## Browsersync (opt-in)

Browsersync is **off** by default. Turning it on or off changes files in the project's `.ddev`. Commit those files so everyone working on the repo gets the same setting.

```bash
ddev nights-browsersync on              # adds the exposed port and installs browser-sync in the web image
ddev nights-browsersync on --autostart  # also starts it and opens it on every `ddev start`
ddev nights-browsersync off
ddev nights-browsersync status
ddev restart
```

When it's on, start it with `ddev browsersync` and open `https://<project>.ddev.site:3443`. It watches CSS, JS and Twig files in custom themes and modules. To change what it watches, edit `.ddev/nights/browsersync/browser-sync.cjs` and delete the `#ddev-generated` line so the next install doesn't overwrite your changes.

Don't install this together with `ddev/ddev-browsersync`. If that add-on is already in the project, remove it first: `ddev add-on remove ddev-browsersync`.

## Customizing per project

Every file this add-on installs begins with a `#ddev-generated` line. Running `ddev add-on get` again overwrites those files. If you want to keep your own version of a file, delete that line from it. The add-on will then leave the file alone.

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

# ddev-nights

DDEV add-on for Nights Drupal projects. It installs:

- **Hooks** (`config.nights.yaml`): on every start, it copies `settings.local.php`, the drush site alias, the VS Code workspace and `drush/drush.yml` into place, then fills in the alias and workspace from `web_environment` and writes `AGENTS.md` and `CLAUDE.md` (agent guidance). It also turns on Drupal development settings (Twig debug, no render cache). After `ddev import-db` (and `ddev pull`, which imports), it runs the post-import steps: cache rebuild, enable stage_file_proxy, turn off maintenance mode, and print a login link.
- **Templates** (`nights/templates/`): `settings.local.php`, `starterkit.site.yml`, `starterkit.code-workspace`, `drush.yml`, `AGENTS.md` and `CLAUDE.md`.
- **Optional services** (opt-in for each project) with `ddev nights`: Redis, Solr, and a Browsersync setup tuned for Drupal.
- **Code quality commands** that use Drupal core's own tools and rules on custom code: `ddev eslint`, `ddev stylelint`, `ddev prettier`, `ddev phpcs`, `ddev phpstan`. See [Linting](#code-quality-ddev-nights-drupal-code-quality).

## Requirements

- DDEV v1.24.3 or later.
- The project requires `drupal/stage_file_proxy` in Composer. The post-import hook enables it.

## Install

```bash
ddev add-on get layalk/ddev-nights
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

### Workspace color: `NIGHTS_COLOR`

The generated `.vscode/<project>.code-workspace` has a blue activity bar. To use the brand's color, add it to `web_environment` and restart:

```yaml
web_environment:
  - NIGHTS_COLOR=#148140
  - NIGHTS_COLOR_TEXT=#ffffff   # optional; default is white, or black on a light color
```

Use 3- or 6-digit hex colors. The file is rewritten on every start, so keep extra folders in your own copy.

### Sanitizing the local database: `NIGHTS_SANITIZE`

For sites with customer data (shops, member accounts), add `NIGHTS_SANITIZE=true` to `web_environment`. After every `ddev pull`, a post-pull hook then runs `drush sql:sanitize -y` and prints a fresh login link (sanitizing resets passwords, which voids the one printed during the import). A manual `ddev import-db` is never sanitized. Other sites keep the live data as is.

Drush's default sanitization only rewrites user emails and passwords (and truncates sessions). It does not clear Commerce orders and addresses, webform submissions, comment bodies, other field data, logs or files. `AGENTS.md` says which of the two states the project is in. Restart after changing the variable so it is updated.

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
- **Port knocking:** for a server that only opens SSH after a knock, add the ports to `web_environment` and install the `knock` client in the web container:

  ```yaml
  webimage_extra_packages: [knockd]
  web_environment:
    - REMOTE_KNOCK=6262,5120,7355
  ```

  Every `ddev pull`/`push` then knocks on `REMOTE_HOST` before connecting. The start hook also adds an SSH `ProxyCommand` (`nights/bin/ssh-knock`) to the remote drush alias, so any `ddev drush @<project>.<alias> …` (`ssh`, `rsync`, `sql:dump`…) knocks first. `ddev remote-ssh` knocks too.

## SSH to the remote site: `ddev remote-ssh`

Opens a shell on the server as `REMOTE_USER@REMOTE_HOST` (port `REMOTE_PORT`), in `REMOTE_ROOT`. It replaces `ddev drush @<project>.<alias> ssh` and doesn't need drush or the drush alias, so it keeps working after Drupal 12. It runs in the web container with the `ddev auth ssh` agent and knocks first when `REMOTE_KNOCK` is set.

```bash
ddev remote-ssh                           # login shell in REMOTE_ROOT
ddev remote-ssh 'vendor/bin/drush status' # one command in REMOTE_ROOT (one quoted argument keeps pipes and quotes)
ddev remote-ssh ls -la web/sites/default  # several arguments are quoted one by one
```

## Code quality: `ddev nights drupal-code-quality`

```bash
ddev nights drupal-code-quality           # show the plan, ask once, apply it
ddev nights drupal-code-quality --check   # only show the plan
ddev nights drupal-code-quality --yes     # apply without asking
```

It does four things:

- **Configs**: `.eslintrc.json`, `.eslintrc.passing.json`, `.stylelintrc.json` and `.prettierrc.json` only point to the same files in `web/core`. The three ignore files, `.phpcs.xml` and `phpstan.neon` limit the checks to custom code. Existing files are replaced, except customized ones: remove the `#nights-managed` line from an ignore file or PHP config, or add your own `rules` to an ESLint or Stylelint config, and it is kept.
- **Cleanup** of what drupal-code-quality left in the project root: cspell files, `.bak` files, `.eslintrc.jquery.json`, `dcq-reports`, its `.vscode/settings.json`, and the npm lint packages (`node_modules`, `package-lock.json` and their entries in `package.json`). If `package.json` lists any package that isn't one of core's, all npm files are kept.
- **Core's lint tools**: `yarn install` in `web/core` when they are missing. After a core update, repeat `ddev exec -d /var/www/html/web/core corepack yarn install --immutable`.
- **PHPStan**: a project on 1.x is moved to 2.x with Composer. If that fails, `composer.json` and `composer.lock` are restored.

| Check | Fix |
| --- | --- |
| `ddev eslint` | `ddev eslint-fix` |
| `ddev stylelint` | `ddev stylelint-fix` |
| `ddev prettier` | `ddev prettier-fix` |
| `ddev phpcs` | `ddev phpcbf` |
| `ddev phpstan` | |

With no path, the JS/CSS commands check `web/modules/custom` and `web/themes/custom`. The PHP commands use the paths in their config. Pass files or folders to check less, and write options with a value as `--option=value`.

**Replacing drupal-code-quality**: Nights used to depend on that add-on. Installing this version removes it (files without `#ddev-generated` are kept):

```bash
ddev add-on get layalk/ddev-nights
ddev restart
ddev nights drupal-code-quality
```

This drops `ddev checks`, `ddev cspell`, `ddev cspell-suggest`, `ddev composer-validate` (use `ddev composer validate`) and `ddev php-parallel-lint`.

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

## `drush/drush.yml`

On every start the add-on writes `drush/drush.yml` from `nights/templates/drush.yml`. It makes `sql:dump` and `sql:sync` dump only the structure of cache-like tables (`cache*`, `flood`, `history`, `search_*`, `semaphore`, `sessions`, `watchdog`), so local dumps, syncs and the pre-deploy backups on the server stay small. Commit the file: the server uses it too.

It is written when the project has no `drush.yml`, when the existing one holds only comments, or when it still starts with `#ddev-generated`. To keep settings of your own, delete that line; the add-on then leaves the file alone.

## `AGENTS.md`, `CLAUDE.md` and `AGENTS.project.md`

Guidance for Claude Code and other LLM agents. Commit all three files.

- **`AGENTS.md`** (shared): project overview, rules of engagement (edit only, no Git writes, never the live site, personal data), where things live, the files managed by ddev-nights, common commands, the config and deploy workflow, commit order, code reviews and communication style. It is filled in with the DDEV project name, local URL, PHP and database versions, `REMOTE_URI` and `DRUSH_REMOTE_ALIAS`, and ends by telling agents to read `@AGENTS.project.md`.
- **`AGENTS.project.md`** (per project, optional): facts for this project only, such as the theme, content model, custom modules and any commands agents may run here. It wins where it differs from `AGENTS.md`. Write it by hand; the add-on never touches it.
- **`CLAUDE.md`**: only `@AGENTS.md`, because Claude Code reads `CLAUDE.md`, not `AGENTS.md`.

On every start, `nights/bin/agents-md` writes `AGENTS.md` and `CLAUDE.md` from `nights/templates/` when they are missing or still carry `#nights-managed`. To keep your own version of either, delete that line; the add-on then leaves it alone and prints a note. To skip both files in a project, set `NIGHTS_AGENTS_MD=off` in `web_environment`.

To move an existing `CLAUDE.md` over: move its project-specific parts into `AGENTS.project.md`, delete `CLAUDE.md`, and restart.

## Settings and hooks for one project only

- **Local Drupal settings for one site** go in `web/sites/default/settings.local.project.php`. Create and edit it by hand. `settings.local.php` includes it when it exists. The add-on never creates or overwrites it, and it's git-ignored, so test-mode payment settings and sandbox credentials stay on your machine.
- **Extra hooks or `web_environment` values for one site** go in a project-owned `.ddev/config.<project>.yaml`, for example `config.jeem.yaml`. DDEV merges it with `config.nights.yaml`, and its hooks run after the Nights hooks. Commit it.

## Customizing per project

Every file this add-on installs begins with a `#ddev-generated` line. Files that `ddev nights` turns on (the browsersync and solr config files and the Dockerfile) are marked `#nights-managed` instead. `ddev nights … off` only deletes a file that still has that marker. Running `ddev add-on get` again overwrites those files. If you want to keep your own version of a file, delete that line from it. The add-on will then leave the file alone.

## Updating

Tag releases (`v1.0.0`, …). Projects reference the deploy action and Renovate workflow by tag (`@v1.7.0`) and can pin the add-on version:

```bash
ddev add-on get <owner>/ddev-nights --version v1.0.0
```

## `.env.example`: `ddev nights env`

```bash
ddev nights env --check   # report only
ddev nights env           # write .env.example
```

It builds `.env.example` from `.ddev/nights/env/`: `base.env`, plus `redis.env` when Redis is on and `solr.env` when Solr is on. Run it again after `ddev nights redis|solr on|off`. The Solr lines are commented out, because `.env` overrides the values ddev-solr sets. Uncomment them on servers.

The file starts with a `#nights-managed` line and is updated without asking while that line is there. A site with its own variables (for example a migration database) deletes that line. After that, `ddev nights env` shows a diff and asks.

## GitHub setup: `ddev nights github`

```bash
ddev nights github --check   # report only: files and secrets/variables
ddev nights github           # write the files and set missing secrets/variables
```

**Files:** it writes `.github/workflows/deploy.yml`, `.github/workflows/renovate.yml` and `renovate.json`, pinned to the installed ddev-nights version.

- **Missing files** are created.
- **Workflow files that still start with the `#nights-managed` line** are updated without asking, for example to bump `@vX`. Delete that line to customize a workflow. After that, `ddev nights github` shows a diff and asks before replacing it.
- **`renovate.json`** has no marker, because JSON allows no comments. If it differs, you see a diff and are asked.
- **`renovate.json`** keeps the site's `assignees`, `ignoreDeps` and any other keys, if the site already uses the shared preset.

**Sites deployed by hand:** set `NIGHTS_DEPLOY=off` in `web_environment`. `ddev nights github` then skips `deploy.yml` and the `DEPLOY_*` settings, and only sets up Renovate.

**Secrets and variables:** it checks everything the workflows need, using `gh`, and offers to set what's missing.

| Name | Kind | Where | Default |
|---|---|---|---|
| `DEPLOY_HOST`, `DEPLOY_PATH`, `DEPLOY_SSH_KEY` | secret | environment `production` | `REMOTE_HOST`, `REMOTE_ROOT` from `.ddev/config.yaml`; the key is read from a file |
| `DEPLOY_USER`, `DEPLOY_PORT`, `DEPLOY_PHP_BIN` | variable | environment `production` | `REMOTE_USER`, `REMOTE_PORT`; `DEPLOY_PHP_BIN` is the PHP **directory** (optional) |
| `DEPLOY_KEEP_BACKUPS` | variable | environment `production` | optional, not checked: how many pre-deploy DB backups to keep on the server; unset, empty or invalid means `10` |
| `RENOVATE_APP_PRIVATE_KEY` | secret | repository | read from the app's `.pem` file |
| `RENOVATE_APP_CLIENT_ID`, `RENOVATE_GIT_AUTHOR` | variable | repository | the author is worked out from the app's slug |

It also creates the `production` environment if it's missing, and warns if `DEPLOY_PHP_BIN` points at the `php` binary instead of its directory. It needs `gh auth login`. Organization-level secrets and variables can't be listed, so they may show as missing.

## GitHub workflows and Renovate (shared)

This repo also contains a deploy action, two reusable workflows (Renovate and composer lock repair) and a Renovate preset. They are not installed by `ddev add-on get`. Each project references them from its own files.

**Deploy**: a composite action, `layalk/ddev-nights/.github/actions/deploy`. It runs inside the project's own job, so the project chooses the `environment:` and passes that environment's secrets and variables. This works for repos in any account or organization, and for several environments (staging, production, …) in one workflow.

`.github/workflows/deploy.yml` in the project:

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
    runs-on: ubuntu-latest
    environment: production
    steps:
      - uses: layalk/ddev-nights/.github/actions/deploy@v1.7.0
        with:
          host: ${{ secrets.DEPLOY_HOST }}
          user: ${{ vars.DEPLOY_USER }}
          port: ${{ vars.DEPLOY_PORT }}
          key: ${{ secrets.DEPLOY_SSH_KEY }}
          path: ${{ secrets.DEPLOY_PATH }}
          php-bin: ${{ vars.DEPLOY_PHP_BIN }}
          # branch: main         # optional
          keep-backups: ${{ vars.DEPLOY_KEEP_BACKUPS || '10' }}   # optional
```

The secrets and variables can be repository-level or set on the environment. For a second environment, add another job with its own `environment:` and, if needed, its own `branch:`.

Every push to `main` deploys, and each deploy adds a database backup on the server (the last 10 are kept). To push without deploying, put `[skip ci]` in the commit message, for changes to docs, `.ddev` or `renovate.json`, say. GitHub only looks at the **last** commit of a push, so it has to be in that one. To deploy later without a new commit, run `gh workflow run deploy.yml` or use **Run workflow** in the Actions tab.

**Renovate**: `.github/workflows/renovate.yml` in the project:

```yaml
name: Renovate
on:
  schedule:
    - cron: "45 22 * * *"
  workflow_dispatch:
  pull_request:
    branches: [main]
jobs:
  renovate:
    if: github.event_name != 'pull_request'
    uses: layalk/ddev-nights/.github/workflows/renovate.yml@v1.9.2
    secrets:
      RENOVATE_APP_PRIVATE_KEY: ${{ secrets.RENOVATE_APP_PRIVATE_KEY }}
  composer-lock:
    if: github.event_name == 'pull_request' && startsWith(github.head_ref, 'deps/')
    uses: layalk/ddev-nights/.github/workflows/composer-lock.yml@v1.9.2
    permissions:
      contents: write
      pull-requests: write
      issues: write
```

**Composer lock repair** (the `composer-lock` job): Renovate runs `composer update` without a `vendor/` directory, so `wikimedia/composer-merge-plugin` doesn't run. Packages that only come in through merged files, such as webform's and better_exposed_filters' JS libraries from `web/modules/contrib/*/composer.libraries.json`, then look unused and get dropped from `composer.lock`. Deploying that lock removes them from the server. On every Renovate PR (`deps/*` branches), the job:

1. installs the locked packages with plugins off;
2. runs `composer install --dry-run` with the merge plugin active, to list the required packages missing from the lock;
3. adds only those packages (a partial `composer update … --no-install`), checks the lock is complete, and commits it to the PR branch as `github-actions[bot]`.

The shared preset lists that author in `gitIgnoredAuthors`, so Renovate keeps updating the PR. The job resolves with PHP 8.4, like the preset's `constraints`.

**Security fixes**: Renovate can't tell a Drupal security release from a normal update, because Drupal advisories aren't in GitHub's or OSV's databases. Composer reads them from packages.drupal.org. The job then runs `composer audit` on the base branch's `composer.lock` and on the PR's, skipping dev packages, which deploys don't install. If the PR fixes any advisory, it gets a `security` label (created if missing) and a comment listing the advisories, which later runs update. Advisories still open after the PR show up as a warning and in the job summary. If the audit can't run, the job warns and carries on. The labels and comments are why the job needs `pull-requests: write` and `issues: write`.

The workflow needs these in the calling repo:

- secret: `RENOVATE_APP_PRIVATE_KEY`
- variables: `RENOVATE_APP_CLIENT_ID`, `RENOVATE_GIT_AUTHOR`

The Renovate GitHub App only needs to be installed on the project repo. Each organization can use its own app.

The key is passed by name, not with `secrets: inherit`. `inherit` only works for repos owned by `layalk`, so passing it by name works everywhere.

`renovate.json` in the project:

```json
{
  "$schema": "https://docs.renovatebot.com/renovate-schema.json",
  "extends": ["github>layalk/ddev-nights//renovate/drupal"],
  "assignees": ["your-github-user"]
}
```

Put rules that only apply to one project (for example `assignees` and `ignoreDeps`) in that project's `renovate.json`.

The preset makes Renovate resolve Composer with PHP 8.4 (`"constraints": {"php": "8.4.*"}`), the servers' version. Without it, Renovate uses the newest PHP that `"php": ">=8.4"` allows, and packages capped below that version (such as `ezyang/htmlpurifier`) fail to resolve. A site on another PHP version can set its own `constraints` in its `renovate.json`.

The preset is read from this repo's `main` branch, not from a tag, so changes to it reach every site on the next Renovate run, without a release.

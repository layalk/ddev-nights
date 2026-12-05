# ddev-nights

DDEV add-on for Nights Drupal projects. It installs:

- **Hooks** (`config.nights.yaml`): on every start, it copies `settings.local.php`, the drush site alias and the VS Code workspace into place, then fills in the alias and workspace from `web_environment`. It also turns on Drupal development settings (Twig debug, no render cache). After `ddev import-db`, it runs the post-import steps: cache rebuild, enable stage_file_proxy, turn off maintenance mode, and print a login link.
- **Templates** (`nights/templates/`): `settings.local.php`, `settings.local.project.php`, `starterkit.site.yml` and `starterkit.code-workspace`.
- **Dependencies**: [ddev-browsersync](https://github.com/ddev/ddev-browsersync), [ddev-redis](https://github.com/ddev/ddev-redis), [ddev-drupal-solr](https://github.com/ddev/ddev-drupal-solr) and [ddev-drupal-code-quality](https://github.com/UltraBob/ddev-drupal-code-quality).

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

## Optional: start Browsersync automatically

```bash
cp .ddev/nights/browsersync-autostart.yaml .ddev/config.nights-browsersync.yaml
ddev restart
```

## Customizing per project

Every file this add-on installs begins with a `#ddev-generated` line. Running `ddev add-on get` again overwrites those files. If you want to keep your own version of a file, delete that line from it. The add-on will then leave the file alone.

`settings.local.project.php` is not copied automatically. If a project needs it, copy it to `web/sites/default/`. `settings.local.php` includes it when it exists.

## Updating

Tag releases (`v1.0.0`, …). Projects can then pin a version:

```bash
ddev add-on get <owner>/ddev-nights --version v1.0.0
```

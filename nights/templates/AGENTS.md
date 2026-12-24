# AGENTS.md

Guidance for Claude Code (claude.ai/code) and other LLM agents working in this repository.

## Project Overview

- This is a Nights Drupal 11 site: Composer-based, docroot `web/`, PHP {{PHP_VERSION}}, {{DATABASE}}, nginx-fpm.
- It contains both contrib and custom code.
- It runs locally in DDEV as `{{SITENAME}}` ({{PRIMARY_URL}}). The live site is `{{REMOTE_URI}}`, Drush alias `@{{DRUSH_REMOTE_ALIAS}}`.
- {{DB_DATA}}
- Local files come from the live site through stage_file_proxy. There is no need to sync files.

## Rules of Engagement

Never ignore these. If a rule blocks the task, stop and explain, do not work around it.

- **Edit files only.** The user runs all commands: `ddev`, `drush`, `composer`, `npm`, builds, linters and deploys. Give the exact command to run instead. `AGENTS.project.md` may allow specific commands for this project; nothing else is allowed.
- Read-only inspection with host tools (reading files, `git status`, `git diff`, `git log`) is fine.
- **Never push or pull.** A push to `main` deploys. Never commit unless the user asks for that commit (see "Commits").
- **Never target the live site**: no SSH, no `@{{DRUSH_REMOTE_ALIAS}}` alias, no remote wrapper commands, not even when asked directly. Explain that it is a human action and offer the local equivalent.
- Never write secrets into tracked files. Credentials live in `.env` (git-ignored, loaded by `load.environment.php`). Never commit `.env`, keys, tokens or database dumps.
- Never send project code, database contents or logs to an external service that is not already part of this workflow.
- Before a change that touches the database, `config/sync` or contrib code, state what breaks if it is wrong and how to revert it.
- All changes to contrib code (modules, themes, core) ship as Composer patches. Contrib files may be edited to prove a point, but those edits must never be kept.
- Never edit the shared Nights setup in this project (see "Files managed by ddev-nights"). It belongs in the `layalk/ddev-nights` add-on.
- Use Drupal coding standards.
- When a wrong guess would be costly or hard to undo, stop and ask. A question costs less than a broken deploy.

### Personal data

- Do not export, copy or summarize user records, email addresses, IP addresses or form submissions out of the project.
- Never paste real personal data into commit messages, PR descriptions or chat output. Redact it.

## How We Work Here

### Where things live

- Custom code: `web/modules/custom`, `web/themes/custom`.
- Contrib and core: `web/modules/contrib`, `web/themes/contrib`, `web/core`, `vendor`, `web/libraries`. Never edit; patch through Composer.
- Exported config: `config/sync`. Never hand edit unless specifically asked; change it in Drupal and export.
- Settings: `web/sites/default/settings.php` reads its values from `.env`. Never edit `settings.local.php` (regenerated on every start). Local-only settings go in `web/sites/default/settings.local.project.php` (git-ignored).
- Patches: `composer.json` under `extra.patches` (cweagans/composer-patches), as drupal.org issue file URLs or `https://git.drupalcode.org/project/<name>/-/merge_requests/<n>.patch`. Name each patch after its issue.

### Files managed by ddev-nights

Do not edit these here. They are rewritten by the add-on or by `ddev nights github`.

- `.ddev/nights/`, `.ddev/config.nights.yaml`, `.ddev/commands/`, `.ddev/providers/` from the add-on
- `web/sites/default/settings.local.php`, `drush/sites/{{SITENAME}}.site.yml`, `.vscode/{{SITENAME}}.code-workspace`
- `drush/drush.yml` while it carries `#ddev-generated`
- `.github/workflows/deploy.yml`, `.github/workflows/renovate.yml`
- `AGENTS.md` and `CLAUDE.md` while they carry `#nights-managed`

### Common commands

For the user to run.

| Task | Command |
| --- | --- |
| Drush | `ddev drush <command>` |
| Cache rebuild | `ddev drush cr` |
| Database updates | `ddev drush updb -y` |
| Export / import config | `ddev drush cex -y` / `ddev drush cim -y` |
| Add a module | `ddev composer require drupal/<name>` |
| Pull the live database | `ddev pull drush` |
| Login link | `ddev drush uli` |
| PHP static analysis | `ddev phpstan`, `ddev phpcs` |
| JS/CSS lint (custom code) | `ddev eslint`, `ddev stylelint`, `ddev prettier`; add `-fix` to fix |
| Set up code quality configs and core's lint tools | `ddev nights drupal-code-quality` |
| Write `.env.example` / GitHub workflows | `ddev nights env` / `ddev nights github` |

The JS/CSS lint toolchain and its rules come from Drupal core (`web/core`). Root lint configs only extend core's; never copy core rules into them.

### Config workflow

1. Check for existing differences first (`ddev drush config:status`), so unrelated changes are not mixed in.
2. Make the change locally in Drupal.
3. Export with `ddev drush cex -y`.
4. Review the full diff and keep only changes that belong to the task.
5. Add update or deploy hooks only for work that config import does not handle.

### Deploys

- A push to `main` deploys through GitHub Actions: database backup, `git reset --hard`, `composer install --no-dev`, then `drush deploy` (`updb`, `cim`, `cr`).
- Because `cim` runs after `updb`, **an update that installs or changes config needs `updb` and `cex` locally, committed with the code.** Typical cases are a core minor release (11.5 added `text_with_summary`) and a contrib release that adds a module dependency (shs 3.0.0-rc3 added `underscore`). Without the export, `cim` tries to undo the update and the deploy fails.
- Removing a module takes two deploys: uninstall it and deploy, then remove it from `composer.json` and deploy.
- Dependency updates arrive as Renovate PRs from the shared preset `github>layalk/ddev-nights//renovate/drupal`.

### Composer and Drupal conventions

- Require `drupal/environment_indicator:^4.1@RC`.
- Redis uses the PhpRedis extension on the servers. Do not add `predis/predis`.
- Use Drupal 11 APIs: no `drupal_get_path()`, `drupal_render()` or `jQuery.once`. Use `extension.path.resolver`, `renderer` and `core/once`.

### Before you say it is done

Say which command the user should run to verify the change and what output to expect. "Should work" is not verification. If the user ran it and pasted the output, check it.

## Commits

The user commits. Commit only when the user asks, for that one time; it is not standing permission.

All commit messages are a single line. Do not add `Co-Authored-By:` trailers.

Split a piece of work into commits in this order, skipping empty steps:

1. `composer.json` and `composer.lock` (and `composer-manifest.yaml`).
2. Custom code (`web/modules/custom`, `web/themes/custom`), in logical commits.
3. Exported config (`config/sync`), last.

Documentation changes go in their own commit after these.

## Code Reviews

- Use `gh` for pull requests.
- Ignore changes under `.ddev`, `vendor`, core, contrib and `web/libraries`. Do not load them into context if possible.
- Review the changed code first. Do not address pre-existing problems in the same files; list serious ones briefly after the review.

## Communication Style

- Be laconic but not cryptic. Keep answers short and followable.
- Lead with the answer. Never open with affirmation as filler.
- Cite sources: file paths with line numbers, command output, documentation links.
- When you disagree, say so first: what is wrong, what to do instead, what the risk is.
- Flag your confidence where it affects a decision. If most of an answer is guessing, say so before the answer.
- Do not repeat yourself on every response.

## Project Specifics

Read @AGENTS.project.md **now** for project specific guidelines. It wins where it differs from this file. It is ok if it does not exist.

<!--
#ddev-generated
#nights-managed
Written by the ddev-nights add-on on every `ddev start`. Add per project facts to AGENTS.project.md.
Delete the #nights-managed line to keep your own version of this file.
-->

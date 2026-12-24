# #ddev-generated
# `ddev nights drupal-code-quality`: write the project's code quality configs
# (JS/CSS ones only extend Drupal core's), remove what the old
# drupal-code-quality add-on left behind, install core's lint tools and move
# PHPStan to 2.x. Shows the plan first and asks once. Sourced by commands/host/nights
# after nights/lib/github.sh (confirm).

lint_json() {
  # lint_json <core config>: a root config that only extends core's.
  printf '{\n%s  "extends": ["./%s/core/%s"]\n}\n' "${2:-}" "$DOCROOT" "$1"
}

lint_ignore() {
  cat <<'IGNORE'
#nights-managed: written by `ddev nights drupal-code-quality`. Remove this line to customize this file.
**/core/**
**/contrib/**
**/libraries/**
**/node_modules/**
**/vendor/**
**/sites/*/files/**
**/*.min.css
**/*.min.js
IGNORE
}

# custom_dirs <printf format>: the custom code folders this project has.
# PHPStan and phpcs stop on a path that doesn't exist.
custom_dirs() {
  local d
  for d in modules themes profiles; do
    if [ -d "$DDEV_APPROOT/$DOCROOT/$d/custom" ]; then printf "$1" "$DOCROOT/$d/custom"; fi
  done
}

lint_phpcs() {
  cat <<XML
<?xml version="1.0" encoding="UTF-8"?>
<!-- #nights-managed: written by \`ddev nights drupal-code-quality\`. Remove this line to customize this file. -->
<ruleset name="nights">
  <description>Drupal coding standards for custom code.</description>
  <rule ref="Drupal"/>
  <rule ref="DrupalPractice"/>
  <arg name="extensions" value="engine,inc,info,install,module,php,profile,test,theme,yml"/>
  <!-- Default to custom code when no path is provided. -->
$(custom_dirs '  <file>%s</file>\n')

  <!-- Also skip everything else when a path is passed or an editor checks a file. -->
  <exclude-pattern>${DOCROOT}/core/*</exclude-pattern>
  <exclude-pattern>${DOCROOT}/libraries/*</exclude-pattern>
  <exclude-pattern>${DOCROOT}/sites/*</exclude-pattern>
  <exclude-pattern>*/contrib/*</exclude-pattern>
  <exclude-pattern>*/node_modules/*</exclude-pattern>
  <exclude-pattern>*/vendor/*</exclude-pattern>
</ruleset>
XML
}

lint_phpstan() {
  cat <<NEON
#nights-managed: written by \`ddev nights drupal-code-quality\`. Remove this line to customize this file,
# for example to include a baseline (ddev phpstan --generate-baseline).
parameters:
    level: 3
    fileExtensions:
        - php
        - module
        - inc
        - install
        - theme
        - profile
    reportUnmatchedIgnoredErrors: false
    ignoreErrors:
        # new static() is a best practice in Drupal, so we cannot fix that.
        - "#^Unsafe usage of new static#"
    paths:
$(custom_dirs '        - %s\n')
    excludePaths:
        analyseAndScan:
            - ${DOCROOT}/modules/custom/*/node_modules/*
            - ${DOCROOT}/themes/custom/*/node_modules/*
            - ${DOCROOT}/modules/custom/*/vendor/*
            - ${DOCROOT}/themes/custom/*/vendor/*
NEON
}

# is_custom <file>: true for a config with this project's own changes, which is
# kept. Configs from the old drupal-code-quality add-on are not custom.
is_custom() {
  local f="$DDEV_APPROOT/$1"
  case "$1" in
    .prettierrc.json)
      # A plain string, or the unsupported "extends", only points to core.
      ! grep -q 'core/\.prettierrc\.json' "$f" && ! cmp -s "$f" "$DDEV_APPROOT/$DOCROOT/core/.prettierrc.json" ;;
    *.json)
      grep -q "core/$1" "$f" && grep -qE '"(rules|overrides|plugins)"' "$f" ;;
    *)
      ! grep -qE '#nights-managed|DCQ|gitlab_templates' "$f" ;;
  esac
}

# Root package.json. The old add-on filled it with core's own dev packages.
# Prints: none, clean (no packages), lint (only core's packages) or other.
package_state() {
  python3 - "$DDEV_APPROOT" "$DOCROOT" <<'PY'
import json, os, sys
root, docroot = sys.argv[1:3]
path = os.path.join(root, "package.json")
def names(data):
    return set(data.get("dependencies", {})) | set(data.get("devDependencies", {}))
if not os.path.exists(path):
    print("none"); sys.exit()
try:
    deps = names(json.load(open(path)))
    # shepherd.js was one of core's packages in older versions.
    core = names(json.load(open(os.path.join(root, docroot, "core/package.json")))) | {"shepherd.js"}
except (OSError, ValueError, AttributeError):
    print("other"); sys.exit()
print("clean" if not deps else "lint" if deps <= core else "other")
PY
}

# Drop the packages. Keep browserslist, which a theme build may read, and the
# project's own scripts.
write_package_json() {
  python3 - "$DDEV_APPROOT/package.json" "${DDEV_SITENAME:-nights}" <<'PY'
import json, sys
path, site = sys.argv[1:3]
old = json.load(open(path))
if old.get("name") == "Drupal":
    # A copy of core's file: its scripts only build core.
    new = {"name": site + "-project", "license": "GPL-2.0-or-later", "private": True}
    if old.get("browserslist"):
        new["browserslist"] = old["browserslist"]
else:
    new = {k: v for k, v in old.items() if k not in ("dependencies", "devDependencies")}
with open(path, "w") as f:
    json.dump(new, f, indent=2); f.write("\n")
PY
}

# locked_version <package>: its version in composer.lock, without a leading v.
locked_version() {
  python3 - "$DDEV_APPROOT/composer.lock" "$1" <<'PY'
import json, sys
try:
    lock = json.load(open(sys.argv[1]))
except (OSError, ValueError):
    sys.exit()
for p in lock.get("packages", []) + lock.get("packages-dev", []):
    if p["name"] == sys.argv[2]:
        print(p["version"].lstrip("v"))
PY
}

update_phpstan() {
  local tmp; tmp="$(mktemp -d)"
  cp "$DDEV_APPROOT/composer.json" "$DDEV_APPROOT/composer.lock" "$tmp/"
  # phpstan/* because phpstan-phpunit (from core-dev) has to move along.
  if ddev composer require --dev --no-update "mglaman/phpstan-drupal:^2.4" "phpstan/phpstan-deprecation-rules:^2.0" \
    && ddev composer update "phpstan/*" mglaman/phpstan-drupal; then
    echo "  updated  PHPStan to $(locked_version phpstan/phpstan)"
  else
    cp "$tmp/composer.json" "$tmp/composer.lock" "$DDEV_APPROOT/"
    echo "  failed   PHPStan update; composer.json and composer.lock are restored. Run 'ddev composer install'."
    FAILED=1
  fi
  rm -rf "$tmp"
}

code_quality_cmd() {
  local check=0 yes=0 f tmp pkg="" phpstan="" write=() delete=() root=$'  "root": true,\n'
  case "${1:-}" in
    --check) check=1 ;;
    --yes|-y) yes=1 ;;
    "") ;;
    *) usage ;;
  esac
  if ! command -v python3 >/dev/null; then echo "python3 is needed on the host."; exit 1; fi
  DOCROOT="${DDEV_DOCROOT:-web}"
  FAILED=0
  if [ ! -f "$DDEV_APPROOT/$DOCROOT/core/package.json" ]; then
    echo "$DOCROOT/core is missing. Run 'ddev composer install' first."; exit 1
  fi
  tmp="$(mktemp -d)"

  lint_json .eslintrc.json "$root" > "$tmp/.eslintrc.json"
  lint_json .eslintrc.passing.json "$root" > "$tmp/.eslintrc.passing.json"
  lint_json .stylelintrc.json > "$tmp/.stylelintrc.json"
  # Prettier has no "extends"; a JSON string points to a shared config.
  printf '"./%s/core/.prettierrc.json"\n' "$DOCROOT" > "$tmp/.prettierrc.json"
  lint_ignore > "$tmp/.eslintignore"
  lint_ignore > "$tmp/.stylelintignore"
  { lint_ignore; echo '*.yml'; } > "$tmp/.prettierignore"
  lint_phpcs > "$tmp/.phpcs.xml"
  lint_phpstan > "$tmp/phpstan.neon"

  echo "Configs (JS/CSS rules come from ${DOCROOT}/core):"
  for f in .eslintrc.json .eslintrc.passing.json .stylelintrc.json .prettierrc.json \
    .eslintignore .stylelintignore .prettierignore .phpcs.xml phpstan.neon; do
    if [ ! -f "$DDEV_APPROOT/$f" ]; then
      echo "  create   $f"; write+=("$f")
    elif cmp -s "$DDEV_APPROOT/$f" "$tmp/$f"; then
      echo "  ok       $f"
    elif is_custom "$f"; then
      echo "  kept     $f (customized; delete it to get the shared one)"
    else
      echo "  replace  $f"; write+=("$f")
    fi
  done

  echo "Leftovers of the drupal-code-quality add-on:"
  for f in .cspell.json .cspell-project-words.txt .eslintrc.jquery.json dcq-reports \
    .cspell.json.bak .eslintignore.bak .eslintrc.json.bak .eslintrc.passing.json.bak .eslintrc.jquery.json.bak .phpcs.xml.bak \
    .prettierignore.bak .prettierrc.json.bak .stylelintignore.bak .stylelintrc.json.bak phpstan.neon.bak package.json.bak; do
    if [ -e "$DDEV_APPROOT/$f" ]; then delete+=("$f"); fi
  done
  if grep -qs 'drupal-code-quality/tooling' "$DDEV_APPROOT/.vscode/settings.json"; then
    delete+=(.vscode/settings.json)
  fi
  # The npm files only go when no other package is listed.
  case "$(package_state)" in
    lint) pkg=1 ;;
    other) pkg=other ;;
  esac
  if [ "$pkg" != other ]; then
    for f in node_modules package-lock.json; do
      if [ -e "$DDEV_APPROOT/$f" ]; then delete+=("$f"); fi
    done
  fi
  for f in "${delete[@]}"; do echo "  delete   $f"; done
  if [ "$pkg" = 1 ]; then echo "  clean    package.json (only lists core's packages)"; fi
  if [ "$pkg" = other ]; then echo "  kept     package.json, package-lock.json, node_modules (other packages, or not readable)"; fi
  local gitignore=0
  if grep -qsx 'dcq-reports/' "$DDEV_APPROOT/.gitignore"; then gitignore=1; echo "  clean    .gitignore (dcq-reports/)"; fi
  if [ "${#delete[@]}" = 0 ] && [ -z "$pkg" ] && [ "$gitignore" = 0 ]; then echo "  none"; fi

  echo "Tools:"
  local tools=0
  if lint_tools_installed; then echo "  ok       core's lint tools"; else tools=1; echo "  install  core's lint tools (${DOCROOT}/core/node_modules)"; fi
  phpstan="$(locked_version phpstan/phpstan)"
  case "$phpstan" in
    "") echo "  missing  PHPStan (ddev composer require --dev drupal/core-dev)" ;;
    1.*) echo "  update   PHPStan $phpstan to 2.x (composer)" ;;
    *) echo "  ok       PHPStan $phpstan" ;;
  esac
  if [ -z "$(locked_version drupal/coder)" ]; then
    echo "  missing  phpcs (ddev composer require --dev drupal/core-dev)"
  fi

  local todo=$(( ${#write[@]} + ${#delete[@]} + gitignore + tools ))
  if [ "$pkg" = 1 ]; then todo=$((todo + 1)); fi
  case "$phpstan" in 1.*) todo=$((todo + 1)) ;; esac
  if [ "$todo" = 0 ]; then echo "Nothing to do."; rm -rf "$tmp"; return 0; fi
  if [ "$check" = 1 ]; then
    echo "Run 'ddev nights drupal-code-quality' (without --check) to apply."; rm -rf "$tmp"; return 0
  fi
  if [ "$yes" = 0 ] && ! confirm "Apply this?" n; then echo "Nothing changed."; rm -rf "$tmp"; return 0; fi

  for f in "${write[@]}"; do cat "$tmp/$f" > "$DDEV_APPROOT/$f"; done
  rm -rf "$tmp"
  for f in "${delete[@]}"; do rm -rf "${DDEV_APPROOT:?}/$f"; done
  if [ "$pkg" = 1 ]; then write_package_json; fi
  if [ "$gitignore" = 1 ]; then
    grep -vx 'dcq-reports/' "$DDEV_APPROOT/.gitignore" > "$DDEV_APPROOT/.gitignore.nights" || true
    cat "$DDEV_APPROOT/.gitignore.nights" > "$DDEV_APPROOT/.gitignore"; rm -f "$DDEV_APPROOT/.gitignore.nights"
  fi
  echo "Files done."
  if [ "$tools" = 1 ]; then
    ddev exec -d "/var/www/html/${DOCROOT}/core" env COREPACK_ENABLE_DOWNLOAD_PROMPT=0 corepack yarn install --immutable
  fi
  case "$phpstan" in 1.*) update_phpstan ;; esac
  if [ "$FAILED" = 1 ]; then exit 1; fi
  echo "Done. Review with 'git status' and 'git diff'."
}

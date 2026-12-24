# #ddev-generated
# `ddev nights drupal-code-quality`: write the project's lint configs, which only extend
# Drupal core's, and install core's lint tools. Sourced by commands/host/nights
# after nights/lib/github.sh (install_file).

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

lint_phpcs() {
  cat <<XML
<?xml version="1.0" encoding="UTF-8"?>
<ruleset name="nights">
  <description>Drupal coding standards for custom code.</description>
  <rule ref="Drupal"/>
  <rule ref="DrupalPractice"/>
  <arg name="extensions" value="engine,inc,info,install,module,php,profile,test,theme,yml"/>
  <!-- Default to custom code when no path is provided. -->
  <file>${DOCROOT}/modules/custom</file>
  <file>${DOCROOT}/themes/custom</file>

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
        - ${DOCROOT}/modules/custom
        - ${DOCROOT}/themes/custom
    excludePaths:
        analyseAndScan:
            - ${DOCROOT}/modules/custom/*/node_modules/*
            - ${DOCROOT}/themes/custom/*/node_modules/*
            - ${DOCROOT}/modules/custom/*/vendor/*
            - ${DOCROOT}/themes/custom/*/vendor/*
NEON
}

code_quality_cmd() {
  CHECK_ONLY=0
  case "${1:-}" in
    --check) CHECK_ONLY=1 ;;
    "") ;;
    *) usage ;;
  esac
  DOCROOT="${DDEV_DOCROOT:-web}"
  PENDING=0
  local tmp f root=$'  "root": true,\n'
  tmp="$(mktemp -d)"

  lint_json .eslintrc.json "$root" > "$tmp/.eslintrc.json"
  lint_json .eslintrc.passing.json "$root" > "$tmp/.eslintrc.passing.json"
  lint_json .stylelintrc.json > "$tmp/.stylelintrc.json"
  # Prettier has no "extends"; a JSON string points to a shared config.
  printf '"./%s/core/.prettierrc.json"\n' "$DOCROOT" > "$tmp/.prettierrc.json"
  lint_ignore > "$tmp/.eslintignore"
  lint_ignore > "$tmp/.stylelintignore"
  { lint_ignore; echo '*.yml'; } > "$tmp/.prettierignore"

  echo "Lint configs (rules come from ${DOCROOT}/core):"
  for f in .eslintrc.json .eslintrc.passing.json .stylelintrc.json .prettierrc.json; do
    install_file "$DDEV_APPROOT/$f" "$tmp/$f"
  done
  for f in .eslintignore .stylelintignore .prettierignore; do
    install_file "$DDEV_APPROOT/$f" "$tmp/$f" managed
  done

  # PHP configs hold project choices (level, baseline), so only fill gaps.
  lint_phpcs > "$tmp/.phpcs.xml"
  lint_phpstan > "$tmp/phpstan.neon"
  for f in .phpcs.xml phpstan.neon; do
    if [ -f "$DDEV_APPROOT/$f" ]; then
      echo "  kept     $f (project file)"
    else
      install_file "$DDEV_APPROOT/$f" "$tmp/$f"
    fi
  done
  rm -rf "$tmp"

  if lint_tools_installed; then
    echo "  ok       core's lint tools"
  elif [ "$CHECK_ONLY" = 1 ]; then
    echo "  missing  core's lint tools"; PENDING=$((PENDING + 1))
  else
    echo "Installing core's lint tools (${DOCROOT}/core/node_modules)..."
    ddev exec -d "/var/www/html/${DOCROOT}/core" env COREPACK_ENABLE_DOWNLOAD_PROMPT=0 corepack yarn install --immutable
  fi

  if [ "$CHECK_ONLY" = 1 ] && [ "$PENDING" -gt 0 ]; then
    echo "Run 'ddev nights drupal-code-quality' (without --check) to apply."
  fi
}

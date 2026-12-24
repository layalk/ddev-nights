#ddev-generated
# Shared by the lint commands in commands/web. Runs Drupal core's own ESLint,
# Stylelint and Prettier (<docroot>/core/node_modules) from the project root,
# so .eslintignore, .stylelintignore and .prettierignore apply.

ROOT=/var/www/html
WEB="${DDEV_DOCROOT:-web}"
CORE="$WEB/core"
cd "$ROOT"

# core_bin <path below core/node_modules>: check that core's tools are there.
core_bin() {
  BIN="$CORE/node_modules/$1"
  if [ ! -f "$BIN" ]; then
    echo "$BIN not found. Install core's lint tools with: ddev nights drupal-code-quality" >&2
    exit 127
  fi
}

need_file() {
  if [ ! -e "$1" ]; then
    echo "$1 not found. ${2:-Create it with: ddev nights drupal-code-quality}" >&2
    exit 2
  fi
}

# map_args [args]: fill ARGS, turning host paths (from an editor) into container
# paths. HAS_PATH=1 when an argument isn't an option, so options that take a
# value must be written as --option=value.
map_args() {
  ARGS=(); HAS_PATH=0
  local a
  for a in "$@"; do
    if [ -n "${LOCAL_ROOT:-}" ]; then a="${a/"$LOCAL_ROOT"/"$ROOT"}"; fi
    case "$a" in -*) ;; *) HAS_PATH=1 ;; esac
    ARGS+=("$a")
  done
}

# glob_args <extensions> [args]: like map_args, but a folder becomes a glob for
# these extensions, and custom modules and themes are the default.
glob_args() {
  local ext="$1" i; shift
  map_args "$@"
  for i in "${!ARGS[@]}"; do
    if [ -d "${ARGS[$i]}" ]; then ARGS[$i]="${ARGS[$i]%/}/**/*.$ext"; fi
  done
  if [ "$HAS_PATH" = 0 ]; then ARGS+=("$WEB/{modules,themes}/custom/**/*.$ext"); fi
}

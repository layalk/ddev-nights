# #ddev-generated
# `ddev nights github`: write the project's GitHub workflow files and check
# (and optionally set) the secrets/variables they need. Sourced by
# commands/host/nights; expects DDEV_APPROOT and DDEV_DIR.

GH_TEMPLATES="${DDEV_DIR}/nights/github"
PRESET="github>layalk/ddev-nights//renovate/drupal"
DEPLOY_ENV="production"

# --- helpers -------------------------------------------------------------------

tty_read() {
  # tty_read <var> <prompt> [default] [-s]
  local __var="$1" prompt="$2" default="${3:-}" silent="${4:-}" ans=""
  if [ -n "$default" ]; then prompt="${prompt} [${default}]"; fi
  if [ "$silent" = "-s" ]; then
    read -r -s -p "${prompt}: " ans </dev/tty; echo >/dev/tty
  else
    read -r -p "${prompt}: " ans </dev/tty
  fi
  printf -v "$__var" '%s' "${ans:-$default}"
}

confirm() {
  # confirm <question> [default y|n]
  local ans default="${2:-n}" hint="[y/N]"
  [ "$default" = "y" ] && hint="[Y/n]"
  read -r -p "$1 $hint " ans </dev/tty
  ans="${ans:-$default}"
  [[ "$ans" =~ ^[Yy] ]]
}

gh_repo() {
  git -C "$DDEV_APPROOT" remote get-url origin 2>/dev/null \
    | sed -E 's#^(git@github\.com:|https://github\.com/|ssh://git@github\.com/)##; s#\.git$##'
}

# Value of NAME from web_environment in .ddev/config*.yaml (used as a default).
ddev_env() {
  grep -hE "^[[:space:]]*-[[:space:]]*$1=" "$DDEV_DIR"/config*.yaml 2>/dev/null | head -1 \
    | sed -E "s/^[[:space:]]*-[[:space:]]*$1=//; s/^[\"']//; s/[\"'][[:space:]]*$//"
}

# NIGHTS_DEPLOY=off in web_environment: the site is deployed by hand, so no
# deploy workflow and no DEPLOY_* settings (Renovate is still set up).
deploy_enabled() {
  case "$(ddev_env NIGHTS_DEPLOY | tr '[:upper:]' '[:lower:]')" in
    off|false|no|0|manual) return 1 ;;
    *) return 0 ;;
  esac
}

nights_version() {
  sed -nE 's/^version:[[:space:]]*"?(v[^"]+)"?[[:space:]]*$/\1/p' \
    "$DDEV_DIR/addon-metadata/nights/manifest.yaml" 2>/dev/null | head -1
}

# --- files -----------------------------------------------------------------------

# install_file <target> <new-content-file> [managed]
# With "managed", a target that still carries the #nights-managed marker is
# updated without asking; without the marker it's customized, so we diff + ask.
install_file() {
  local target="$1" new="$2" rel="${1#"$DDEV_APPROOT"/}"
  if [ ! -f "$target" ]; then
    if [ "$CHECK_ONLY" = 1 ]; then echo "  missing  $rel"; PENDING=$((PENDING + 1)); return 0; fi
    mkdir -p "$(dirname "$target")"
    cp "$new" "$target"; echo "  created  $rel"
  elif cmp -s "$target" "$new"; then
    echo "  ok       $rel"
  elif [ "${3:-}" = "managed" ] && grep -q '#nights-managed' "$target"; then
    if [ "$CHECK_ONLY" = 1 ]; then echo "  outdated $rel"; PENDING=$((PENDING + 1)); return 0; fi
    cp "$new" "$target"; echo "  updated  $rel"
  else
    echo "  differs  $rel"
    diff -u --label "$rel (current)" --label "$rel (ddev-nights)" "$target" "$new" | sed 's/^/    /' || true
    if [ "$CHECK_ONLY" = 1 ]; then PENDING=$((PENDING + 1)); return 0; fi
    if confirm "  Replace $rel?" n; then cp "$new" "$target"; echo "  replaced $rel"; else echo "  kept     $rel"; fi
  fi
}

write_files() {
  local version="$1" tmp
  tmp="$(mktemp -d)"
  local files="deploy.yml renovate.yml"
  if ! deploy_enabled; then
    files="renovate.yml"
    echo "  skipped  .github/workflows/deploy.yml (NIGHTS_DEPLOY=off)"
    if [ -f "${DDEV_APPROOT}/.github/workflows/deploy.yml" ]; then
      echo "  note     .github/workflows/deploy.yml exists; delete it if this site is deployed by hand"
    fi
  fi
  for f in $files; do
    sed 's|^#ddev-generated$|#nights-managed: written by `ddev nights github`. Remove this line to customize this file.|; s/@NIGHTS_VERSION/@'"$version"'/' \
      "${GH_TEMPLATES}/$f" > "$tmp/$f"
    install_file "${DDEV_APPROOT}/.github/workflows/$f" "$tmp/$f" managed
  done

  # renovate.json: shared preset + this site's assignees / ignoreDeps.
  if ! command -v python3 >/dev/null; then
    echo "  skipped  renovate.json (python3 not found)"
  else
    python3 - "$DDEV_APPROOT/renovate.json" "$PRESET" "$tmp/renovate.json" <<'PY'
import json, os, sys
current, preset, out = sys.argv[1:4]
old = json.load(open(current)) if os.path.exists(current) else {}
new = {"$schema": "https://docs.renovatebot.com/renovate-schema.json", "extends": [preset]}
new["assignees"] = old.get("assignees") or ["layalk"]
if old.get("ignoreDeps"):
    new["ignoreDeps"] = old["ignoreDeps"]
# Keep any other site-specific keys from a renovate.json that already uses the preset.
if preset in old.get("extends", []):
    # Keep extra presets the site added, after the shared one.
    new["extends"] = [preset] + [e for e in old["extends"] if e != preset]
    for k, v in old.items():
        new.setdefault(k, v)
# Short lists on one line (as written by hand); nested objects indented.
def fmt(v):
    if isinstance(v, list) and all(not isinstance(x, (dict, list)) for x in v):
        return json.dumps(v)
    return json.dumps(v, indent=2).replace("\n", "\n  ")
body = ",\n".join(f"  {json.dumps(k)}: {fmt(v)}" for k, v in new.items())
open(out, "w").write("{\n" + body + "\n}\n")
PY
    install_file "$DDEV_APPROOT/renovate.json" "$tmp/renovate.json"
  fi
  rm -rf "$tmp"
}

# --- secrets / variables ------------------------------------------------------

# Prints the names of secrets or variables at a level; empty on error.
gh_names() {
  # gh_names <secret|variable> <repo> [env]
  local kind="$1" repo="$2" env="${3:-}"
  if [ -n "$env" ]; then
    gh "$kind" list --repo "$repo" --env "$env" --json name -q '.[].name' 2>/dev/null || true
  else
    gh "$kind" list --repo "$repo" --json name -q '.[].name' 2>/dev/null || true
  fi
}

# check_item <secret|variable> <NAME> <env-or-empty> <default> <hint>
check_item() {
  local kind="$1" name="$2" env="$3" default="$4" hint="$5" where val keyfile
  where="repository"; [ -n "$env" ] && where="environment '$env'"
  # Accept it at repository level, or in the environment when one is given.
  local names="$REPO_NAMES_ALL"
  if [ -n "$env" ]; then names+=$'\n'"$ENV_NAMES_ALL"; fi
  if grep -qx "$name" <<<"$names"; then
    echo "  ok       $kind $name"
    return 0
  fi
  echo "  missing  $kind $name ($where)${hint:+  - $hint}"
  MISSING=$((MISSING + 1))
  [ "$CHECK_ONLY" = 1 ] && return 0
  confirm "  Set $name now?" y || return 0

  local envflag=(); [ -n "$env" ] && envflag=(--env "$env")
  if [ "$kind" = "secret" ] && [[ "$name" == *KEY ]]; then
    tty_read keyfile "    Path to the private key file"
    keyfile="${keyfile/#\~/$HOME}"
    if [ ! -f "$keyfile" ]; then echo "    not found: $keyfile (skipped)"; return 0; fi
    gh secret set "$name" --repo "$REPO" "${envflag[@]}" < "$keyfile" && MISSING=$((MISSING - 1))
  elif [ "$kind" = "secret" ]; then
    tty_read val "    $name" "$default" -s
    [ -z "$val" ] && { echo "    empty (skipped)"; return 0; }
    gh secret set "$name" --repo "$REPO" "${envflag[@]}" --body "$val" && MISSING=$((MISSING - 1))
  else
    tty_read val "    $name" "$default"
    [ -z "$val" ] && { echo "    empty (skipped)"; return 0; }
    gh variable set "$name" --repo "$REPO" "${envflag[@]}" --body "$val" && MISSING=$((MISSING - 1))
  fi
}

check_settings() {
  if ! command -v gh >/dev/null; then echo "  gh CLI not found; can't check secrets/variables."; return 0; fi
  if ! gh auth status >/dev/null 2>&1; then echo "  gh is not logged in (gh auth login); can't check."; return 0; fi

  local repo_secrets repo_vars env_secrets env_vars
  repo_secrets="$(gh_names secret "$REPO")";  repo_vars="$(gh_names variable "$REPO")"

  if deploy_enabled; then
    check_deploy_settings
  else
    echo "  Deploy: skipped (NIGHTS_DEPLOY=off)"
  fi

  echo "  Renovate (repository):"
  REPO_NAMES_ALL="$repo_secrets"; ENV_NAMES_ALL=""
  check_item secret RENOVATE_APP_PRIVATE_KEY "" "" "the Renovate GitHub App's .pem"
  REPO_NAMES_ALL="$repo_vars"
  check_item variable RENOVATE_APP_CLIENT_ID "" "" "the Renovate GitHub App's Client ID"
  check_git_author
}

# Uses repo_secrets / repo_vars from check_settings.
check_deploy_settings() {
  # Deploy environment
  if gh api "repos/$REPO/environments/$DEPLOY_ENV" >/dev/null 2>&1; then
    echo "  ok       environment $DEPLOY_ENV"
  else
    echo "  missing  environment $DEPLOY_ENV"
    if [ "$CHECK_ONLY" != 1 ] && confirm "  Create environment '$DEPLOY_ENV'?" y; then
      gh api -X PUT "repos/$REPO/environments/$DEPLOY_ENV" >/dev/null && echo "  created  environment $DEPLOY_ENV"
    fi
  fi

  local env_secrets env_vars
  env_secrets="$(gh_names secret "$REPO" "$DEPLOY_ENV")"; env_vars="$(gh_names variable "$REPO" "$DEPLOY_ENV")"

  echo "  Deploy (environment '$DEPLOY_ENV' or repository):"
  REPO_NAMES_ALL="$repo_secrets"; ENV_NAMES_ALL="$env_secrets"
  check_item secret DEPLOY_HOST    "$DEPLOY_ENV" "$(ddev_env REMOTE_HOST)" "server hostname or IP"
  check_item secret DEPLOY_PATH    "$DEPLOY_ENV" "$(ddev_env REMOTE_ROOT)" "site checkout on the server"
  check_item secret DEPLOY_SSH_KEY "$DEPLOY_ENV" ""                         "private key whose .pub is in the server's authorized_keys"
  REPO_NAMES_ALL="$repo_vars"; ENV_NAMES_ALL="$env_vars"
  check_item variable DEPLOY_USER    "$DEPLOY_ENV" "$(ddev_env REMOTE_USER)" ""
  check_item variable DEPLOY_PORT    "$DEPLOY_ENV" "$(ddev_env REMOTE_PORT)" ""
  check_item variable DEPLOY_PHP_BIN "$DEPLOY_ENV" ""                       "DIRECTORY with the php binary, e.g. /usr/local/php84/bin (optional)"
  check_php_bin
}

check_git_author() {
  if ! grep -qx RENOVATE_GIT_AUTHOR <<<"$repo_vars"; then
    local slug="" id="" suggested=""
    echo "  missing  variable RENOVATE_GIT_AUTHOR (repository)"
    MISSING=$((MISSING + 1))
    if [ "$CHECK_ONLY" != 1 ] && confirm "  Set RENOVATE_GIT_AUTHOR now?" y; then
      tty_read slug "    Renovate app slug (e.g. nodlb-renovate)"
      if [ -n "$slug" ]; then
        id="$(gh api "users/${slug}%5Bbot%5D" -q .id 2>/dev/null || true)"
        [ -n "$id" ] && suggested="${slug}[bot] <${id}+${slug}[bot]@users.noreply.github.com>"
      fi
      local author; tty_read author "    RENOVATE_GIT_AUTHOR" "$suggested"
      [ -n "$author" ] && gh variable set RENOVATE_GIT_AUTHOR --repo "$REPO" --body "$author" && MISSING=$((MISSING - 1))
    fi
  else
    echo "  ok       variable RENOVATE_GIT_AUTHOR"
  fi
}

check_php_bin() {
  # A file path in DEPLOY_PHP_BIN is a common mistake: PATH needs the directory.
  # (`gh variable get --env` needs a newer gh; `list --json` works everywhere.)
  local phpbin q='.[] | select(.name=="DEPLOY_PHP_BIN") | .value'
  phpbin="$(gh variable list --repo "$REPO" --env "$DEPLOY_ENV" --json name,value -q "$q" 2>/dev/null || true)"
  [ -z "$phpbin" ] && phpbin="$(gh variable list --repo "$REPO" --json name,value -q "$q" 2>/dev/null || true)"
  if [[ "$phpbin" == */php ]]; then
    echo "  warning  DEPLOY_PHP_BIN is '$phpbin' - that's the binary, but it's added to PATH, so it must be"
    echo "           the directory ('${phpbin%/php}'). Until then the deploy uses the server's default php."
  fi
}

github_cmd() {
  CHECK_ONLY=0
  [ "${1:-}" = "--check" ] && CHECK_ONLY=1

  REPO="$(gh_repo)"
  if [ -z "$REPO" ]; then echo "No GitHub 'origin' remote found."; exit 1; fi
  local version; version="$(nights_version)"
  if [ -z "$version" ]; then echo "Can't read the installed ddev-nights version (.ddev/addon-metadata/nights/manifest.yaml)."; exit 1; fi
  if [ "$CHECK_ONLY" != 1 ] && [ ! -t 0 ] && [ ! -r /dev/tty ]; then CHECK_ONLY=1; fi

  echo "GitHub setup for $REPO (ddev-nights $version)"
  echo
  echo "Files:"
  PENDING=0
  write_files "$version"
  echo
  echo "Secrets and variables:"
  MISSING=0
  check_settings
  echo
  if [ "$PENDING" -gt 0 ]; then
    echo "$PENDING file(s) missing or different. Run 'ddev nights github' (without --check) to write them."
  fi
  if [ "$MISSING" -gt 0 ]; then
    echo "$MISSING setting(s) still missing. Run 'ddev nights github' again to set them, or set them in GitHub."
  elif [ "$PENDING" -eq 0 ]; then
    echo "All set. Commit .github/ and renovate.json; make sure the Renovate app is installed on $REPO."
  fi
  echo "Note: organization-level secrets/variables aren't visible here and may be reported as missing."
}

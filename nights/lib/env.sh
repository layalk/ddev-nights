# #ddev-generated
# `ddev nights env`: write the project's .env.example from the shared parts in
# .ddev/nights/env: base, plus redis/solr when those services are on.
# Sourced by commands/host/nights after nights/lib/github.sh (install_file).

env_cmd() {
  CHECK_ONLY=0
  [ "${1:-}" = "--check" ] && CHECK_ONLY=1
  local parts="base" p tmp
  addon_installed redis && parts="$parts redis"
  addon_installed solr && parts="$parts solr"

  tmp="$(mktemp)"
  {
    echo '#nights-managed: written by `ddev nights env`. Remove this line to customize this file.'
    for p in $parts; do grep -v '^#ddev-generated$' "${DDEV_DIR}/nights/env/$p.env"; done
  } > "$tmp"

  echo ".env.example ($parts):"
  PENDING=0
  install_file "${DDEV_APPROOT}/.env.example" "$tmp" managed
  rm -f "$tmp"
  if [ "$PENDING" -gt 0 ]; then
    echo "Run 'ddev nights env' (without --check) to write it."
  fi
}

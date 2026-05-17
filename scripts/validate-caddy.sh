#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

config="build/Caddyfile"
dry_run=0
host=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --config)
      config="${2:-}"
      [[ -n "$config" ]] || die "--config requires a value"
      shift 2
      ;;
    --host)
      host="${2:-}"
      [[ -n "$host" ]] || die "--host requires a value"
      shift 2
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
    -h|--help)
      printf 'Usage: validate-caddy.sh [--config build/Caddyfile] [--dry-run]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

if [[ "$dry_run" -eq 1 ]]; then
  [[ -n "$host" ]] && printf '# host: %s\n' "$host"
  printf 'caddy validate --config %s\n' "$config"
  exit 0
fi

require_file "$config"
command_exists caddy || die "caddy is not available"
caddy validate --config "$config"
log "Caddy config OK: $config"

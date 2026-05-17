#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

file=""
app=""
dry_run=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --file)
      file="${2:-}"
      [[ -n "$file" ]] || die "--file requires a value"
      shift 2
      ;;
    --app)
      app="${2:-}"
      [[ -n "$app" ]] || die "--app requires a value"
      shift 2
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
    -h|--help)
      printf 'Usage: healthcheck.sh [--file ducks.yml | --app <name>] [--dry-run]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

file="$(resolve_app_manifest "$app" "$file")"
require_file "$file"
url="$(yaml_get "$file" "healthcheck.url")"
timeout="$(yaml_get_optional "$file" "healthcheck.timeout_seconds" "10")"

if [[ "$dry_run" -eq 1 ]]; then
  printf 'curl -fsS --max-time %s %s\n' "$timeout" "$url"
  exit 0
fi

command_exists curl || die "curl is not available"
curl -fsS --max-time "$timeout" "$url" >/dev/null
log "healthcheck OK: $url"

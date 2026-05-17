#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

dry_run=0
url="${HEALTHCHECK_URL:-http://localhost:3000/health}"
timeout="${HEALTHCHECK_TIMEOUT:-10}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      dry_run=1
      shift
      ;;
    --url)
      url="${2:-}"
      [[ -n "$url" ]] || die "--url requires a value"
      shift 2
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

if [[ "$dry_run" -eq 1 ]]; then
  printf 'curl -fsS --max-time %s %s\n' "$timeout" "$url"
  exit 0
fi

command -v curl >/dev/null 2>&1 || die "curl is not available"
curl -fsS --max-time "$timeout" "$url" >/dev/null
log "healthcheck OK: $url"

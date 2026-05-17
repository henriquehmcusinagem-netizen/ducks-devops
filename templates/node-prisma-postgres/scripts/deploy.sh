#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

sha=""
dry_run=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --sha)
      sha="${2:-}"
      [[ -n "$sha" ]] || die "--sha requires a value"
      shift 2
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

[[ -n "$sha" ]] || die "--sha is required"
root="$(project_root)"
compose="$(compose_cmd || true)"
[[ -n "$compose" || "$dry_run" -eq 1 ]] || die "docker compose is not available"

export APP_IMAGE_TAG="$sha"

if [[ "$dry_run" -eq 1 ]]; then
  printf 'APP_IMAGE_TAG=%s %s -f %s/compose.yaml pull\n' "$APP_IMAGE_TAG" "${compose:-docker compose}" "$root"
  printf 'APP_IMAGE_TAG=%s %s -f %s/compose.yaml up -d --remove-orphans\n' "$APP_IMAGE_TAG" "${compose:-docker compose}" "$root"
  exit 0
fi

$compose -f "$root/compose.yaml" pull
$compose -f "$root/compose.yaml" up -d --remove-orphans
"$SCRIPT_DIR/healthcheck.sh"

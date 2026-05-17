#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

dry_run=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      dry_run=1
      shift
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

root="$(project_root)"
compose="$(compose_cmd || true)"
[[ -n "$compose" || "$dry_run" -eq 1 ]] || die "docker compose is not available"

if [[ "$dry_run" -eq 1 ]]; then
  printf '%s -f %s/compose.yaml run --rm app npm run prisma:migrate\n' "${compose:-docker compose}" "$root"
  exit 0
fi

$compose -f "$root/compose.yaml" run --rm app npm run prisma:migrate

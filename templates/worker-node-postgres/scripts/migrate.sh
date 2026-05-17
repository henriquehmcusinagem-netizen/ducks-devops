#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"
root="$(root_dir)"
compose="$(compose_cmd || true)"
if [[ "${1:-}" == "--dry-run" ]]; then
  printf '%s -f %s/compose.yaml run --rm worker npm run prisma:migrate\n' "${compose:-docker compose}" "$root"
  exit 0
fi
$compose -f "$root/compose.yaml" run --rm worker npm run prisma:migrate

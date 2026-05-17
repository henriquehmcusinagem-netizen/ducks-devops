#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"
root="$(root_dir)"
backup_dir="$root/.ducks/backups"
backup_file="$backup_dir/worker-node-postgres_$(date -u +%Y%m%dT%H%M%SZ).dump"
compose="$(compose_cmd || true)"
if [[ "${1:-}" == "--dry-run" ]]; then
  printf 'mkdir -p %s\n' "$backup_dir"
  printf '%s -f %s/compose.yaml exec -T postgres pg_dump -U app -d app -Fc > %s\n' "${compose:-docker compose}" "$root" "$backup_file"
  exit 0
fi
mkdir -p "$backup_dir"
$compose -f "$root/compose.yaml" exec -T postgres pg_dump -U app -d app -Fc > "$backup_file"

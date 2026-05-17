#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

dry_run=0
backup_dir=".ducks/backups"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      dry_run=1
      shift
      ;;
    --backup-dir)
      backup_dir="${2:-}"
      [[ -n "$backup_dir" ]] || die "--backup-dir requires a value"
      shift 2
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

root="$(project_root)"
compose="$(compose_cmd || true)"
[[ -n "$compose" || "$dry_run" -eq 1 ]] || die "docker compose is not available"
timestamp="$(date -u +%Y%m%dT%H%M%SZ)"
backup_path="$root/$backup_dir/node-prisma-postgres_${timestamp}.dump"

if [[ "$dry_run" -eq 1 ]]; then
  printf 'mkdir -p %s/%s\n' "$root" "$backup_dir"
  printf '%s -f %s/compose.yaml exec -T postgres pg_dump -U app -d app -Fc > %s\n' "${compose:-docker compose}" "$root" "$backup_path"
  exit 0
fi

mkdir -p "$root/$backup_dir"
$compose -f "$root/compose.yaml" exec -T postgres pg_dump -U app -d app -Fc > "$backup_path"
log "backup created: $backup_path"

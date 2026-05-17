#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

snapshot=""
backup_dir=".ducks/backups"
confirm=0
dry_run=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --snapshot)
      snapshot="${2:-}"
      [[ -n "$snapshot" ]] || die "--snapshot requires a value"
      shift 2
      ;;
    --backup-dir)
      backup_dir="${2:-}"
      [[ -n "$backup_dir" ]] || die "--backup-dir requires a value"
      shift 2
      ;;
    --confirm)
      confirm=1
      shift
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

[[ -n "$snapshot" ]] || die "--snapshot is required"
[[ "$confirm" -eq 1 ]] || die "restore requires --confirm"

root="$(project_root)"
if [[ "$snapshot" == "latest" ]]; then
  backup_file="$(find "$root/$backup_dir" -maxdepth 1 -type f -name 'node-prisma-postgres_*.dump' 2>/dev/null | sort | tail -n 1 || true)"
  if [[ -z "$backup_file" && "$dry_run" -eq 1 ]]; then
    backup_file="$root/$backup_dir/node-prisma-postgres_LATEST.dump"
  fi
else
  backup_file="$root/$backup_dir/$snapshot"
fi

[[ -n "$backup_file" ]] || die "backup not found: $snapshot"
compose="$(compose_cmd || true)"
[[ -n "$compose" || "$dry_run" -eq 1 ]] || die "docker compose is not available"

if [[ "$dry_run" -eq 1 ]]; then
  printf '%s -f %s/compose.yaml exec -T postgres pg_restore --clean --if-exists -U app -d app < %s\n' "${compose:-docker compose}" "$root" "$backup_file"
  exit 0
fi

[[ -f "$backup_file" ]] || die "backup file does not exist: $backup_file"
$compose -f "$root/compose.yaml" exec -T postgres pg_restore --clean --if-exists -U app -d app < "$backup_file"
log "restore complete"

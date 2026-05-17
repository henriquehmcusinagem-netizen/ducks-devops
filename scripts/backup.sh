#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

file="ducks.yml"
dry_run=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --file)
      file="${2:-}"
      [[ -n "$file" ]] || die "--file requires a value"
      shift 2
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
    -h|--help)
      printf 'Usage: backup.sh --file ducks.yml [--dry-run]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

require_file "$file"
app_slug="$(yaml_get "$file" "app.slug")"
compose_file="$(yaml_get "$file" "runtime.compose_file")"
compose_path="$(resolve_manifest_path "$file" "$compose_file")"
db_service="$(yaml_get "$file" "postgres.service")"
db_name="$(yaml_get "$file" "postgres.database")"
db_user="$(yaml_get "$file" "postgres.user")"
backup_dir_setting="$(yaml_get "$file" "backup.local_dir")"
restic_env="$(yaml_get_optional "$file" "backup.restic_env")"
backup_dir="$(resolve_manifest_path "$file" "$backup_dir_setting")"
timestamp="$(date -u +%Y%m%dT%H%M%SZ)"
backup_file="$backup_dir/${app_slug}_${timestamp}.dump"

compose="$(compose_cmd || true)"
[[ -n "$compose" || "$dry_run" -eq 1 ]] || die "docker compose is not available"

if [[ "$dry_run" -eq 1 ]]; then
  log "dry-run backup for $app_slug"
  printf 'mkdir -p %s\n' "$backup_dir"
  printf '%s -f %s exec -T %s pg_dump -U %s -d %s -Fc > %s\n' "${compose:-docker compose}" "$compose_path" "$db_service" "$db_user" "$db_name" "$backup_file"
  [[ -n "$restic_env" ]] && printf 'RESTIC env: %s; restic backup %s\n' "$restic_env" "$backup_file"
  exit 0
fi

mkdir -p "$backup_dir"
log "creating postgres backup: $backup_file"
$compose -f "$compose_path" exec -T "$db_service" pg_dump -U "$db_user" -d "$db_name" -Fc > "$backup_file"

if [[ -n "$restic_env" ]]; then
  require_file "$restic_env"
  command_exists restic || die "restic is not available"
  # shellcheck disable=SC1090
  source "$restic_env"
  restic backup "$backup_file"
fi

log "backup complete: $backup_file"

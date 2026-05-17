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
      printf 'Usage: backup.sh [--file ducks.yml | --app <name>] [--dry-run]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

file="$(resolve_app_manifest "$app" "$file")"
require_file "$file"
app_slug="$(yaml_get "$file" "app.slug")"
postgres_enabled="$(yaml_get_optional "$file" "postgres.enabled" "true")"
compose_file="$(yaml_get "$file" "runtime.compose_file")"
compose_path="$(resolve_manifest_path "$file" "$compose_file")"
backup_dir_setting="$(yaml_get "$file" "backup.local_dir")"
restic_env="$(yaml_get_optional "$file" "backup.restic_env")"
keep_daily="$(yaml_get_optional "$file" "backup.retention.daily" "7")"
keep_weekly="$(yaml_get_optional "$file" "backup.retention.weekly" "4")"
keep_monthly="$(yaml_get_optional "$file" "backup.retention.monthly" "6")"
backup_dir="$(resolve_manifest_path "$file" "$backup_dir_setting")"
timestamp="$(date -u +%Y%m%dT%H%M%SZ)"
backup_file="$backup_dir/${app_slug}_${timestamp}.dump"

if [[ "$postgres_enabled" == "false" ]]; then
  app_dir="$(manifest_dir "$file")"
  if [[ "$dry_run" -eq 1 ]]; then
    log "dry-run file backup for $app_slug"
    if [[ -n "$restic_env" ]]; then
      printf 'RESTIC env: %s; restic backup --tag %s %s\n' "$restic_env" "$app_slug" "$app_dir"
      printf 'RESTIC env: %s; restic forget --tag %s --keep-daily %s --keep-weekly %s --keep-monthly %s --prune\n' "$restic_env" "$app_slug" "$keep_daily" "$keep_weekly" "$keep_monthly"
    else
      printf '# no postgres and no restic_env configured; nothing to back up\n'
    fi
    exit 0
  fi
  if [[ -n "$restic_env" ]]; then
    require_file "$restic_env"
    command_exists restic || die "restic is not available"
    # shellcheck disable=SC1090
    source "$restic_env"
    restic backup --tag "$app_slug" "$app_dir"
    restic forget --tag "$app_slug" --keep-daily "$keep_daily" --keep-weekly "$keep_weekly" --keep-monthly "$keep_monthly" --prune
  else
    log "no postgres and no restic_env configured; nothing to back up"
  fi
  exit 0
fi

db_service="$(yaml_get "$file" "postgres.service")"
db_name="$(yaml_get "$file" "postgres.database")"
db_user="$(yaml_get "$file" "postgres.user")"

compose="$(compose_cmd || true)"
[[ -n "$compose" || "$dry_run" -eq 1 ]] || die "docker compose is not available"

if [[ "$dry_run" -eq 1 ]]; then
  log "dry-run backup for $app_slug"
  printf 'mkdir -p %s\n' "$backup_dir"
  printf '%s -f %s exec -T %s pg_dump -U %s -d %s -Fc > %s\n' "${compose:-docker compose}" "$compose_path" "$db_service" "$db_user" "$db_name" "$backup_file"
  if [[ -n "$restic_env" ]]; then
    printf 'RESTIC env: %s; restic backup --tag %s %s\n' "$restic_env" "$app_slug" "$backup_file"
    printf 'RESTIC env: %s; restic forget --tag %s --keep-daily %s --keep-weekly %s --keep-monthly %s --prune\n' "$restic_env" "$app_slug" "$keep_daily" "$keep_weekly" "$keep_monthly"
  fi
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
  restic backup --tag "$app_slug" "$backup_file"
  restic forget --tag "$app_slug" --keep-daily "$keep_daily" --keep-weekly "$keep_weekly" --keep-monthly "$keep_monthly" --prune
fi

log "backup complete: $backup_file"

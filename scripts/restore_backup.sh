#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

file=""
app=""
snapshot=""
confirm=0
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
    --snapshot)
      snapshot="${2:-}"
      [[ -n "$snapshot" ]] || die "--snapshot requires a value"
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
    -h|--help)
      printf 'Usage: restore_backup.sh [--file ducks.yml | --app <name>] --snapshot <id|latest> --confirm [--dry-run]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

file="$(resolve_app_manifest "$app" "$file")"
require_file "$file"
[[ -n "$snapshot" ]] || die "--snapshot is required"
[[ "$confirm" -eq 1 ]] || die "restore requires --confirm"

app_slug="$(yaml_get "$file" "app.slug")"
postgres_enabled="$(yaml_get_optional "$file" "postgres.enabled" "true")"
compose_file="$(yaml_get "$file" "runtime.compose_file")"
compose_path="$(resolve_manifest_path "$file" "$compose_file")"
backup_dir_setting="$(yaml_get "$file" "backup.local_dir")"
backup_dir="$(resolve_manifest_path "$file" "$backup_dir_setting")"
restic_env="$(yaml_get_optional "$file" "backup.restic_env")"

if [[ "$postgres_enabled" == "false" ]]; then
  if [[ "$dry_run" -eq 1 ]]; then
    log "dry-run file restore for $app_slug"
    if [[ -n "$restic_env" ]]; then
      printf 'RESTIC env: %s; restic restore %s --target /tmp/ducks-restore-%s --tag %s\n' "$restic_env" "$snapshot" "$app_slug" "$app_slug"
    else
      printf '# no postgres and no restic_env configured; nothing to restore\n'
    fi
    exit 0
  fi
  [[ -n "$restic_env" ]] || die "no postgres and no restic_env configured; nothing to restore"
  require_file "$restic_env"
  command_exists restic || die "restic is not available"
  # shellcheck disable=SC1090
  source "$restic_env"
  restic restore "$snapshot" --target "/tmp/ducks-restore-$app_slug" --tag "$app_slug"
  log "file restore complete in /tmp/ducks-restore-$app_slug"
  exit 0
fi

db_service="$(yaml_get "$file" "postgres.service")"
db_name="$(yaml_get "$file" "postgres.database")"
db_user="$(yaml_get "$file" "postgres.user")"

if [[ "$snapshot" == "latest" ]]; then
  backup_file="$(find "$backup_dir" -maxdepth 1 -type f -name "${app_slug}_*.dump" 2>/dev/null | sort | tail -n 1 || true)"
  if [[ -z "$backup_file" && "$dry_run" -eq 1 ]]; then
    backup_file="$backup_dir/${app_slug}_LATEST.dump"
  fi
else
  backup_file="$backup_dir/$snapshot"
fi

[[ -n "$backup_file" ]] || die "no backup file found for snapshot: $snapshot"

compose="$(compose_cmd || true)"
[[ -n "$compose" || "$dry_run" -eq 1 ]] || die "docker compose is not available"

if [[ "$dry_run" -eq 1 ]]; then
  log "dry-run restore for $app_slug"
  if [[ ! -f "$backup_file" && -n "$restic_env" ]]; then
    printf 'RESTIC env: %s; restic restore %s --target /tmp/ducks-restore-%s --tag %s\n' "$restic_env" "$snapshot" "$app_slug" "$app_slug"
    printf '# then find latest %s_*.dump inside /tmp/ducks-restore-%s\n' "$app_slug" "$app_slug"
  fi
  printf '%s -f %s exec -T %s pg_restore --clean --if-exists -U %s -d %s < %s\n' "${compose:-docker compose}" "$compose_path" "$db_service" "$db_user" "$db_name" "$backup_file"
  exit 0
fi

if [[ ! -f "$backup_file" && -n "$restic_env" ]]; then
  require_file "$restic_env"
  command_exists restic || die "restic is not available"
  restore_dir="/tmp/ducks-restore-$app_slug"
  rm -rf "$restore_dir"
  mkdir -p "$restore_dir"
  # shellcheck disable=SC1090
  source "$restic_env"
  restic restore "$snapshot" --target "$restore_dir" --tag "$app_slug"
  backup_file="$(find "$restore_dir" -type f -name "${app_slug}_*.dump" | sort | tail -n 1 || true)"
fi

require_file "$backup_file"
log "restoring $app_slug from $backup_file"
$compose -f "$compose_path" exec -T "$db_service" pg_restore --clean --if-exists -U "$db_user" -d "$db_name" < "$backup_file"
log "restore complete"

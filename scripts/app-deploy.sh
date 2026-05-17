#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

file=""
app=""
sha=""
dry_run=0
skip_migrate=0
skip_backup=0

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
    --sha)
      sha="${2:-}"
      [[ -n "$sha" ]] || die "--sha requires a value"
      shift 2
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
    --skip-migrate)
      skip_migrate=1
      shift
      ;;
    --skip-backup)
      skip_backup=1
      shift
      ;;
    -h|--help)
      printf 'Usage: app-deploy.sh [--file ducks.yml | --app <name>] --sha <sha> [--dry-run]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

file="$(resolve_app_manifest "$app" "$file")"
require_file "$file"
[[ -n "$sha" ]] || die "--sha is required"

app_slug="$(yaml_get "$file" "app.slug")"
compose_file="$(yaml_get "$file" "runtime.compose_file")"
compose_path="$(resolve_manifest_path "$file" "$compose_file")"
db_service="$(yaml_get_optional "$file" "postgres.service")"
backup_before_migrate="$(yaml_get_optional "$file" "deploy.backup_before_migrate" "false")"
migrate_script="$(yaml_get_optional "$file" "scripts.migrate")"
require_file "$compose_path"

compose="$(compose_cmd || true)"
[[ -n "$compose" || "$dry_run" -eq 1 ]] || die "docker compose is not available"

export APP_IMAGE_TAG="$sha"
export COMPOSE_PROJECT_NAME="$app_slug"

if [[ "$dry_run" -eq 1 ]]; then
  log "dry-run deploy for $app_slug"
  printf 'COMPOSE_PROJECT_NAME=%s APP_IMAGE_TAG=%s %s -f %s pull\n' "$COMPOSE_PROJECT_NAME" "$APP_IMAGE_TAG" "${compose:-docker compose}" "$compose_path"
  if [[ "$backup_before_migrate" == "true" && "$skip_backup" -eq 0 ]]; then
    printf '%s/backup.sh --file %s --dry-run\n' "$SCRIPT_DIR" "$file"
  fi
  if [[ -n "$db_service" && "$skip_migrate" -eq 0 && -n "$migrate_script" ]]; then
    printf 'COMPOSE_PROJECT_NAME=%s APP_IMAGE_TAG=%s %s -f %s up -d %s\n' "$COMPOSE_PROJECT_NAME" "$APP_IMAGE_TAG" "${compose:-docker compose}" "$compose_path" "$db_service"
    printf '%s/app-migrate.sh --file %s --dry-run\n' "$SCRIPT_DIR" "$file"
  fi
  printf 'COMPOSE_PROJECT_NAME=%s APP_IMAGE_TAG=%s %s -f %s up -d --remove-orphans\n' "$COMPOSE_PROJECT_NAME" "$APP_IMAGE_TAG" "${compose:-docker compose}" "$compose_path"
  exit 0
fi

log "deploying $app_slug at $sha"
$compose -f "$compose_path" pull
if [[ "$backup_before_migrate" == "true" && "$skip_backup" -eq 0 ]]; then
  "$SCRIPT_DIR/backup.sh" --file "$file"
fi
if [[ -n "$db_service" && "$skip_migrate" -eq 0 && -n "$migrate_script" ]]; then
  $compose -f "$compose_path" up -d "$db_service"
  "$SCRIPT_DIR/app-migrate.sh" --file "$file"
fi
$compose -f "$compose_path" up -d --remove-orphans
"$SCRIPT_DIR/healthcheck.sh" --file "$file"

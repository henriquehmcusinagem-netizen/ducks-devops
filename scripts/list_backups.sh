#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

file=""
app=""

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
    -h|--help)
      printf 'Usage: list_backups.sh [--file ducks.yml | --app <name>]\n'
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
backup_dir_setting="$(yaml_get "$file" "backup.local_dir")"
backup_dir="$(resolve_manifest_path "$file" "$backup_dir_setting")"
restic_env="$(yaml_get_optional "$file" "backup.restic_env")"

log "local backups for $app_slug in $backup_dir"
if [[ -d "$backup_dir" ]]; then
  find "$backup_dir" -maxdepth 1 -type f -name "${app_slug}_*.dump" -printf '%f\n' | sort
else
  log "backup directory does not exist"
fi

if [[ -n "$restic_env" && -f "$restic_env" ]]; then
  if command_exists restic; then
    # shellcheck disable=SC1090
    source "$restic_env"
    restic snapshots --tag "$app_slug" || true
  else
    log "restic not available; skipped remote snapshots"
  fi
fi

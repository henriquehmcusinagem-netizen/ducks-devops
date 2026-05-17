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
      printf 'Usage: app-migrate.sh [--file ducks.yml | --app <name>] [--dry-run]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

file="$(resolve_app_manifest "$app" "$file")"
require_file "$file"
script_path="$(yaml_get_optional "$file" "scripts.migrate")"
if [[ -n "$script_path" ]]; then
  resolved="$(resolve_manifest_path "$file" "$script_path")"
  require_file "$resolved"
  if [[ "$dry_run" -eq 1 ]]; then
    "$resolved" --dry-run
  else
    "$resolved"
  fi
  exit 0
fi

compose_file="$(yaml_get "$file" "runtime.compose_file")"
compose_path="$(resolve_manifest_path "$file" "$compose_file")"
service="$(yaml_get "$file" "runtime.service")"
compose="$(compose_cmd || true)"
[[ -n "$compose" || "$dry_run" -eq 1 ]] || die "docker compose is not available"

if [[ "$dry_run" -eq 1 ]]; then
  printf '%s -f %s run --rm %s npm run prisma:migrate\n' "${compose:-docker compose}" "$compose_path" "$service"
  exit 0
fi

$compose -f "$compose_path" run --rm "$service" npm run prisma:migrate

#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

file=""
app=""
service=""
tail_lines="200"
follow=0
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
    --service)
      service="${2:-}"
      [[ -n "$service" ]] || die "--service requires a value"
      shift 2
      ;;
    --tail)
      tail_lines="${2:-}"
      [[ -n "$tail_lines" ]] || die "--tail requires a value"
      shift 2
      ;;
    --follow|-f)
      follow=1
      shift
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
    -h|--help)
      printf 'Usage: app-logs.sh [--file ducks.yml | --app <name>] [--service app] [--tail 200] [--follow] [--dry-run]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

file="$(resolve_app_manifest "$app" "$file")"
require_file "$file"
[[ -n "$service" ]] || service="$(yaml_get "$file" "runtime.service")"
compose_file="$(yaml_get "$file" "runtime.compose_file")"
compose_path="$(resolve_manifest_path "$file" "$compose_file")"
compose="$(compose_cmd || true)"
[[ -n "$compose" || "$dry_run" -eq 1 ]] || die "docker compose is not available"

if [[ "$dry_run" -eq 1 ]]; then
  printf '%s -f %s logs --tail=%s' "${compose:-docker compose}" "$compose_path" "$tail_lines"
  [[ "$follow" -eq 1 ]] && printf ' -f'
  printf ' %s' "$service"
  printf '\n'
  exit 0
fi

if [[ "$follow" -eq 1 ]]; then
  $compose -f "$compose_path" logs "--tail=$tail_lines" -f "$service"
else
  $compose -f "$compose_path" logs "--tail=$tail_lines" "$service"
fi

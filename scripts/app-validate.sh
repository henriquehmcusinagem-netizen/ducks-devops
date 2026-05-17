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
      printf 'Usage: app-validate.sh [--file ducks.yml | --app <name>]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

file="$(resolve_app_manifest "$app" "$file")"
require_file "$file"
app_dir="$(manifest_dir "$file")"

required_keys=(
  "version"
  "app.name"
  "app.slug"
  "app.domain"
  "deploy.host"
  "runtime.compose_file"
  "runtime.service"
  "runtime.image"
  "runtime.port"
  "backup.local_dir"
  "healthcheck.url"
)

for key in "${required_keys[@]}"; do
  value="$(yaml_get_optional "$file" "$key")"
  [[ -n "$value" ]] || die "missing required key in $file: $key"
done

postgres_enabled="$(yaml_get_optional "$file" "postgres.enabled" "true")"
if [[ "$postgres_enabled" != "false" ]]; then
  for key in "postgres.service" "postgres.database" "postgres.user"; do
    value="$(yaml_get_optional "$file" "$key")"
    [[ -n "$value" ]] || die "missing required key in $file: $key"
  done
fi

compose_file="$(yaml_get "$file" "runtime.compose_file")"
compose_path="$(resolve_manifest_path "$file" "$compose_file")"
require_file "$compose_path"

for script_key in deploy migrate backup restore list_backups healthcheck; do
  script_path="$(yaml_get_optional "$file" "scripts.$script_key")"
  if [[ -n "$script_path" ]]; then
    resolved="$(resolve_manifest_path "$file" "$script_path")"
    require_file "$resolved"
  fi
done

[[ -f "$app_dir/.env" ]] && die "real .env file must not be committed or validated in repo: $app_dir/.env"

if command_exists ruby; then
  ruby -e 'require "yaml"; YAML.load_file(ARGV.fetch(0)); YAML.load_file(ARGV.fetch(1))' "$file" "$compose_path" >/dev/null
elif command_exists python3; then
  python3 - "$file" "$compose_path" <<'PY'
import sys
try:
    import yaml
except Exception:
    sys.exit(0)
for path in sys.argv[1:]:
    with open(path, "r", encoding="utf-8") as fh:
        yaml.safe_load(fh)
PY
else
  log "ruby/python yaml parser not found; skipped strict YAML parse"
fi

log "manifest OK: $file"

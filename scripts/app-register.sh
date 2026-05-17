#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

file="ducks.yml"
apps_file="infra/apps.yml"
hosts_file="infra/hosts.yml"
dry_run=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --file)
      file="${2:-}"
      [[ -n "$file" ]] || die "--file requires a value"
      shift 2
      ;;
    --apps)
      apps_file="${2:-}"
      [[ -n "$apps_file" ]] || die "--apps requires a value"
      shift 2
      ;;
    --hosts)
      hosts_file="${2:-}"
      [[ -n "$hosts_file" ]] || die "--hosts requires a value"
      shift 2
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
    -h|--help)
      printf 'Usage: app-register.sh --file ducks.yml [--apps infra/apps.yml] [--hosts infra/hosts.yml] [--dry-run]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

require_file "$file"
require_file "$hosts_file"

app_slug="$(yaml_get "$file" "app.slug")"
domain="$(yaml_get "$file" "app.domain")"
host="$(yaml_get "$file" "deploy.host")"
service="$(yaml_get "$file" "runtime.service")"
port="$(yaml_get "$file" "runtime.port")"
upstream="$(yaml_get_optional "$file" "routing.upstream")"
public="$(yaml_get_optional "$file" "routing.public" "true")"

grep -Eq "^[[:space:]]*-[[:space:]]*name:[[:space:]]*['\"]?$host['\"]?[[:space:]]*$" "$hosts_file" || die "host not found in $hosts_file: $host"

if [[ "$public" == "false" ]]; then
  log "app has routing.public=false; no public Caddy route will be registered"
  exit 0
fi

if [[ -z "$upstream" ]]; then
  if [[ "$host" == "vps" ]]; then
    upstream="http://${app_slug}-${service}-1:${port}"
  else
    upstream="$(
      awk -v host="$host" '
        /^[[:space:]]*-[[:space:]]*name:/ {
          in_host = ($0 ~ "name:[[:space:]]*[\"'\'']?" host "[\"'\'']?[[:space:]]*$")
        }
        in_host && /^[[:space:]]*caddy_local_url:/ {
          sub(/^[^:]+:[[:space:]]*/, "", $0)
          gsub(/["'\'']/, "", $0)
          print $0
          exit
        }
      ' "$hosts_file"
    )"
    [[ -n "$upstream" ]] || die "missing caddy_local_url for host: $host"
  fi
fi

if [[ -f "$apps_file" ]] && grep -Eq "domain:[[:space:]]*['\"]?$domain['\"]?[[:space:]]*$" "$apps_file"; then
  log "app route already registered: $domain"
  exit 0
fi

if [[ "$dry_run" -eq 1 ]]; then
  log "dry-run register app route"
  printf 'apps file: %s\n' "$apps_file"
  printf -- '- name: %s\n  domain: %s\n  host: %s\n  upstream: %s\n  public: %s\n' "$app_slug" "$domain" "$host" "$upstream" "$public"
  exit 0
fi

if [[ ! -f "$apps_file" ]]; then
  mkdir -p "$(dirname "$apps_file")"
  printf 'apps:\n' > "$apps_file"
fi

{
  printf '\n'
  printf '  - name: %s\n' "$app_slug"
  printf '    domain: %s\n' "$domain"
  printf '    host: %s\n' "$host"
  printf '    upstream: %s\n' "$upstream"
  printf '    public: %s\n' "$public"
} >> "$apps_file"

log "registered app route: $domain -> $upstream"

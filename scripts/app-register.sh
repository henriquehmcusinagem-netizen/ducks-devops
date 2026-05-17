#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

file=""
app=""
apps_file="infra/apps.yml"
hosts_file="infra/hosts.yml"
register_dns=0
dns_target=""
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
    --register-dns)
      register_dns=1
      shift
      ;;
    --dns-target)
      dns_target="${2:-}"
      [[ -n "$dns_target" ]] || die "--dns-target requires a value"
      shift 2
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
    -h|--help)
      printf 'Usage: app-register.sh [--file ducks.yml | --app <name>] [--apps infra/apps.yml] [--hosts infra/hosts.yml] [--register-dns] [--dns-target <ip-or-cname>] [--dry-run]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

file="$(resolve_app_manifest "$app" "$file")"
require_file "$file"
require_file "$hosts_file"

app_slug="$(yaml_get "$file" "app.slug")"
domain="$(yaml_get "$file" "app.domain")"
host="$(yaml_get "$file" "deploy.host")"
service="$(yaml_get "$file" "runtime.service")"
port="$(yaml_get "$file" "runtime.port")"
upstream="$(yaml_get_optional "$file" "routing.upstream")"
public="$(yaml_get_optional "$file" "routing.public" "true")"

host_exists "$hosts_file" "$host" || die "host not found in $hosts_file: $host"

if [[ "$public" == "false" ]]; then
  log "app has routing.public=false; no public Caddy route will be registered"
  exit 0
fi

if [[ -z "$upstream" ]]; then
  if [[ "$host" == "vps" ]]; then
    upstream="http://${app_slug}-${service}-1:${port}"
  else
    upstream="$(yaml_host_get "$hosts_file" "$host" "caddy_local_url")"
    if [[ -z "$upstream" ]]; then
      host_address="$(yaml_host_get "$hosts_file" "$host" "tailnet_ip")"
      local_port="$(yaml_host_get "$hosts_file" "$host" "caddy.local_port" "8080")"
      [[ -n "$host_address" ]] || host_address="$(yaml_host_get "$hosts_file" "$host" "address")"
      [[ -n "$host_address" ]] || die "missing tailnet_ip/address for host: $host"
      upstream="http://${host_address}:${local_port}"
    fi
  fi
fi

if [[ "$register_dns" -eq 1 && -z "$dns_target" ]]; then
  dns_target="$(yaml_host_get "$hosts_file" "vps" "public_ip")"
  [[ -n "$dns_target" && "$dns_target" != "IP_PUBLICO_DA_VPS" ]] || die "--register-dns requires --dns-target or infra/hosts.yml hosts.vps.public_ip"
fi

if [[ -f "$apps_file" ]] && grep -Eq "domain:[[:space:]]*['\"]?$domain['\"]?[[:space:]]*$" "$apps_file"; then
  log "app route already registered: $domain"
  exit 0
fi

if [[ "$dry_run" -eq 1 ]]; then
  log "dry-run register app route"
  printf 'apps file: %s\n' "$apps_file"
  printf -- '- name: %s\n  domain: %s\n  host: %s\n  upstream: %s\n  public: %s\n' "$app_slug" "$domain" "$host" "$upstream" "$public"
  if [[ "$register_dns" -eq 1 ]]; then
    printf '%s/register_domain.sh --domain %s --target %s --dry-run\n' "$SCRIPT_DIR" "$domain" "$dns_target"
  fi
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

if [[ "$register_dns" -eq 1 ]]; then
  "$SCRIPT_DIR/register_domain.sh" --domain "$domain" --target "$dns_target"
fi

log "registered app route: $domain -> $upstream"

#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

domain=""
target=""
record_type=""
proxied="false"
ttl="1"
provider="cloudflare"
dry_run=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --domain)
      domain="${2:-}"
      [[ -n "$domain" ]] || die "--domain requires a value"
      shift 2
      ;;
    --target)
      target="${2:-}"
      [[ -n "$target" ]] || die "--target requires a value"
      shift 2
      ;;
    --type)
      record_type="${2:-}"
      [[ -n "$record_type" ]] || die "--type requires a value"
      shift 2
      ;;
    --proxied)
      proxied="${2:-}"
      [[ -n "$proxied" ]] || die "--proxied requires a value"
      shift 2
      ;;
    --ttl)
      ttl="${2:-}"
      [[ -n "$ttl" ]] || die "--ttl requires a value"
      shift 2
      ;;
    --provider)
      provider="${2:-}"
      [[ -n "$provider" ]] || die "--provider requires a value"
      shift 2
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
    -h|--help)
      printf 'Usage: register_domain.sh --domain app.example.com --target <ip-or-cname> [--type A|AAAA|CNAME] [--proxied true|false] [--ttl 1] [--provider cloudflare] [--dry-run]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

[[ -n "$domain" ]] || die "--domain is required"
[[ -n "$target" ]] || die "--target is required"

if [[ -z "$record_type" ]]; then
  if [[ "$target" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    record_type="A"
  elif [[ "$target" == *:* ]]; then
    record_type="AAAA"
  else
    record_type="CNAME"
  fi
fi

if [[ "$dry_run" -eq 1 ]]; then
  log "dry-run domain registration via $provider: $domain $record_type -> $target proxied=$proxied ttl=$ttl"
  exit 0
fi

[[ "$provider" == "cloudflare" ]] || die "unsupported DNS provider: $provider"
command_exists curl || die "curl is not available"
command_exists python3 || die "python3 is required to build Cloudflare JSON safely"

token="${CLOUDFLARE_API_TOKEN:-}"
zone_id="${CLOUDFLARE_ZONE_ID:-}"
[[ -n "$token" ]] || die "CLOUDFLARE_API_TOKEN is required"
[[ -n "$zone_id" ]] || die "CLOUDFLARE_ZONE_ID is required"

api_base="https://api.cloudflare.com/client/v4/zones/$zone_id/dns_records"
record_json="$(
  python3 - "$record_type" "$domain" "$target" "$ttl" "$proxied" <<'PY'
import json
import sys

record_type, name, content, ttl, proxied = sys.argv[1:6]
print(json.dumps({
    "type": record_type,
    "name": name,
    "content": content,
    "ttl": int(ttl),
    "proxied": proxied.lower() == "true",
}))
PY
)"

existing_response="$(
  curl -fsS \
    -H "Authorization: Bearer $token" \
    -H "Content-Type: application/json" \
    "$api_base?type=$record_type&name=$domain"
)"

record_id="$(
  printf '%s' "$existing_response" | python3 -c '
import json
import sys

data = json.load(sys.stdin)
result = data.get("result") or []
print(result[0].get("id", "") if result else "")
)'
)"

if [[ -n "$record_id" ]]; then
  curl -fsS -X PUT \
    -H "Authorization: Bearer $token" \
    -H "Content-Type: application/json" \
    --data "$record_json" \
    "$api_base/$record_id" >/dev/null
  log "updated Cloudflare DNS record: $domain $record_type -> $target"
else
  curl -fsS -X POST \
    -H "Authorization: Bearer $token" \
    -H "Content-Type: application/json" \
    --data "$record_json" \
    "$api_base" >/dev/null
  log "created Cloudflare DNS record: $domain $record_type -> $target"
fi

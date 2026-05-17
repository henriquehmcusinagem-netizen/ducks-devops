#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

domain=""
target=""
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
    --dry-run)
      dry_run=1
      shift
      ;;
    -h|--help)
      printf 'Usage: register_domain.sh --domain app.example.com --target <ip-or-cname> [--dry-run]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

[[ -n "$domain" ]] || die "--domain is required"
[[ -n "$target" ]] || die "--target is required"

if [[ "$dry_run" -eq 1 ]]; then
  log "dry-run domain registration: $domain -> $target"
  exit 0
fi

die "DNS provider integration is intentionally not enabled; use wildcard DNS or implement provider-specific API here"

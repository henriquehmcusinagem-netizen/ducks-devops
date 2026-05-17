#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

host=""
hosts_file="infra/hosts.yml"
dry_run=0
confirm=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --host)
      host="${2:-}"
      [[ -n "$host" ]] || die "--host requires a value"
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
    --confirm)
      confirm=1
      shift
      ;;
    -h|--help)
      printf 'Usage: host-bootstrap.sh --host <name> [--hosts infra/hosts.yml] [--dry-run] [--confirm]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

[[ -n "$host" ]] || die "--host is required"
require_file "$hosts_file"
grep -Eq "^[[:space:]]*-[[:space:]]*name:[[:space:]]*['\"]?$host['\"]?[[:space:]]*$" "$hosts_file" || die "host not found in $hosts_file: $host"

commands=(
  "install docker engine and compose plugin"
  "create /opt/ducks, /srv/apps, /etc/ducks, /var/backups/ducks and /var/lib/ducks"
  "create local Docker networks: caddy and monitoring"
  "install caddy when host needs local routing"
  "install restic and configure backup env files"
  "install node_exporter, cAdvisor, postgres_exporter and alloy"
  "validate tailscale/headscale connectivity"
)

if [[ "$dry_run" -eq 1 ]]; then
  log "dry-run bootstrap plan for host: $host"
  for item in "${commands[@]}"; do
    printf '%s\n' "- $item"
  done
  exit 0
fi

[[ "$confirm" -eq 1 ]] || die "host bootstrap without --dry-run requires --confirm"
die "real remote bootstrap is intentionally not implemented in this repo version; use docs/bootstrap.md as the runbook"

#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

host=""
hosts_file="infra/hosts.yml"
dry_run=0
confirm=0
local_mode=0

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
    --local)
      local_mode=1
      shift
      ;;
    -h|--help)
      printf 'Usage: host-bootstrap.sh --host <name> [--hosts infra/hosts.yml] [--dry-run] [--confirm] [--local]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

[[ -n "$host" ]] || die "--host is required"
require_file "$hosts_file"
host_exists "$hosts_file" "$host" || die "host not found in $hosts_file: $host"

ssh_user="$(yaml_host_get "$hosts_file" "$host" "ssh_user" "deploy")"
host_address="$(yaml_host_get "$hosts_file" "$host" "tailnet_ip")"
[[ -n "$host_address" ]] || host_address="$(yaml_host_get "$hosts_file" "$host" "address")"
apps_root="$(yaml_host_get "$hosts_file" "$host" "apps_root" "/srv/apps")"
local_port="$(yaml_host_get "$hosts_file" "$host" "caddy.local_port" "8080")"
caddy_edge="$(yaml_host_get "$hosts_file" "$host" "caddy.edge" "false")"
repo_url="${DUCKS_DEVOPS_REPO:-https://github.com/henriquehmcusinagem-netizen/ducks-devops.git}"
[[ -n "$host_address" ]] || die "missing tailnet_ip/address for host: $host"

bootstrap_script="$(
  cat <<'REMOTE'
set -euo pipefail

: "${APPS_ROOT:=/srv/apps}"
: "${CADDY_LOCAL_PORT:=8080}"
: "${CADDY_EDGE:=false}"
: "${DUCKS_DEVOPS_REPO:=https://github.com/henriquehmcusinagem-netizen/ducks-devops.git}"

if command -v apt-get >/dev/null 2>&1; then
  sudo apt-get update
  sudo apt-get install -y ca-certificates curl git gnupg openssh-client rsync restic caddy docker.io docker-compose-plugin
elif command -v dnf >/dev/null 2>&1; then
  sudo dnf install -y ca-certificates curl git gnupg openssh-clients rsync restic caddy docker docker-compose-plugin
  sudo systemctl enable --now docker
else
  echo "Unsupported package manager; install Docker, Compose, Caddy and restic manually" >&2
  exit 1
fi

sudo install -d -m 0755 /opt/ducks/bin /opt/ducks/config /opt/ducks/scripts "$APPS_ROOT" /etc/ducks /var/backups/ducks /var/lib/ducks/state /var/lib/ducks/logs

if getent group docker >/dev/null 2>&1; then
  sudo usermod -aG docker "$USER" || true
fi

sudo systemctl enable --now docker || true
sudo systemctl enable --now caddy || true

docker network create caddy >/dev/null 2>&1 || true
docker network create monitoring >/dev/null 2>&1 || true

if [ -d /opt/ducks/repo/.git ]; then
  sudo git -C /opt/ducks/repo pull --ff-only
else
  sudo rm -rf /opt/ducks/repo
  sudo git clone "$DUCKS_DEVOPS_REPO" /opt/ducks/repo
fi
sudo ln -sf /opt/ducks/repo/bin/ducksctl /opt/ducks/bin/ducksctl
sudo chmod +x /opt/ducks/repo/bin/ducksctl /opt/ducks/repo/scripts/*.sh || true

printf 'Ducks host bootstrap complete: apps_root=%s caddy_local_port=%s caddy_edge=%s\n' "$APPS_ROOT" "$CADDY_LOCAL_PORT" "$CADDY_EDGE"
REMOTE
)"

if [[ "$dry_run" -eq 1 ]]; then
  log "dry-run bootstrap for host: $host"
  printf 'target: %s@%s\n' "$ssh_user" "$host_address"
  printf 'APPS_ROOT=%s CADDY_LOCAL_PORT=%s CADDY_EDGE=%s DUCKS_DEVOPS_REPO=%s bash -s <<'\''REMOTE'\''\n' "$apps_root" "$local_port" "$caddy_edge" "$repo_url"
  printf '%s\n' "$bootstrap_script"
  printf 'REMOTE\n'
  exit 0
fi

[[ "$confirm" -eq 1 ]] || die "host bootstrap without --dry-run requires --confirm"

if [[ "$local_mode" -eq 1 ]]; then
  APPS_ROOT="$apps_root" CADDY_LOCAL_PORT="$local_port" CADDY_EDGE="$caddy_edge" DUCKS_DEVOPS_REPO="$repo_url" bash -s <<<"$bootstrap_script"
else
  command_exists ssh || die "ssh is not available"
  ssh "$ssh_user@$host_address" \
    "APPS_ROOT='$apps_root' CADDY_LOCAL_PORT='$local_port' CADDY_EDGE='$caddy_edge' DUCKS_DEVOPS_REPO='$repo_url' bash -s" \
    <<<"$bootstrap_script"
fi

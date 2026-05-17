#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

backup_dir=".ducks/backups"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --backup-dir)
      backup_dir="${2:-}"
      [[ -n "$backup_dir" ]] || die "--backup-dir requires a value"
      shift 2
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

root="$(project_root)"
if [[ -d "$root/$backup_dir" ]]; then
  find "$root/$backup_dir" -maxdepth 1 -type f -name 'node-prisma-postgres_*.dump' -printf '%f\n' | sort
else
  log "backup directory does not exist: $root/$backup_dir"
fi

#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

bucket=""
dry_run=0
garage_bin="garage"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --bucket)
      bucket="${2:-}"
      [[ -n "$bucket" ]] || die "--bucket requires a value"
      shift 2
      ;;
    --garage-bin)
      garage_bin="${2:-}"
      [[ -n "$garage_bin" ]] || die "--garage-bin requires a value"
      shift 2
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
    -h|--help)
      printf 'Usage: garage-ensure-bucket.sh --bucket <name> [--garage-bin garage] [--dry-run]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

[[ -n "$bucket" ]] || die "--bucket is required"

if [[ "$dry_run" -eq 1 ]]; then
  printf '%s bucket info %s || %s bucket create %s\n' "$garage_bin" "$bucket" "$garage_bin" "$bucket"
  exit 0
fi

command_exists "$garage_bin" || die "garage CLI is not available"
if "$garage_bin" bucket info "$bucket" >/dev/null 2>&1; then
  log "Garage bucket already exists: $bucket"
else
  "$garage_bin" bucket create "$bucket"
  log "Garage bucket created: $bucket"
fi

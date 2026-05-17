#!/usr/bin/env bash
set -euo pipefail

sha=""
dry_run=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --sha) sha="${2:-}"; shift 2 ;;
    --dry-run) dry_run=1; shift ;;
    *) echo "unknown argument: $1" >&2; exit 1 ;;
  esac
done
[[ -n "$sha" ]] || { echo "--sha is required" >&2; exit 1; }
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ "$dry_run" -eq 1 ]]; then
  printf 'APP_IMAGE_TAG=%s docker compose -f %s/compose.yaml up -d --remove-orphans\n' "$sha" "$root"
  exit 0
fi
APP_IMAGE_TAG="$sha" docker compose -f "$root/compose.yaml" up -d --remove-orphans

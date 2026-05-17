#!/usr/bin/env bash
set -euo pipefail

confirm=0
dry_run=0
snapshot=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --snapshot) snapshot="${2:-}"; shift 2 ;;
    --confirm) confirm=1; shift ;;
    --dry-run) dry_run=1; shift ;;
    *) echo "unknown argument: $1" >&2; exit 1 ;;
  esac
done
[[ "$confirm" -eq 1 ]] || { echo "restore requires --confirm" >&2; exit 1; }
[[ -n "$snapshot" ]] || { echo "--snapshot is required" >&2; exit 1; }
if [[ "$dry_run" -eq 1 ]]; then
  echo "worker-node-postgres restore dry-run for $snapshot"
  exit 0
fi
echo "restore implementation should be wired to ducksctl app restore"

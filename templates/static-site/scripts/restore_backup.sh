#!/usr/bin/env bash
set -euo pipefail
confirm=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --confirm) confirm=1; shift ;;
    --snapshot) shift 2 ;;
    --dry-run) echo "static-site restore dry-run"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 1 ;;
  esac
done
[[ "$confirm" -eq 1 ]] || { echo "restore requires --confirm" >&2; exit 1; }
echo "static-site has no database restore"

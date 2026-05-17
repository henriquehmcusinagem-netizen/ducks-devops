#!/usr/bin/env bash
set -euo pipefail
url="${HEALTHCHECK_URL:-http://localhost:8000/health}"
if [[ "${1:-}" == "--dry-run" ]]; then
  printf 'curl -fsS %s\n' "$url"
  exit 0
fi
curl -fsS "$url" >/dev/null

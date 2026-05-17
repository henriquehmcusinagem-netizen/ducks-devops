#!/usr/bin/env bash
set -euo pipefail
find .ducks/backups -maxdepth 1 -type f -name 'worker-node-postgres_*.dump' -printf '%f\n' 2>/dev/null | sort || true

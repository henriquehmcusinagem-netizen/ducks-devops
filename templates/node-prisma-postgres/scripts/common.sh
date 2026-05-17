#!/usr/bin/env bash

log() {
  printf '[app] %s\n' "$*"
}

die() {
  printf '[app] error: %s\n' "$*" >&2
  exit 1
}

compose_cmd() {
  if docker compose version >/dev/null 2>&1; then
    printf 'docker compose'
  elif command -v docker-compose >/dev/null 2>&1; then
    printf 'docker-compose'
  else
    return 1
  fi
}

project_root() {
  cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd
}

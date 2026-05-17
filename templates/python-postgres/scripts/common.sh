#!/usr/bin/env bash

root_dir() {
  cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd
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

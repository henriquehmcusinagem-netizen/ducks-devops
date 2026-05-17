#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

file=""
app=""
sha=""
tag=""
latest=0
dry_run=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --file)
      file="${2:-}"
      [[ -n "$file" ]] || die "--file requires a value"
      shift 2
      ;;
    --app)
      app="${2:-}"
      [[ -n "$app" ]] || die "--app requires a value"
      shift 2
      ;;
    --sha)
      sha="${2:-}"
      [[ -n "$sha" ]] || die "--sha requires a value"
      shift 2
      ;;
    --tag)
      tag="${2:-}"
      [[ -n "$tag" ]] || die "--tag requires a value"
      shift 2
      ;;
    --latest)
      latest=1
      shift
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
    -h|--help)
      printf 'Usage: app-publish.sh [--file ducks.yml | --app <name>] --sha <sha> [--tag <tag>] [--latest] [--dry-run]\n'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

file="$(resolve_app_manifest "$app" "$file")"
require_file "$file"
[[ -n "$sha" ]] || die "--sha is required"
image="$(yaml_get "$file" "runtime.image")"
app_dir="$(manifest_dir "$file")"
short_sha="${sha:0:12}"
[[ -n "$tag" ]] || tag="main-$short_sha"

if [[ "$dry_run" -eq 1 ]]; then
  printf 'docker build -t %s:%s %s\n' "$image" "$tag" "$app_dir"
  printf 'docker push %s:%s\n' "$image" "$tag"
  if [[ "$latest" -eq 1 ]]; then
    printf 'docker tag %s:%s %s:latest\n' "$image" "$tag" "$image"
    printf 'docker push %s:latest\n' "$image"
  fi
  exit 0
fi

command_exists docker || die "docker is not available"
log "building image: $image:$tag"
docker build -t "$image:$tag" "$app_dir"
docker push "$image:$tag"

if [[ "$latest" -eq 1 ]]; then
  docker tag "$image:$tag" "$image:latest"
  docker push "$image:latest"
fi

log "published image: $image:$tag"

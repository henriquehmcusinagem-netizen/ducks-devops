#!/usr/bin/env bash

log() {
  printf '[ducks] %s\n' "$*"
}

die() {
  printf '[ducks] error: %s\n' "$*" >&2
  exit 1
}

require_file() {
  local file="$1"
  [[ -f "$file" ]] || die "file not found: $file"
}

require_dir() {
  local dir="$1"
  [[ -d "$dir" ]] || die "directory not found: $dir"
}

command_exists() {
  command -v "$1" >/dev/null 2>&1
}

abs_path() {
  local path="$1"
  if [[ "$path" = /* ]]; then
    printf '%s\n' "$path"
  else
    printf '%s/%s\n' "$PWD" "$path"
  fi
}

manifest_dir() {
  local file="$1"
  local dir
  dir="$(dirname "$file")"
  (cd "$dir" && pwd)
}

strip_quotes() {
  local value="$1"
  value="${value%\"}"
  value="${value#\"}"
  value="${value%\'}"
  value="${value#\'}"
  printf '%s\n' "$value"
}

yaml_get() {
  local file="$1"
  local wanted="$2"
  require_file "$file"
  awk -v wanted="$wanted" '
    function trim(s) {
      sub(/^[ \t\r\n]+/, "", s)
      sub(/[ \t\r\n]+$/, "", s)
      return s
    }
    function strip_quotes(s) {
      s = trim(s)
      if ((substr(s, 1, 1) == "\"" && substr(s, length(s), 1) == "\"") ||
          (substr(s, 1, 1) == "'"'"'" && substr(s, length(s), 1) == "'"'"'")) {
        s = substr(s, 2, length(s) - 2)
      }
      return s
    }
    /^[[:space:]]*($|#)/ { next }
    {
      line = $0
      sub(/[[:space:]]+#.*$/, "", line)
      indent_text = line
      sub(/[^ ].*$/, "", indent_text)
      indent = length(indent_text)
      content = line
      sub(/^[ ]*/, "", content)
      if (content ~ /^[A-Za-z0-9_-]+:[ ]*/) {
        depth = int(indent / 2) + 1
        key = content
        sub(/:.*/, "", key)
        value = content
        sub(/^[^:]+:[ ]*/, "", value)
        value = trim(value)
        stack[depth] = key
        for (i in stack) {
          if (i > depth) {
            delete stack[i]
          }
        }
        path = stack[1]
        for (i = 2; i <= depth; i++) {
          path = path "." stack[i]
        }
        if (path == wanted && value != "") {
          print strip_quotes(value)
          found = 1
          exit
        }
      }
    }
    END { if (!found) exit 1 }
  ' "$file"
}

yaml_get_optional() {
  local file="$1"
  local key="$2"
  local default="${3:-}"
  yaml_get "$file" "$key" 2>/dev/null || printf '%s\n' "$default"
}

resolve_manifest_path() {
  local manifest="$1"
  local path="$2"
  if [[ "$path" = /* ]]; then
    printf '%s\n' "$path"
  else
    printf '%s/%s\n' "$(manifest_dir "$manifest")" "$path"
  fi
}

compose_cmd() {
  if docker compose version >/dev/null 2>&1; then
    printf 'docker compose'
  elif command_exists docker-compose; then
    printf 'docker-compose'
  else
    return 1
  fi
}

parse_common_file_arg() {
  local default_file="${1:-ducks.yml}"
  shift || true
  local file="$default_file"
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --file)
        file="${2:-}"
        [[ -n "$file" ]] || die "--file requires a value"
        shift 2
        ;;
      *)
        shift
        ;;
    esac
  done
  printf '%s\n' "$file"
}

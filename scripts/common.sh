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

resolve_app_manifest() {
  local app="${1:-}"
  local file="${2:-}"
  local apps_root="${DUCKS_APPS_ROOT:-/srv/apps}"
  local candidate

  if [[ -n "$file" ]]; then
    printf '%s\n' "$file"
    return 0
  fi

  if [[ -z "$app" ]]; then
    printf 'ducks.yml\n'
    return 0
  fi

  for candidate in \
    "$apps_root/$app/current/ducks.yml" \
    "$apps_root/$app/ducks.yml" \
    "/srv/apps/$app/current/ducks.yml" \
    "/srv/apps/$app/ducks.yml" \
    "templates/$app/ducks.yml" \
    "$app/ducks.yml" \
    "ducks.yml"; do
    if [[ -f "$candidate" ]]; then
      if [[ "$candidate" == "ducks.yml" ]]; then
        local slug
        slug="$(yaml_get_optional "$candidate" "app.slug")"
        [[ "$slug" == "$app" ]] || continue
      fi
      printf '%s\n' "$candidate"
      return 0
    fi
  done

  die "could not resolve ducks.yml for app: $app"
}

yaml_host_get() {
  local file="$1"
  local host="$2"
  local key="$3"
  local default="${4:-}"
  require_file "$file"

  if command_exists python3; then
    local python_status
    set +e
    python3 - "$file" "$host" "$key" "$default" <<'PY'
import sys
try:
    import yaml
except Exception:
    raise SystemExit(2)

path, host, key, default = sys.argv[1:5]
with open(path, "r", encoding="utf-8") as fh:
    data = yaml.safe_load(fh) or {}

hosts = data.get("hosts", {})
entry = None
if isinstance(hosts, dict):
    entry = hosts.get(host)
elif isinstance(hosts, list):
    for item in hosts:
        if isinstance(item, dict) and item.get("name") == host:
            entry = item
            break

if not isinstance(entry, dict):
    print(default)
    raise SystemExit(0)

value = entry
for part in key.split("."):
    if isinstance(value, dict) and part in value:
        value = value[part]
    else:
        print(default)
        raise SystemExit(0)

if isinstance(value, bool):
    print("true" if value else "false")
elif value is None:
    print(default)
else:
    print(value)
PY
    python_status="$?"
    set -e
    case "$python_status" in
      0) return 0 ;;
      2) ;;
      *) return 1 ;;
    esac
  fi

  awk -v host="$host" -v wanted="$key" -v default="$default" '
    function trim(s) {
      sub(/^[ \t\r\n]+/, "", s)
      sub(/[ \t\r\n]+$/, "", s)
      gsub(/^["'\'']|["'\'']$/, "", s)
      return s
    }
    BEGIN { split(wanted, parts, ".") }
    /^[[:space:]]*($|#)/ { next }
    /^[[:space:]]{2}[A-Za-z0-9_-]+:/ {
      current = trim($1)
      sub(/:$/, "", current)
      in_host = (current == host)
      next
    }
    /^[[:space:]]*-[[:space:]]*name:/ {
      value = $0
      sub(/^[^:]+:[[:space:]]*/, "", value)
      in_host = (trim(value) == host)
      next
    }
    in_host && length(parts) == 1 && $0 ~ "^[[:space:]]*" parts[1] ":" {
      value = $0
      sub(/^[^:]+:[[:space:]]*/, "", value)
      print trim(value)
      found = 1
      exit
    }
    in_host && length(parts) == 2 && $0 ~ "^[[:space:]]*" parts[1] ":" {
      in_nested = 1
      next
    }
    in_host && in_nested && $0 ~ "^[[:space:]]*" parts[2] ":" {
      value = $0
      sub(/^[^:]+:[[:space:]]*/, "", value)
      print trim(value)
      found = 1
      exit
    }
    END { if (!found) print default }
  ' "$file"
}

host_exists() {
  local file="$1"
  local host="$2"
  local role
  role="$(yaml_host_get "$file" "$host" "role")"
  [[ -n "$role" ]]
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

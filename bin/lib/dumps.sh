# Local PHP dump() capture. Files stay under the state directory.
# Listing does not create directories and does not rewrite the front door.

dump_id_ok() {
  [[ "$1" =~ ^[0-9]{8}T[0-9]{6}-[a-f0-9]{16}-[0-9]{4}$ ]]
}

# Prints the real site directory, or nothing when it is missing or unsafe.
dump_site_dir() {
  local state="$1" site="$2" base dir real
  state=$(state_path) || return 1
  [[ -d "$state/dumps" && ! -L "$state/dumps" ]] || return 1
  base=$(realpath "$state/dumps") || return 1
  dir="$base/$site"
  [[ -d "$dir" && ! -L "$dir" ]] || return 1
  real=$(realpath "$dir") || return 1
  [[ "$real" == "$base/$site" ]] || return 1
  printf '%s\n' "$real"
}

dump_rows() {
  local dir="$1" site="$2" path base id row
  shopt -s nullglob
  local files=("$dir"/*.json)
  shopt -u nullglob
  [[ ${#files[@]} -gt 0 ]] || return 0
  while IFS= read -r path; do
    [[ -f "$path" && ! -L "$path" ]] || continue
    base=$(basename "$path")
    id=${base%.json}
    dump_id_ok "$id" || continue
    row=$(jq -c --arg site "$site" --arg id "$id" '
      select(type == "object" and .site == $site and .id == $id)
      | select(.request | test("^[a-f0-9]{16}$"))
      | select(.method | test("^[A-Z]{1,8}$"))
      | select(.time | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$"))
      | {
          id: .id,
          request: .request,
          method: .method,
          path: (.path | tostring | .[0:180]),
          time: .time,
          text: (.text | tostring | .[0:4000])
        }
    ' "$path" 2>/dev/null || true)
    [[ -n "$row" ]] || continue
    printf '%s\n' "$row"
  done < <(printf '%s\n' "${files[@]}" | sort -r)
}

cmd_dumps() {
  local site="${1:-}" state dir base name count row rows_json='[]' sites_json='[]'
  if [[ $# -gt 1 ]]; then
    die "unknown project"
  fi
  if [[ -n "$site" ]]; then
    name_ok "$site" || die "unknown project"
  fi
  state=$(state_path 2>/dev/null || true)
  if [[ -z "$state" || ! -d "$state/dumps" || -L "$state/dumps" ]]; then
    if [[ -n "$site" ]]; then
      jq -cn --arg site "$site" '{ok:true, action:"dumps", scope:"site", site:$site, retention:40, dumps:[]}'
    else
      jq -cn '{ok:true, action:"dumps", scope:"index", retention:40, sites:[]}'
    fi
    return 0
  fi
  base=$(realpath "$state/dumps") || die "could not read dumps"
  if [[ -n "$site" ]]; then
    dir=$(dump_site_dir "$state" "$site" || true)
    if [[ -n "$dir" ]]; then
      rows_json=$(dump_rows "$dir" "$site" | jq -sc '
        map(select(
          (.id | type == "string") and
          (.request | type == "string") and
          (.method | type == "string") and
          (.path | type == "string") and
          (.time | type == "string") and
          (.text | type == "string")
        ))
        | .[0:40]
      ' 2>/dev/null || printf '%s' '[]')
    fi
    jq -cn --arg site "$site" --argjson dumps "$rows_json" \
      '{ok:true, action:"dumps", scope:"site", site:$site, retention:40, dumps:$dumps}'
    return 0
  fi
  sites_json=$(
    shopt -s nullglob
    entries=()
    for path in "$base"/*; do
      [[ -d "$path" && ! -L "$path" ]] || continue
      name=$(basename "$path")
      name_ok "$name" || continue
      dir=$(dump_site_dir "$state" "$name" || true)
      [[ -n "$dir" ]] || continue
      count=$(dump_rows "$dir" "$name" | wc -l | tr -d ' ')
      [[ "$count" =~ ^[0-9]+$ ]] || count=0
      entries+=("$(jq -cn --arg name "$name" --argjson count "$count" '{name:$name, count:$count}')")
    done
    if [[ ${#entries[@]} -eq 0 ]]; then
      printf '%s' '[]'
    else
      printf '%s\n' "${entries[@]}" | jq -s 'sort_by(.name) | .[0:40]'
    fi
  )
  jq -cn --argjson sites "$sites_json" '{ok:true, action:"dumps", scope:"index", retention:40, sites:$sites}'
}

cmd_dumps_delete() {
  local site="" id="" yes=0 all=0 state dir path base name
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --yes) yes=1 ;;
      --all) all=1 ;;
      --)
        shift
        break
        ;;
      *)
        if [[ -z "$site" ]]; then
          site=$1
        elif [[ -z "$id" ]]; then
          id=$1
        else
          die "unknown project"
        fi
        ;;
    esac
    shift
  done
  name_ok "$site" || die "unknown project"
  [[ "$yes" -eq 1 ]] || die "Delete asks first. The dump stays on this computer."
  state=$(state_path) || die "That dump is not here."
  dir=$(dump_site_dir "$state" "$site" || true)
  [[ -n "$dir" ]] || die "That dump is not here."
  if [[ "$all" -eq 1 ]]; then
    shopt -s nullglob
    local files=("$dir"/*.json)
    shopt -u nullglob
    for path in "${files[@]}"; do
      [[ -f "$path" && ! -L "$path" ]] || continue
      base=$(basename "$path")
      dump_id_ok "${base%.json}" || continue
      rm -f -- "$path" || die "That dump is not here."
    done
    rmdir "$dir" 2>/dev/null || true
    jq -cn --arg site "$site" '{ok:true, action:"dumps-delete", site:$site, all:true}'
    return 0
  fi
  dump_id_ok "$id" || die "That dump is not here."
  path="$dir/$id.json"
  [[ -f "$path" && ! -L "$path" ]] || die "That dump is not here."
  base=$(realpath "$path") || die "That dump is not here."
  [[ "$base" == "$dir/$id.json" ]] || die "That dump is not here."
  rm -f -- "$path" || die "That dump is not here."
  rmdir "$dir" 2>/dev/null || true
  jq -cn --arg site "$site" --arg id "$id" '{ok:true, action:"dumps-delete", site:$site, id:$id}'
}

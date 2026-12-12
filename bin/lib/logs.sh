# Sourced by bin/yard. Read-only log catalog, one log, and clear for files Yard owns.

log_id_ok() {
  [[ "$1" =~ ^(app|server|dev|service|front|setup)/[A-Za-z0-9][A-Za-z0-9._-]{0,80}$ && "$1" != *..* ]]
}


log_split() {
  local id="$1"
  log_id_ok "$id" || return 1
  printf '%s\n%s\n' "${id%%/*}" "${id#*/}"
}


log_service_title() {
  case "$1" in
    mailpit) printf '%s\n' Mailpit ;;
    mysql) printf '%s\n' MySQL ;;
    mariadb) printf '%s\n' MariaDB ;;
    postgresql) printf '%s\n' PostgreSQL ;;
    mongodb) printf '%s\n' MongoDB ;;
    redis) printf '%s\n' Redis ;;
    valkey) printf '%s\n' Valkey ;;
    meilisearch) printf '%s\n' Meilisearch ;;
    typesense) printf '%s\n' Typesense ;;
    minio) printf '%s\n' MinIO ;;
    *) return 1 ;;
  esac
}


log_front_path() {
  if [[ -n "${YARD_FRONT_LOG:-}" ]]; then
    path_ok "$YARD_FRONT_LOG" || return 1
    printf '%s\n' "$YARD_FRONT_LOG"
    return 0
  fi
  printf '%s\n' /var/log/yard-nginx/error.log
}


log_real_file() {
  local path="$1" real
  path_ok "$path" || return 1
  [[ -f "$path" && ! -L "$path" && -r "$path" ]] || return 1
  real=$(realpath -e "$path" 2>/dev/null || true)
  [[ "$real" == "$path" ]]
}


# A file Yard may empty: a regular file whose parent is the real serve or create directory.
log_owned_file() {
  local path="$1" root="$2" real parent
  log_real_file "$path" || return 1
  path_ok "$root" || return 1
  [[ -d "$root" && ! -L "$root" ]] || return 1
  real=$(realpath -e "$path" 2>/dev/null || true)
  parent=$(realpath -e "$root" 2>/dev/null || true)
  [[ -n "$real" && -n "$parent" && "$real" == "$path" ]] || return 1
  [[ "$(dirname "$real")" == "$parent" ]]
}


log_tail() {
  local path="$1" text lines
  if ! log_real_file "$path"; then
    printf '%s\n' '[]'
    return 0
  fi
  text=$(tail -n 40 -- "$path" 2>/dev/null | head -c 20000 || true)
  lines=$(log_lines_json "$text" || true)
  [[ "$lines" == \[* ]] || lines='[]'
  printf '%s\n' "$lines"
}


# One park scan per yard process. The catalog asks for every PHP project.
_log_php_ready=0
declare -A _log_php_dirs=()

log_php_index() {
  [[ "${_log_php_ready}" == 1 ]] && return 0
  _log_php_ready=1
  local name dir linked missing hidden
  while IFS=$'\t' read -r name dir linked missing hidden; do
    name_ok "$name" || continue
    [[ "$missing" == "0" && -d "$dir" && ! -L "$dir" ]] || continue
    [[ "$(read_site_lang "$dir")" == "php" ]] || continue
    path_ok "$dir" || continue
    _log_php_dirs["$name"]=$dir
  done < <(each_site)
}


log_php_dir() {
  local name="$1"
  name_ok "$name" || return 1
  log_php_index
  [[ -n "${_log_php_dirs[$name]+x}" ]] || return 1
  printf '%s\n' "${_log_php_dirs[$name]}"
}


# Present, regular, and not a symlink. Read permission is not required.
log_present_file() {
  local path="$1" real
  path_ok "$path" || return 1
  [[ -f "$path" && ! -L "$path" ]] || return 1
  real=$(realpath -e "$path" 2>/dev/null || true)
  [[ "$real" == "$path" ]]
}


log_server_stem_ok() {
  [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,80}$ && "$1" != *..* ]]
}


log_serve_dir() {
  local state
  state=$(state_path || true)
  [[ -n "$state" ]] || return 1
  path_ok "$state/serve" || return 1
  printf '%s\n' "$state/serve"
}


# Prints: kind, name, place, owned(yes|no), exists(yes|no), locked(yes|no).
log_describe() {
  local id="$1" kind name dir path candidate place owned="no" exists="no" locked="no" state serve dev_name dev_suffix
  mapfile -t _log_parts < <(log_split "$id")
  [[ ${#_log_parts[@]} -eq 2 ]] || return 1
  kind="${_log_parts[0]}"
  name="${_log_parts[1]}"
  case "$kind" in
    app)
      dir=$(log_php_dir "$name") || return 1
      path="$dir/storage/logs/laravel.log"
      path_ok "$path" || return 1
      [[ "$path" == "$dir/"* ]] || return 1
      place=$path
      if log_real_file "$path"; then
        exists=yes
      elif log_present_file "$path"; then
        exists=yes
        locked=yes
      fi
      ;;
    server)
      log_server_stem_ok "$name" || return 1
      serve=$(log_serve_dir) || return 1
      path="$serve/$name.log"
      path_ok "$path" || return 1
      # Known when the stem is a PHP project, or the file is already a real log Yard wrote.
      if log_php_dir "$name" >/dev/null; then
        :
      elif log_owned_file "$path" "$serve"; then
        :
      else
        return 1
      fi
      place=$path
      if log_owned_file "$path" "$serve"; then
        owned=yes
        exists=yes
      elif log_present_file "$path"; then
        exists=yes
        locked=yes
      fi
      ;;
    dev)
      [[ "$name" =~ ^(.+)--(rust|go|ts|rustnative|gonative)$ ]] || return 1
      dev_name=${BASH_REMATCH[1]}
      dev_suffix=${BASH_REMATCH[2]}
      log_server_stem_ok "$dev_name" || return 1
      serve=$(log_serve_dir) || return 1
      path="$serve/$dev_name.$dev_suffix.log"
      log_owned_file "$path" "$serve" || return 1
      [[ -n "$path" ]] || return 1
      place=$path
      owned=yes
      exists=yes
      ;;
    service)
      service_known "$name" || return 1
      log_service_title "$name" >/dev/null || return 1
      if [[ "$name" == mailpit ]]; then
        path=$(mailpit_unit || true)
        if { [[ -n "$path" && -f "$path" && ! -L "$path" ]] && path_ok "$path"; } || mailpit_bin >/dev/null; then
          place="user journal: mailpit"
          exists=yes
        else
          return 1
        fi
      elif service_mark "$name"; then
        path=$(service_container "$name" || true)
        if [[ "$path" =~ ^yard-[a-z]+$ ]]; then
          place="docker logs: $path"
        else
          place=$name
        fi
        exists=yes
      else
        return 1
      fi
      ;;
    front)
      [[ "$name" == nginx ]] || return 1
      path=$(log_front_path) || return 1
      place=$path
      if log_real_file "$path"; then
        exists=yes
      elif log_present_file "$path"; then
        exists=yes
        locked=yes
      fi
      ;;
    setup)
      [[ "$name" == create ]] || return 1
      state=$(state_path || true)
      [[ -n "$state" ]] || return 1
      path="$state/create/log"
      path_ok "$path" || return 1
      place=$path
      if log_owned_file "$path" "$state/create"; then
        owned=yes
        exists=yes
      elif log_present_file "$path"; then
        exists=yes
        locked=yes
      fi
      ;;
    *) return 1 ;;
  esac
  printf '%s\n%s\n%s\n%s\n%s\n%s\n' "$kind" "$name" "$place" "$owned" "$exists" "$locked"
}


log_row_json() {
  local id="$1" kind name place owned exists locked title dev_suffix dev_name
  mapfile -t _log_desc < <(log_describe "$id")
  [[ ${#_log_desc[@]} -eq 6 ]] || return 1
  kind="${_log_desc[0]}"
  name="${_log_desc[1]}"
  place="${_log_desc[2]}"
  owned="${_log_desc[3]}"
  exists="${_log_desc[4]}"
  locked="${_log_desc[5]}"
  if [[ "$kind" == service ]]; then
    title=$(log_service_title "$name")
  elif [[ "$kind" == front ]]; then
    title=nginx
  elif [[ "$kind" == setup ]]; then
    title=Setup
  elif [[ "$kind" == dev ]]; then
    dev_suffix=${name##*--}
    dev_name=${name%--$dev_suffix}
    title="$dev_name · Development ($dev_suffix)"
  else
    title=$name
  fi
  jq -cn --arg id "$id" --arg group "$kind" --arg title "$title" --arg place "$place" \
    --argjson owned "$([[ $owned == yes ]] && echo true || echo false)" \
    --argjson exists "$([[ $exists == yes ]] && echo true || echo false)" \
    --argjson locked "$([[ $locked == yes ]] && echo true || echo false)" \
    '{id:$id, group:$group, title:$title, place:$place, owned:$owned, exists:$exists, locked:$locked}'
}


cmd_logs() {
  [[ $# -eq 0 ]] || die "usage: yard logs"
  local state serve name dir linked missing hidden file stem id row dev_suffix
  local -a rows=()
  local -A seen=()
  while IFS=$'\t' read -r name dir linked missing hidden; do
    name_ok "$name" || continue
    [[ "$missing" == "0" ]] || continue
    [[ "$(read_site_lang "$dir")" == "php" ]] || continue
    id="app/$name"
    row=$(log_row_json "$id" || true)
    if [[ -n "$row" ]]; then
      rows+=("$row")
      seen["server/$name"]=1
      row=$(log_row_json "server/$name" || true)
      [[ -n "$row" ]] && rows+=("$row")
    fi
  done < <(each_site)
  serve=$(log_serve_dir || true)
  if [[ -n "$serve" && -d "$serve" && ! -L "$serve" ]]; then
    while IFS= read -r file; do
      [[ -f "$file" && ! -L "$file" ]] || continue
      stem=$(basename "$file")
      case "$stem" in
        *.rust.log|*.go.log|*.ts.log|*.rustnative.log|*.gonative.log)
          stem=${stem%.log}
          dev_suffix=${stem##*.}
          name=${stem%.*}
          log_server_stem_ok "$name" || continue
          id="dev/$name--$dev_suffix"
          [[ -n "${seen[$id]+x}" ]] && continue
          row=$(log_row_json "$id" || true)
          [[ -n "$row" ]] || continue
          rows+=("$row")
          seen[$id]=1
          continue
          ;;
      esac
      stem=${stem%.log}
      log_server_stem_ok "$stem" || continue
      id="server/$stem"
      [[ -n "${seen[$id]+x}" ]] && continue
      log_owned_file "$file" "$serve" || continue
      row=$(log_row_json "$id" || true)
      [[ -n "$row" ]] || continue
      rows+=("$row")
      seen[$id]=1
    done < <(find "$serve" -mindepth 1 -maxdepth 1 -type f -name '*.log' | sort)
  fi
  while IFS='|' read -r name _rest; do
    service_known "$name" || continue
    id="service/$name"
    row=$(log_row_json "$id" || true)
    [[ -n "$row" ]] && rows+=("$row")
  done < <(service_catalog)
  row=$(log_row_json "front/nginx" || true)
  [[ -n "$row" ]] && rows+=("$row")
  row=$(log_row_json "setup/create" || true)
  [[ -n "$row" ]] && rows+=("$row")
  if ((${#rows[@]} == 0)); then
    jq -cn '{ok:true, action:"logs", logs:[]}'
    return 0
  fi
  printf '%s\n' "${rows[@]}" | jq -sc '{ok:true, action:"logs", logs:.}'
}


log_show_json() {
  local id="$1" action="$2" kind name place owned exists lines='[]' locked=false raw
  mapfile -t _log_desc < <(log_describe "$id")
  [[ ${#_log_desc[@]} -eq 6 ]] || die "unknown log"
  kind="${_log_desc[0]}"
  name="${_log_desc[1]}"
  place="${_log_desc[2]}"
  owned="${_log_desc[3]}"
  exists="${_log_desc[4]}"
  [[ "${_log_desc[5]}" == yes ]] && locked=true
  if [[ "$kind" == service ]]; then
    raw=$(cmd_service_logs "$name")
    lines=$(jq -c '.lines // []' <<<"$raw" 2>/dev/null || echo '[]')
    [[ "$lines" == \[* ]] || lines='[]'
    [[ "$(jq -r '.locked // false' <<<"$raw" 2>/dev/null || echo false)" == true ]] && locked=true
  elif [[ "$exists" == yes && "$locked" != true && "$place" == /* ]]; then
    lines=$(log_tail "$place")
  fi
  jq -cn --arg action "$action" --arg id "$id" --arg group "$kind" --arg place "$place" \
    --argjson owned "$([[ $owned == yes ]] && echo true || echo false)" \
    --argjson exists "$([[ $exists == yes ]] && echo true || echo false)" \
    --argjson locked "$([[ $locked == true ]] && echo true || echo false)" \
    --argjson lines "$lines" \
    '{ok:true, action:$action, id:$id, group:$group, place:$place, owned:$owned, exists:$exists, locked:$locked, lines:$lines}'
}


cmd_log() {
  [[ $# -eq 1 ]] || die "usage: yard log <id>"
  log_id_ok "$1" || die "unknown log"
  log_show_json "$1" log
}


cmd_log_clear() {
  local id="$1" kind name place owned exists serve state
  [[ $# -eq 1 ]] || die "usage: yard log-clear <id>"
  log_id_ok "$id" || die "unknown log"
  mapfile -t _log_desc < <(log_describe "$id")
  [[ ${#_log_desc[@]} -eq 6 ]] || die "unknown log"
  kind="${_log_desc[0]}"
  name="${_log_desc[1]}"
  place="${_log_desc[2]}"
  owned="${_log_desc[3]}"
  exists="${_log_desc[4]}"
  if [[ "$kind" != server && "$kind" != setup ]]; then
    die "Yard does not own that log."
  fi
  if [[ "$exists" != yes ]]; then
    die "that log is not there"
  fi
  if [[ "$kind" == server ]]; then
    serve=$(log_serve_dir) || die "Yard does not own that log."
    log_owned_file "$place" "$serve" || die "Yard does not own that log."
  else
    state=$(state_path || true)
    [[ -n "$state" ]] || die "Yard does not own that log."
    log_owned_file "$place" "$state/create" || die "Yard does not own that log."
  fi
  [[ -f "$place" && ! -L "$place" ]] || die "Yard does not own that log."
  : > "$place" || die "Yard does not own that log."
  log_show_json "$id" log-clear
}

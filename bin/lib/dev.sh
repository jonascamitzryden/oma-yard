# Sourced by bin/yard. dev helpers.

declare -gA YARD_PACKAGE_DEV_CACHE=()
declare -gA YARD_PACKAGE_VITE_CACHE=()
declare -gA YARD_PACKAGE_BUILD_CACHE=()
declare -gA YARD_PACKAGE_NODE_CACHE=()

package_scan_metadata() {
  local file="$1" summary="" dev="false" vite="false" build="false" node=""
  if [[ -n "${YARD_PACKAGE_DEV_CACHE[$file]+x}"
        && -n "${YARD_PACKAGE_VITE_CACHE[$file]+x}"
        && -n "${YARD_PACKAGE_BUILD_CACHE[$file]+x}"
        && -n "${YARD_PACKAGE_NODE_CACHE[$file]+x}" ]]; then
    return 0
  fi
  if [[ -f "$file" && ! -L "$file" ]]; then
    summary=$(jq -r '
      (.scripts.dev // null) as $dev
      | [
          (($dev | type) == "string"
            and (($dev | sub("\\n+$"; "")) | length) > 0
            and (($dev | sub("\\n+$"; "")) | length) <= 400
            and (($dev | sub("\\n+$"; "")) | contains("\\n") | not)),
          (((.dependencies.vite? // null) | type == "string")
            or ((.devDependencies.vite? // null) | type == "string")),
          (((.scripts.build // null) | type) == "string" and .scripts.build != ""),
          (if ((.engines.node // null) | type) == "string" then .engines.node else "" end)
        ] | @tsv
    ' "$file" 2>/dev/null) || summary=""
  fi
  if [[ -n "$summary" ]]; then
    IFS=$'\t' read -r dev vite build node <<< "$summary"
  fi
  YARD_PACKAGE_DEV_CACHE[$file]="$dev"
  YARD_PACKAGE_VITE_CACHE[$file]="$vite"
  YARD_PACKAGE_BUILD_CACHE[$file]="$build"
  YARD_PACKAGE_NODE_CACHE[$file]="$node"
}

port_number_ok() {
  local port="$1"
  [[ "$port" =~ ^[0-9]+$ ]] || return 1
  (( 10#$port >= 1 && 10#$port <= 65535 ))
}


package_has_dev_script() {
  local file="$1" dev
  [[ -f "$file" && ! -L "$file" ]] || return 1
  if [[ -z "${YARD_PACKAGE_DEV_CACHE[$file]+x}" ]]; then
    package_scan_metadata "$file"
  fi
  [[ "${YARD_PACKAGE_DEV_CACHE[$file]:-false}" == true ]]
}


package_has_vite() {
  local file="$1"
  [[ -f "$file" && ! -L "$file" ]] || return 1
  if [[ -z "${YARD_PACKAGE_VITE_CACHE[$file]+x}" ]]; then
    package_scan_metadata "$file"
  fi
  [[ "${YARD_PACKAGE_VITE_CACHE[$file]:-false}" == true ]]
}


is_laravel_rust() {
  local dir="$1" file
  path_ok "$dir" || return 1
  file="$dir/Cargo.toml"
  [[ -f "$file" && ! -L "$file" ]] || return 1
  grep -Eq '^[[:space:]]*laravel-rust[[:space:]]*=' "$file" || return 1
  package_has_dev_script "$dir/package.json"
}


is_laravel_go() {
  local dir="$1" file line found=0
  path_ok "$dir" || return 1
  file="$dir/go.mod"
  [[ -f "$file" && ! -L "$file" ]] || return 1
  while IFS= read -r line || [[ -n "$line" ]]; do
    line=${line%$'\r'}
    [[ "$line" =~ ^[[:space:]]*// ]] && continue
    [[ "$line" =~ ^[[:space:]]*(require[[:space:]]+)?go\.laravel\.com[[:space:]]+v[0-9A-Za-z.+_-]+([[:space:]]*//.*)?[[:space:]]*$ ]] || continue
    found=1
    break
  done < "$file"
  [[ "$found" == 1 ]] || return 1
  package_has_dev_script "$dir/package.json"
}


is_vite_node() {
  local dir="$1" file
  path_ok "$dir" || return 1
  file="$dir/package.json"
  package_has_dev_script "$file" || return 1
  package_has_vite "$file" || return 1
  # A PHP or native application can also carry a Vite frontend. Those are
  # started by their own runtime, so only a frontend-only project qualifies.
  [[ ! -e "$dir/artisan" ]] || return 1
  [[ ! -e "$dir/composer.json" ]] || return 1
  [[ ! -e "$dir/Cargo.toml" ]] || return 1
  [[ ! -e "$dir/go.mod" ]] || return 1
  [[ ! -e "$dir/public/index.php" ]]
}


is_native_rust() {
  local dir="$1"
  path_ok "$dir" || return 1
  [[ -f "$dir/Cargo.toml" && ! -L "$dir/Cargo.toml" ]] || return 1
  is_laravel_rust "$dir" && return 1
  [[ -f "$dir/src/main.rs" && ! -L "$dir/src/main.rs" ]]
}


is_native_go() {
  local dir="$1" file
  path_ok "$dir" || return 1
  file="$dir/go.mod"
  [[ -f "$file" && ! -L "$file" ]] || return 1
  is_laravel_go "$dir" && return 1
  file="$dir/main.go"
  [[ -f "$file" && ! -L "$file" ]] || return 1
  grep -Eq '^[[:space:]]*package[[:space:]]+main[[:space:]]*$' "$file"
}


dev_kind() {
  local dir="$1"
  DEV_KIND=""
  if is_laravel_rust "$dir"; then
    DEV_KIND=rust
    printf '%s\n' rust
  elif is_laravel_go "$dir"; then
    DEV_KIND=go
    printf '%s\n' go
  elif is_vite_node "$dir"; then
    DEV_KIND=ts
    printf '%s\n' ts
  elif is_native_rust "$dir"; then
    DEV_KIND=rustnative
    printf '%s\n' rustnative
  elif is_native_go "$dir"; then
    DEV_KIND=gonative
    printf '%s\n' gonative
  else
    return 1
  fi
}


dev_pid_suffix() {
  case "$1" in
    rust) printf '%s\n' rust ;;
    go) printf '%s\n' go ;;
    ts) printf '%s\n' ts ;;
    rustnative) printf '%s\n' rustnative ;;
    gonative) printf '%s\n' gonative ;;
    *) return 1 ;;
  esac
}


rust_scan_listeners() {
  local line endpoint port wildcard pid cwd rest current
  [[ "${RUST_SCAN_DONE:-0}" == 1 ]] && return 0
  declare -gA RUST_CWD_PORT=()
  declare -gA RUST_CWD_WILDCARD=()
  RUST_SCAN_DONE=1
  [[ -x /usr/bin/ss ]] || return 0
  while IFS= read -r line || [[ -n "$line" ]]; do
    read -r _ _ _ endpoint _ <<<"$line"
    wildcard=0
    case "$endpoint" in
      127.0.0.1:*|\[::1\]:*)
        port=${endpoint##*:}
        ;;
      \*:*|0\.0\.0\.0:*|\[::\]:*)
        port=${endpoint##*:}
        wildcard=1
        ;;
      *) continue ;;
    esac
    port_number_ok "$port" || continue
    rest=$line
    while [[ "$rest" =~ pid=([0-9]+) ]]; do
      pid=${BASH_REMATCH[1]}
      rest=${rest#*"pid=${pid}"}
      cwd=$(readlink -f "/proc/$pid/cwd" 2>/dev/null || true)
      path_ok "$cwd" || continue
      current=""
      if [[ -n "${RUST_CWD_PORT[$cwd]+x}" ]]; then
        current=${RUST_CWD_PORT[$cwd]}
      fi
      if [[ -z "$current" || "$current" == "$port" ]]; then
        RUST_CWD_PORT[$cwd]=$port
        if [[ "$wildcard" == 1 ]]; then
          RUST_CWD_WILDCARD[$cwd]=1
        elif [[ -n "${RUST_CWD_WILDCARD[$cwd]+x}" ]]; then
          unset "RUST_CWD_WILDCARD[$cwd]"
        fi
      elif [[ "$port" == "8000" || "$current" == "8000" ]]; then
        RUST_CWD_PORT[$cwd]=8000
        if [[ "$port" == "8000" ]]; then
          if [[ "$wildcard" == 1 ]]; then
            RUST_CWD_WILDCARD[$cwd]=1
          else
            unset "RUST_CWD_WILDCARD[$cwd]" 2>/dev/null || true
          fi
        fi
      else
        RUST_CWD_PORT[$cwd]=many
        unset "RUST_CWD_WILDCARD[$cwd]" 2>/dev/null || true
      fi
    done
  done < <(/usr/bin/ss -H -ltnp 2>/dev/null || true)
}


rust_listen_port() {
  local dir="$1" port
  RUST_PORT=""
  if is_dry; then
    port=${YARD_DEV_PORT:-${YARD_RUST_PORT:-}}
    if [[ "$port" =~ ^[0-9]+$ ]] && port_number_ok "$port"; then
      RUST_PORT=$port
      printf '%s\n' "$port"
      return 0
    fi
  fi
  rust_scan_listeners
  [[ -n "${RUST_CWD_PORT[$dir]+x}" ]] || return 1
  port=${RUST_CWD_PORT[$dir]}
  port_number_ok "$port" || return 1
  RUST_PORT=$port
  printf '%s\n' "$port"
}


rust_listen_port_now() {
  RUST_SCAN_DONE=0
  rust_listen_port "$1"
}


rust_listen_wildcard() {
  local dir="$1"
  if is_dry && [[ "${YARD_DEV_WILDCARD:-}" == "1" ]]; then
    return 0
  fi
  rust_scan_listeners
  [[ "${RUST_CWD_WILDCARD[$dir]:-0}" == "1" ]]
}


proc_leads_group() {
  local pid="$1" stat rest state ppid pgrp
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  [[ -r "/proc/$pid/stat" ]] || return 1
  stat=$(cat "/proc/$pid/stat" 2>/dev/null || true)
  rest=${stat#*) }
  read -r state ppid pgrp _ <<<"$rest"
  [[ "$pgrp" == "$pid" ]]
}


dev_proc_ours() {
  local kind="$1" pid="$2" dir="$3" cmd cwd cli
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  path_ok "$dir" || return 1
  [[ -r "/proc/$pid/cmdline" ]] || return 1
  cmd=$(tr '\0' ' ' 2>/dev/null < "/proc/$pid/cmdline" || true)
  [[ "$cmd" != *"php -S"* && "$cmd" != *"0.0.0.0"* ]] || return 1
  case "$kind" in
    rust)
      [[ "$cmd" == *"npm run dev"* ]] || return 1
      ;;
    go)
      if [[ "$cmd" != *"npm run dev"* ]]; then
        cli=$(laravel_cli_bin || true)
        [[ -n "$cli" && "$cmd" == *"$cli"* ]] || return 1
        [[ "$cmd" == *" dev" || "$cmd" == *" dev "* ]] || return 1
      fi
      ;;
    ts)
      [[ "$cmd" == *"npm run dev"* || "$cmd" == *"vite"* ]] || return 1
      ;;
    rustnative)
      [[ "$cmd" == *"cargo run"* || "$cmd" == *"target/debug/"* ]] || return 1
      ;;
    gonative)
      [[ "$cmd" == *"go run"* ]] || return 1
      ;;
    *)
      return 1
      ;;
  esac
  cwd=$(readlink -f "/proc/$pid/cwd" 2>/dev/null || true)
  [[ "$cwd" == "$dir" ]] || return 1
  proc_leads_group "$pid"
}


dev_owned() {
  local name="$1" dir="$2" kind="$3" state pid suffix
  name_ok "$name" || return 1
  case "$kind" in
    rust|go|ts|rustnative|gonative) suffix=$kind ;;
    *) return 1 ;;
  esac
  state_path >/dev/null || return 1
  state=${STATE_PATH_VALUE:-}
  [[ -n "$state" && -f "$state/serve/$name.$suffix.pid" && ! -L "$state/serve/$name.$suffix.pid" ]] || return 1
  IFS= read -r pid < "$state/serve/$name.$suffix.pid" || true
  pid=${pid//$'\r'/}
  dev_proc_ours "$kind" "$pid" "$dir"
}


rust_fail_line() {
  local log="$1" line=""
  if [[ -f "$log" && ! -L "$log" ]]; then
    line=$(grep -vE '^[A-Z][A-Z0-9_]*=' "$log" | tail -n 1 || true)
    line=$(sanitize "$line")
  fi
  [[ -n "$line" ]] || line="the site did not start"
  printf '%s\n' "$line"
}


dev_wait() {
  local dir="$1" pid="$2" log="$3" kind="$4" i heard err strict=0 status=0
  case "$kind" in
    rust|go|ts) strict=1 ;;
  esac
  for ((i = 0; i < 1200; i++)); do
    heard=$(rust_listen_port_now "$dir" || true)
    if port_number_ok "$heard"; then
      return 0
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
      status=0
      wait "$pid" 2>/dev/null || status=$?
      if [[ "$kind" == "gonative" || "$kind" == "rustnative" ]] && (( status == 0 )); then
        DEV_FINISHED=1
        return 0
      fi
      break
    fi
    # A native program may be a worker with no HTTP listener. Once it has
    # stayed up, report it as running rather than waiting for a port forever.
    # go run and cargo run compile before they listen, so those get longer
    # than the few seconds used for a binary that is already built.
    if [[ "$kind" == "gonative" || "$kind" == "rustnative" ]]; then
      if (( i >= 40 )); then
        return 0
      fi
    elif (( strict == 0 && i >= 6 )); then
      return 0
    fi
    sleep 0.5
  done
  if [[ "$strict" == 0 ]] && kill -0 "$pid" 2>/dev/null; then
    return 0
  fi
  err=$(rust_fail_line "$log")
  die "$err"
}


start_dev() {
  local name="$1" dir="$2" kind="$3"
  local mise state log pidfile pid line cli suffix
  DEV_FINISHED=0
  path_ok "$dir" || die "unknown project"
  case "$kind" in
    rust|go|ts)
      if [[ ! -d "$dir/node_modules" || -L "$dir/node_modules" ]]; then
        die "Run npm install in this folder."
      fi
      ;;
  esac
  if [[ "$kind" == "go" ]]; then
    laravel_cli_ok || die "Install the Laravel CLI first."
    cli=$(laravel_cli_bin) || die "Install the Laravel CLI first."
  fi
  if [[ "$kind" == "rust" || "$kind" == "go" ]] && loopback_port_open 8000; then
    die "that address is already in use"
  fi
  mise=$(mise_bin || true)
  [[ -n "$mise" ]] || die "could not start the site"
  state=$(ensure_state) || die "could not store the site"
  mkdir -p "$state/serve"
  suffix=$(dev_pid_suffix "$kind") || die "could not start the site"
  log="$state/serve/$name.$suffix.log"
  pidfile="$state/serve/$name.$suffix.pid"
  if [[ -f "$pidfile" && ! -L "$pidfile" ]]; then
    IFS= read -r pid < "$pidfile" || true
    pid=${pid//$'\r'/}
    if dev_proc_ours "$kind" "$pid" "$dir"; then
      dev_wait "$dir" "$pid" "$log" "$kind"
      return 0
    fi
  fi
  case "$kind" in
    rust) line="dev $mise --cd $dir exec -- npm run dev SERVER_HOST=127.0.0.1" ;;
    go) line="dev $mise --cd $dir exec -- $cli dev" ;;
    ts) line="dev $mise --cd $dir exec -- npm run dev -- --host 127.0.0.1" ;;
    rustnative) line="dev $mise --cd $dir exec -- cargo run" ;;
    gonative) line="dev $mise --cd $dir exec -- go run ." ;;
    *) die "this project has no supported development server" ;;
  esac
  if dry_line "$line"; then
    return 0
  fi
  [[ -x /usr/bin/setsid ]] || die "could not start the site"
  case "$kind" in
    rust)
      setsid env SERVER_HOST=127.0.0.1 "$mise" --cd "$dir" exec -- npm run dev >"$log" 2>&1 </dev/null &
      ;;
    go)
      setsid "$mise" --cd "$dir" exec -- "$cli" dev >"$log" 2>&1 </dev/null &
      ;;
    ts)
      setsid "$mise" --cd "$dir" exec -- npm run dev -- --host 127.0.0.1 >"$log" 2>&1 </dev/null &
      ;;
    rustnative)
      setsid "$mise" --cd "$dir" exec -- cargo run >"$log" 2>&1 </dev/null &
      ;;
    gonative)
      setsid "$mise" --cd "$dir" exec -- go run . >"$log" 2>&1 </dev/null &
      ;;
  esac
  pid=$!
  printf '%s\n' "$pid" > "$pidfile"
  [[ "$pid" =~ ^[0-9]+$ ]] || die "the site did not start"
  dev_wait "$dir" "$pid" "$log" "$kind"
  if [[ "${DEV_FINISHED:-0}" == 1 ]]; then
    rm -f -- "$pidfile"
  fi
}


open_dev() {
  local name="$1" dir="$2" kind="$3" port=""
  port=$(rust_listen_port "$dir" || true)
  port_number_ok "$port" || die "start the project first"
  open_http "http://127.0.0.1:${port}"
  jq -cn --arg site "$name" --arg kind "$kind" --argjson port "$port" \
    '{ok:true, action:"open", site:$site, target:"browser", port:$port, dev:true, kind:$kind}'
}


dev_session_alive() {
  local sid="$1"
  [[ "$sid" =~ ^[0-9]+$ ]] || return 1
  command -v pgrep >/dev/null 2>&1 || return 1
  pgrep -s "$sid" >/dev/null 2>&1
}


dev_stop_kind() {
  local name="$1" dir="$2" kind="$3" pid state suffix i
  state=$(state_path || true)
  suffix=$(dev_pid_suffix "$kind") || die "Yard did not start this server."
  [[ -n "$state" && -f "$state/serve/$name.$suffix.pid" && ! -L "$state/serve/$name.$suffix.pid" ]] \
    || die "Yard did not start this server."
  IFS= read -r pid < "$state/serve/$name.$suffix.pid" || true
  pid=${pid//$'\r'/}
  dev_proc_ours "$kind" "$pid" "$dir" || die "Yard did not start this server."
  if dry_line "stop $pid"; then
    jq -cn --arg site "$name" '{ok:true, action:"dev-stop", site:$site}'
    return 0
  fi
  kill -TERM -- "-$pid" 2>/dev/null || true
  # air, the Go rebuild tool, puts the server in its own process group. Use the
  # session as well so rebuild helpers and Vite wrappers cannot be left behind.
  pkill -TERM -s "$pid" 2>/dev/null || true
  for ((i = 0; i < 20; i++)); do
    if ! dev_proc_ours "$kind" "$pid" "$dir" && ! dev_session_alive "$pid"; then
      break
    fi
    sleep 0.1
  done
  if dev_proc_ours "$kind" "$pid" "$dir" || dev_session_alive "$pid"; then
    kill -KILL -- "-$pid" 2>/dev/null || true
    pkill -KILL -s "$pid" 2>/dev/null || true
    sleep 0.1
  fi
  if dev_proc_ours "$kind" "$pid" "$dir" || dev_session_alive "$pid"; then
    die "could not stop the site"
  fi
  rm -f "$state/serve/$name.$suffix.pid"
  jq -cn --arg site "$name" '{ok:true, action:"dev-stop", site:$site}'
}


cmd_dev_stop() {
  [[ $# -eq 1 ]] || die "usage: yard dev-stop <project>"
  local name="$1" dir kind
  name_ok "$name" || die "unknown project"
  explain_site "$name"
  dir=$(site_dir "$name" || true)
  [[ -n "$dir" ]] || die "unknown project"
  kind=$(dev_kind "$dir" || true)
  if [[ -n "$kind" ]]; then
    dev_stop_kind "$name" "$dir" "$kind"
  elif [[ -n "$(site_public "$dir" || true)" ]]; then
    local port
    port=$(serving_port "$name")
    stop_php_site "$name" "$port"
  else
    die "this project has no Yard-owned development server"
  fi
}


cmd_dev_start() {
  [[ $# -eq 1 ]] || die "usage: yard dev-start <project>"
  local name="$1" dir kind
  name_ok "$name" || die "unknown project"
  explain_site "$name"
  dir=$(site_dir "$name" || true)
  [[ -n "$dir" ]] || die "unknown project"
  block_missing_runtime "$dir"
  kind=$(dev_kind "$dir" || true)
  if [[ -n "$kind" ]]; then
    DEV_FINISHED=0
    start_dev "$name" "$dir" "$kind"
    if [[ "${DEV_FINISHED:-0}" == 1 ]]; then
      jq -cn --arg site "$name" --arg kind "$kind" \
        '{ok:true, action:"dev-start", site:$site, kind:$kind, dev:true, finished:true}'
    else
      jq -cn --arg site "$name" --arg kind "$kind" \
        '{ok:true, action:"dev-start", site:$site, kind:$kind, dev:true, finished:false}'
    fi
  elif [[ -n "$(site_public "$dir" || true)" ]]; then
    local port
    port=$(port_for "$name")
    write_front_configs || die "could not store the site"
    launch_serve "$name" "$dir" "$port"
    jq -cn --arg site "$name" --argjson port "$port" \
      '{ok:true, action:"dev-start", site:$site, port:$port}'
  else
    die "this project has no supported development server"
  fi
}


cmd_browser() {
  [[ $# -eq 1 ]] || die "usage: yard browser <project>"
  local name="$1" dir port kind
  name_ok "$name" || die "unknown project"
  explain_site "$name"
  dir=$(site_dir "$name" || true)
  [[ -n "$dir" ]] || die "unknown project"
  kind=$(dev_kind "$dir" || true)
  if [[ -n "$kind" ]]; then
    port=$(rust_listen_port "$dir" || true)
    port_number_ok "$port" || die "start the project first"
    open_http "http://127.0.0.1:${port}"
    jq -cn --arg site "$name" --arg kind "$kind" --argjson port "$port" \
      '{ok:true, action:"browser", site:$site, port:$port, dev:true, kind:$kind}'
  else
    port=$(serving_port "$name")
    [[ "$port" =~ ^81[0-9][0-9]$ ]] || die "start the project first"
    open_site_url "$name"
    jq -cn --arg site "$name" --argjson port "$port" \
      '{ok:true, action:"browser", site:$site, port:$port}'
  fi
}


cmd_setup_check() {
  [[ $# -eq 1 ]] || die "usage: yard setup-check <project>"
  local name="$1" dir="" mise cli tmp status=0 pending=0 setup_status
  local lang="" setup_db_driver="" setup_db_configured=false setup_db_local=false setup_db_port=0 setup_db_port_open=false
  name_ok "$name" || die "unknown project"
  explain_site "$name"
  dir=$(site_dir "$name" || true)
  [[ -n "$dir" ]] || die "unknown project"
  if ! is_laravel_go "$dir" && ! is_laravel_rust "$dir"; then
    jq -cn --arg site "$name" \
      '{ok:true, action:"setup-check", site:$site, status:"unsupported", pending:0}'
    return 0
  fi
  lang=$(read_site_lang "$dir")
  database_scan "$dir" "$lang"
  if [[ "$setup_db_configured" != true ]]; then
    jq -cn --arg site "$name" \
      '{ok:true, action:"setup-check", site:$site, status:"unavailable", pending:0, reason:"database-config"}'
    return 0
  fi
  if [[ "$setup_db_local" == true && "$setup_db_port" -gt 0 && "$setup_db_port_open" != true ]]; then
    jq -cn --arg site "$name" \
      '{ok:true, action:"setup-check", site:$site, status:"unavailable", pending:0, reason:"database"}'
    return 0
  fi
  cli=$(laravel_cli_bin || true)
  if [[ -z "$cli" ]] || ! laravel_cli_ok; then
    jq -cn --arg site "$name" \
      '{ok:true, action:"setup-check", site:$site, status:"unavailable", pending:0, reason:"cli"}'
    return 0
  fi
  mise=$(mise_bin || true)
  if [[ -z "$mise" ]]; then
    jq -cn --arg site "$name" \
      '{ok:true, action:"setup-check", site:$site, status:"unavailable", pending:0, reason:"mise"}'
    return 0
  fi
  tmp=$(mktemp) || die "could not check migration status"
  set +e
  timeout 120 "$mise" --cd "$dir" exec -- "$cli" migrate:status >"$tmp" 2>&1
  status=$?
  set -e
  if (( status != 0 )); then
    rm -f -- "$tmp"
    if (( status == 124 )); then
      setup_status=timeout
    else
      setup_status=unavailable
    fi
    jq -cn --arg site "$name" --arg status "$setup_status" \
      '{ok:true, action:"setup-check", site:$site, status:$status, pending:0}'
    return 0
  fi
  pending=$(grep -Eic '(^|[[:space:]])pending([,[:space:]]|$)' "$tmp" 2>/dev/null || true)
  rm -f -- "$tmp"
  [[ "$pending" =~ ^[0-9]+$ ]] || pending=0
  if (( pending > 0 )); then
    jq -cn --arg site "$name" --argjson pending "$pending" \
      '{ok:true, action:"setup-check", site:$site, status:"pending", pending:$pending}'
  else
    jq -cn --arg site "$name" \
      '{ok:true, action:"setup-check", site:$site, status:"ready", pending:0}'
  fi
}


cmd_migrate_terminal() {
  [[ $# -eq 1 ]] || die "usage: yard migrate-terminal <project>"
  local name="$1" dir="" mise cli bin
  name_ok "$name" || die "unknown project"
  explain_site "$name"
  dir=$(site_dir "$name" || true)
  [[ -n "$dir" ]] || die "unknown project"
  if ! is_laravel_go "$dir" && ! is_laravel_rust "$dir"; then
    die "this project does not use Laravel for Go or Rust"
  fi
  cli=$(laravel_cli_bin || true)
  [[ -n "$cli" ]] && laravel_cli_ok || die "Install the Laravel CLI first."
  mise=$(mise_bin || true)
  [[ -n "$mise" ]] || die "mise is not installed"
  bin=$(terminal_bin || true)
  [[ -n "$bin" ]] || die "no terminal"
  if dry_line "terminal-command $bin --dir=$dir --hold -- $mise --cd $dir exec -- $cli migrate"; then
    jq -cn --arg site "$name" '{ok:true, action:"migrate-terminal", site:$site, dry:true}'
    return 0
  fi
  launch_terminal "$bin" "$dir" "$mise" --cd "$dir" exec -- "$cli" migrate \
    || die "could not open the project terminal"
  jq -cn --arg site "$name" '{ok:true, action:"migrate-terminal", site:$site, dry:false}'
}


cmd_project_action() {
  [[ $# -eq 2 ]] || die "usage: yard project-action <project> <composer|npm|build>"
  local name="$1" action="$2" dir="" bin mise
  name_ok "$name" || die "unknown project"
  explain_site "$name"
  dir=$(site_dir "$name" || true)
  [[ -n "$dir" ]] || die "unknown project"
  case "$action" in
    composer) [[ -f "$dir/composer.json" && ! -L "$dir/composer.json" ]] || die "this project has no Composer manifest" ;;
    npm) [[ -f "$dir/package.json" && ! -L "$dir/package.json" ]] || die "this project has no npm manifest" ;;
    build) [[ -f "$dir/package.json" && ! -L "$dir/package.json" ]] || die "this project has no npm manifest" ;;
    *) die "unknown project action" ;;
  esac
  bin=$(terminal_bin || true)
  [[ -n "$bin" ]] || die "no terminal"
  mise=$(mise_bin || true)
  [[ -n "$mise" ]] || die "mise is not installed"
  case "$action" in
    composer) set -- "$mise" --cd "$dir" exec -- composer install ;;
    npm) set -- "$mise" --cd "$dir" exec -- npm install ;;
    build) set -- "$mise" --cd "$dir" exec -- npm run build ;;
  esac
  if dry_line "project-action $bin --dir=$dir --hold -- $*"; then
    jq -cn --arg site "$name" --arg action "$action" \
      '{ok:true, action:"project-action", site:$site, step:$action, dry:true}'
    return 0
  fi
  launch_terminal "$bin" "$dir" "$@" || die "could not open the project terminal"
  jq -cn --arg site "$name" --arg action "$action" \
    '{ok:true, action:"project-action", site:$site, step:$action, dry:false}'
}


cmd_open() {
  [[ $# -eq 2 ]] || die "usage: yard open <project> <browser|editor|terminal|folder>"
  local name="$1" target="$2" dir bin port devkind
  name_ok "$name" || die "unknown project"
  explain_site "$name"
  dir=$(site_dir "$name" || true)
  [[ -n "$dir" ]] || die "unknown project"
  case "$target" in
    browser)
      devkind=$(dev_kind "$dir" || true)
      if [[ -n "$devkind" ]]; then
        open_dev "$name" "$dir" "$devkind"
      else
        [[ -n "$(site_public "$dir" || true)" ]] || die "this project has no public/index.php"
        port=$(port_for "$name")
        write_front_configs || die "could not store the site"
        launch_serve "$name" "$dir" "$port"
        open_site_url "$name"
        jq -cn --arg site "$name" --argjson port "$port" \
          '{ok:true, action:"open", site:$site, target:"browser", port:$port}'
      fi
      ;;
    editor)
      bin=$(editor_bin || true)
      [[ -n "$bin" ]] || die "no editor"
      if ! dry_line "edit $bin $dir"; then
        "$bin" "$dir" >/dev/null 2>&1 || die "could not open the editor"
      fi
      jq -cn --arg site "$name" '{ok:true, action:"open", site:$site, target:"editor", port:0}'
      ;;
    terminal)
      bin=$(terminal_bin || true)
      [[ -n "$bin" ]] || die "no terminal"
      if ! dry_line "terminal $bin --dir=$dir"; then
        launch_terminal "$bin" "$dir" || die "could not open the terminal"
      fi
      jq -cn --arg site "$name" '{ok:true, action:"open", site:$site, target:"terminal", port:0}'
      ;;
    folder)
      bin=$(opener_bin || true)
      [[ -n "$bin" ]] || die "could not open the folder"
      if ! dry_line "folder $bin $dir"; then
        "$bin" "$dir" >/dev/null 2>&1 || die "could not open the folder"
      fi
      jq -cn --arg site "$name" '{ok:true, action:"open", site:$site, target:"folder", port:0}'
      ;;
    *) die "unknown command" ;;
  esac
}

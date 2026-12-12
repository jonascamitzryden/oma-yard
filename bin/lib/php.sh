# Sourced by bin/yard. php helpers.

preferred_port() {
  local name="$1" sum=0 i c
  name_ok "$name" || return 1
  for ((i = 0; i < ${#name}; i++)); do
    printf -v c '%d' "'${name:i:1}"
    sum=$(( (sum * 33 + c) % 100 ))
  done
  printf '%s\n' $((8100 + sum))
}


save_port_file() {
  local state="$1" tmp name
  path_ok "$state" || return 1
  mkdir -p "$state" || return 1
  tmp=$(mktemp "$state/ports.tmp.XXXXXX")
  if ((${#PORT_ASSIGNED[@]})); then
    while IFS= read -r name; do
      name_ok "$name" || continue
      [[ "${PORT_ASSIGNED[$name]}" =~ ^81[0-9][0-9]$ ]] || continue
      printf '%s\t%s\n' "$name" "${PORT_ASSIGNED[$name]}"
    done < <(printf '%s\n' "${!PORT_ASSIGNED[@]}" | LC_ALL=C sort) > "$tmp"
  fi
  mv "$tmp" "$state/ports"
}


build_port_map() {
  local state="" name="" port="" want="" dir="" linked="" missing="" hidden="" i p site_rows="${1:-}"
  local -a names=() pending=()
  declare -gA PORT_ASSIGNED=()
  declare -gA PORT_USED=()
  declare -gA PORT_KNOWN=()
  PORT_MAP_READY=0
  if (($#)); then
    while IFS=$'\t' read -r name dir linked missing hidden; do
      name_ok "$name" || continue
      [[ -z "${PORT_KNOWN[$name]+x}" ]] || continue
      PORT_KNOWN[$name]=1
      names+=("$name")
    done <<< "$site_rows"
  else
    while IFS=$'\t' read -r name dir linked missing hidden; do
      name_ok "$name" || continue
      [[ -z "${PORT_KNOWN[$name]+x}" ]] || continue
      PORT_KNOWN[$name]=1
      names+=("$name")
    done < <(each_site)
  fi
  state=$(state_path || true)
  if [[ -n "$state" && -f "$state/ports" && ! -L "$state/ports" ]]; then
    while IFS=$'\t' read -r name port || [[ -n "${name:-}" ]]; do
      name_ok "$name" || continue
      [[ "$port" =~ ^81[0-9][0-9]$ ]] || continue
      [[ -n "${PORT_KNOWN[$name]+x}" ]] || continue
      [[ -z "${PORT_ASSIGNED[$name]+x}" ]] || continue
      [[ -z "${PORT_USED[$port]+x}" ]] || continue
      PORT_ASSIGNED[$name]=$port
      PORT_USED[$port]=$name
    done < "$state/ports"
  fi
  if ((${#names[@]})); then
    for name in "${names[@]}"; do
      [[ -z "${PORT_ASSIGNED[$name]+x}" ]] || continue
      pending+=("$name")
    done
  fi
  if ((${#pending[@]})); then
    while IFS= read -r name; do
      want=$(preferred_port "$name") || continue
      port=""
      for ((i = 0; i < 100; i++)); do
        p=$((8100 + (want - 8100 + i) % 100))
        [[ -n "${PORT_USED[$p]+x}" ]] && continue
        port=$p
        break
      done
      [[ "$port" =~ ^81[0-9][0-9]$ ]] || return 1
      PORT_ASSIGNED[$name]=$port
      PORT_USED[$port]=$name
    done < <(printf '%s\n' "${pending[@]}" | LC_ALL=C sort)
  fi
  PORT_MAP_READY=1
  # A test that has not chosen a state directory must not create the real ports file.
  if [[ -n "$state" && ( -n "${YARD_STATE:-}" || -z "${YARD_FAKE_LOG:-}" ) ]]; then
    save_port_file "$state" || return 1
  fi
}


port_for() {
  local name="$1"
  name_ok "$name" || return 1
  if [[ "${PORT_MAP_READY:-0}" != 1 ]]; then
    build_port_map || return 1
  fi
  [[ "${PORT_ASSIGNED[$name]:-}" =~ ^81[0-9][0-9]$ ]] || return 1
  printf '%s\n' "${PORT_ASSIGNED[$name]}"
}


proc_is_ours() {
  local pid="$1" port="$2" cmd
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  [[ "$port" =~ ^81[0-9][0-9]$ ]] || return 1
  [[ -r "/proc/$pid/cmdline" ]] || return 1
  cmd=$(tr '\0' ' ' 2>/dev/null < "/proc/$pid/cmdline" || true)
  [[ "$cmd" == *"php"* && "$cmd" == *"-S"* && "$cmd" == *"127.0.0.1:${port}"* ]]
}


proc_is_old_artisan() {
  local pid="$1" port="$2" cmd
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  [[ "$port" =~ ^81[0-9][0-9]$ ]] || return 1
  [[ -r "/proc/$pid/cmdline" ]] || return 1
  cmd=$(tr '\0' ' ' 2>/dev/null < "/proc/$pid/cmdline" || true)
  [[ "$cmd" == *"artisan"* && "$cmd" == *"serve"* && "$cmd" == *"--port=${port}"* && "$cmd" == *"127.0.0.1"* ]]
}


php_menu_error() {
  die "PHP is not installed. Open Install, Development, PHP."
}


php_missing_error() {
  die "PHP ${1} is not installed. Type it on the PHP page."
}


php_version_from_path() {
  local path="$1" rest version
  [[ "$path" == */mise/installs/php/* ]] || return 1
  rest=${path#*mise/installs/php/}
  version=${rest%%/*}
  version_ok "$version" || return 1
  printf '%s\n' "$version"
}


pin_matches() {
  local want="$1" have="$2"
  [[ "$have" == "$want" || "$have" == "$want."* ]]
}


lookup_site_php() {
  local dir="$1" mise pin where version
  path_ok "$dir" || { printf 'absent\n'; return 0; }
  pin=$(read_pin "$dir" php || true)
  if is_dry; then
    printf 'ok %s\n' "$pin"
    return 0
  fi
  mise=$(mise_bin || true)
  [[ -n "$mise" ]] || { printf 'absent\n'; return 0; }
  where=$("$mise" --cd "$dir" which php 2>/dev/null || true)
  where=${where//$'\r'/}
  where=${where%%$'\n'*}
  if [[ ! "$where" =~ ^/[A-Za-z0-9._+/-]+$ || "$where" != */mise/installs/php/* || ! -x "$where" ]]; then
    if [[ -n "$pin" ]]; then
      printf 'missing %s\n' "$pin"
    else
      printf 'absent\n'
    fi
    return 0
  fi
  # `latest` is a symlink to the concrete install. The running server's path uses that version.
  resolved=$(realpath -e "$where" 2>/dev/null || true)
  if [[ "$resolved" =~ ^/[A-Za-z0-9._+/-]+$ && "$resolved" == */mise/installs/php/* && -x "$resolved" ]]; then
    where="$resolved"
  fi
  version=$(php_version_from_path "$where" || true)
  if [[ -z "$version" ]]; then
    if [[ -n "$pin" ]]; then
      printf 'missing %s\n' "$pin"
    else
      printf 'absent\n'
    fi
    return 0
  fi
  if [[ -n "$pin" && "$pin" != "latest" && "$pin" != "lts" ]] && ! pin_matches "$pin" "$version"; then
    printf 'missing %s\n' "$pin"
    return 0
  fi
  printf 'ok %s %s\n' "$version" "$where"
}


proc_matches_php() {
  local pid="$1" version="$2" bin="$3" cmd
  [[ -r "/proc/$pid/cmdline" ]] || return 1
  cmd=$(tr '\0' ' ' 2>/dev/null < "/proc/$pid/cmdline" || true)
  if [[ -n "$bin" && "$cmd" == *"$bin"* ]]; then
    return 0
  fi
  if [[ -n "$version" && "$cmd" == *"php@${version}"* ]]; then
    return 0
  fi
  if [[ -n "$version" && "$cmd" == */mise/installs/php/"${version}"/* ]]; then
    return 0
  fi
  return 1
}


site_running() {
  local name="$1" port="$2" state pid
  name_ok "$name" || return 1
  [[ "$port" =~ ^81[0-9][0-9]$ ]] || return 1
  state=$(state_path || true)
  [[ -n "$state" && -f "$state/serve/$name.pid" ]] || return 1
  IFS= read -r pid < "$state/serve/$name.pid" || true
  pid=${pid//$'\r'/}
  proc_is_ours "$pid" "$port"
}


stop_ours() {
  local pid="$1" port="$2" i
  proc_is_ours "$pid" "$port" || return 0
  kill -TERM "$pid" 2>/dev/null || true
  for i in 1 2 3 4 5 6 7 8 9 10; do
    proc_is_ours "$pid" "$port" || return 0
    sleep 0.1
  done
  proc_is_ours "$pid" "$port" || return 0
  kill -KILL "$pid" 2>/dev/null || true
  sleep 0.1
  if proc_is_ours "$pid" "$port"; then
    return 1
  fi
}


stop_php_site() {
  local name="$1" port="$2" state pid
  name_ok "$name" || die "unknown project"
  [[ "$port" =~ ^81[0-9][0-9]$ ]] || die "invalid address"
  state=$(state_path || true)
  [[ -n "$state" && -f "$state/serve/$name.pid" && ! -L "$state/serve/$name.pid" ]] \
    || die "Yard did not start this server."
  IFS= read -r pid < "$state/serve/$name.pid" || true
  pid=${pid//$'\r'/}
  site_running "$name" "$port" || die "Yard did not start this server."
  if dry_line "stop $pid"; then
    jq -cn --arg site "$name" '{ok:true, action:"dev-stop", site:$site, kind:"php"}'
    return 0
  fi
  stop_ours "$pid" "$port" || die "could not stop the PHP server"
  rm -f -- "$state/serve/$name.pid" "$state/serve/$name.version"
  jq -cn --arg site "$name" '{ok:true, action:"dev-stop", site:$site, kind:"php"}'
}


serving_php() {
  local name="$1" port state pid token version=""
  SERVING_PHP=""
  if [[ "${PORT_MAP_READY:-0}" == 1 ]]; then
    port=${PORT_ASSIGNED[$name]:-}
  else
    port=$(port_for "$name" || true)
  fi
  [[ "$port" =~ ^81[0-9][0-9]$ ]] || return 0
  state=$(state_path || true)
  [[ -n "$state" && -f "$state/serve/$name.pid" ]] || return 0
  IFS= read -r pid < "$state/serve/$name.pid" || true
  pid=${pid//$'\r'/}
  proc_is_ours "$pid" "$port" || return 0
  while IFS= read -r token; do
    version=$(php_version_from_path "$token" || true)
    if [[ -z "$version" && "$token" == php@* ]]; then
      version=${token#php@}
      version_ok "$version" || version=""
    fi
    [[ -n "$version" ]] && break
  done < <(tr '\0' '\n' 2>/dev/null < "/proc/$pid/cmdline" || true)
  SERVING_PHP=$version
  printf '%s' "$version"
}


record_php_version() {
  local name="$1" version="$2" state
  version_ok "$version" || return 0
  state=$(ensure_state) || return 1
  mkdir -p "$state/serve"
  printf '%s\n' "$version" > "$state/serve/$name.version"
}


read_recorded_version() {
  local name="$1" state version=""
  state=$(state_path || true)
  [[ -n "$state" && -f "$state/serve/$name.version" ]] || return 1
  IFS= read -r version < "$state/serve/$name.version" || true
  version=${version//$'\r'/}
  version_ok "$version" || return 1
  printf '%s\n' "$version"
}


restart_site_php() {
  local name="$1" dir="$2" port
  name_ok "$name" || return 0
  path_ok "$dir" || return 0
  port=$(port_for "$name" || true)
  site_running "$name" "$port" || return 0
  launch_serve "$name" "$dir" "$port"
}


restart_unpinned_php() {
  local root root_real dir name pin port kind version bin
  while IFS=$'\t' read -r name dir linked missing hidden; do
    [[ "$hidden" == "0" && "$missing" == "0" && -n "$dir" ]] || continue
    [[ -n "$(site_public "$dir" || true)" ]] || continue
    pin=$(read_pin "$dir" php || true)
    [[ -z "$pin" ]] || continue
    port=$(port_for "$name" || true)
    site_running "$name" "$port" || continue
    read -r kind version bin <<<"$(lookup_site_php "$dir")"
    [[ "$kind" == "ok" ]] || continue
    launch_serve "$name" "$dir" "$port"
  done < <(each_site)
}


site_public() {
  local dir="$1" public index real
  public="$dir/public"
  index="$public/index.php"
  [[ -d "$public" && ! -L "$public" && -f "$index" && ! -L "$index" ]] || return 1
  real=$(realpath -e "$public" 2>/dev/null || true)
  [[ "$real" == "$public" ]] || return 1
  path_ok "$real" || return 1
  printf '%s\n' "$real"
}


ensure_listen_port() {
  printf '%s\n' 8099
}


write_router() {
  local name="$1" dir="$2" public="$3" state router tmp server=""
  name_ok "$name" || return 1
  path_ok "$dir" || return 1
  path_ok "$public" || return 1
  [[ "$public" == "$dir/public" ]] || return 1
  [[ "$name" != *..* && "$public" != *\'* ]] || return 1
  if [[ -f "$dir/server.php" && ! -L "$dir/server.php" ]]; then
    server=$(realpath -e "$dir/server.php" 2>/dev/null || true)
    [[ "$server" == "$dir/server.php" ]] || return 1
    path_ok "$server" || return 1
  fi
  state=$(ensure_state) || return 1
  mkdir -p "$state/routers" || return 1
  router="$state/routers/$name.php"
  tmp=$(mktemp "$state/routers/.router.XXXXXX")
  {
    printf '%s\n' '<?php'
    printf '$public = %s;\n' "'$public'"
    printf '$host = %s;\n' "'${name}.test'"
    if [[ -n "$server" ]]; then
      printf '$front = %s;\n' "'$server'"
    else
      printf '%s\n' '$front = null;'
    fi
    cat <<'EOF'
$_SERVER['SERVER_PORT'] = '80';
$_SERVER['HTTP_HOST'] = $host;
$_SERVER['SERVER_NAME'] = $host;
$_SERVER['HTTPS'] = 'off';
if (is_string($front)) {
    chdir($public);
    return require $front;
}
$uri = rawurldecode(parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) ?: '/');
if (!is_string($uri) || strpos($uri, chr(0)) !== false || strpos($uri, '..') !== false) {
    http_response_code(400);
    return true;
}
if ($uri !== '/' && $uri !== '' && is_file($public . $uri)) {
    return false;
}
require $public . '/index.php';
EOF
  } > "$tmp"
  mv "$tmp" "$router"
  printf '%s\n' "$router"
}


serving_port() {
  local name="$1" state pid port pidfile
  SERVING_PORT=0
  if [[ "${PORT_MAP_READY:-0}" == 1 ]]; then
    port=${PORT_ASSIGNED[$name]:-}
  else
    port=$(port_for "$name" || true)
  fi
  [[ "$port" =~ ^81[0-9][0-9]$ ]] || { printf '0\n'; return 0; }
  state_path >/dev/null || { printf '0\n'; return 0; }
  state=${STATE_PATH_VALUE:-}
  [[ -n "$state" ]] || { printf '0\n'; return 0; }
  pidfile="$state/serve/$name.pid"
  [[ -f "$pidfile" ]] || { printf '0\n'; return 0; }
  IFS= read -r pid < "$pidfile" || true
  pid=${pid//$'\r'/}
  if proc_is_ours "$pid" "$port"; then
    SERVING_PORT=$port
    printf '%s\n' "$port"
  else
    printf '0\n'
  fi
}


loopback_port_open() {
  local port="$1"
  [[ "$port" =~ ^[0-9]+$ ]] || return 1
  if [[ ",${YARD_PORT_BUSY:-}," == *",$port," ]]; then
    return 0
  fi
  if [[ -n "${YARD_FAKE_LOG:-}" ]]; then
    return 1
  fi
  timeout 0.2 bash -c 'echo >/dev/tcp/127.0.0.1/'"$port" >/dev/null 2>&1
}


missing_vendor() {
  local dir="$1" file
  path_ok "$dir" || return 1
  [[ -f "$dir/vendor/autoload.php" ]] && return 1
  for file in "$dir/artisan" "$dir/public/index.php"; do
    [[ -f "$file" && ! -L "$file" ]] || continue
    if grep -q 'vendor/autoload.php' "$file"; then
      return 0
    fi
  done
  return 1
}


php_error_line() {
  local log="$1" line=""
  [[ -f "$log" ]] || return 0
  line=$(grep -E '^PHP (Fatal error|Parse error):' "$log" | head -n 1 || true)
  if [[ -z "$line" ]]; then
    line=$(grep -E '^PHP Warning:' "$log" | head -n 1 || true)
  fi
  if [[ -z "$line" ]]; then
    line=$(grep -vE '^(Stack trace|#| *thrown in )' "$log" | tail -n 1 || true)
  fi
  line=${line//$'\r'/}
  sanitize "$line"
}


wait_ready() {
  local port="$1" pid="$2" log="$3" i err
  for i in 1 2 3 4 5 6 7 8 9 10; do
    if loopback_port_open "$port"; then
      return 0
    fi
    if [[ -n "$pid" ]] && ! kill -0 "$pid" 2>/dev/null; then
      break
    fi
    sleep 0.2
  done
  err=$(php_error_line "$log")
  [[ -n "$err" ]] || err="the site did not start"
  die "$err"
}


launch_serve() {
  local name="$1" dir="$2" port="$3"
  local state mise log pidfile pid public router
  local kind="" version="" bin="" tool="php" recorded=""
  name_ok "$name" || die "unknown project"
  path_ok "$dir" || die "unknown project"
  [[ "$port" =~ ^81[0-9][0-9]$ ]] || die "invalid address"
  public=$(site_public "$dir" || true)
  [[ -n "$public" ]] || die "this project has no public/index.php"
  if missing_vendor "$dir"; then
    die "This project has no installed dependencies. Run composer install in the project folder."
  fi
  mise=$(mise_bin || true)
  [[ -n "$mise" ]] || php_menu_error
  read -r kind version bin <<<"$(lookup_site_php "$dir")"
  case "$kind" in
    ok) ;;
    missing) php_missing_error "$version" ;;
    *) php_menu_error ;;
  esac
  if [[ -n "$version" ]]; then
    tool="php@${version}"
  fi
  router=$(write_router "$name" "$dir" "$public") || die "could not store the site"
  path_ok "$router" || die "could not store the site"
  state=$(ensure_state) || die "could not store the site"
  mkdir -p "$state/serve"
  log="$state/serve/$name.log"
  pidfile="$state/serve/$name.pid"
  recorded=$(read_recorded_version "$name" || true)
  if [[ -f "$pidfile" ]]; then
    IFS= read -r pid < "$pidfile" || true
    pid=${pid//$'\r'/}
    if proc_is_ours "$pid" "$port"; then
      if proc_matches_php "$pid" "$version" "$bin"; then
        record_php_version "$name" "$version"
        return 0
      fi
      stop_ours "$pid" "$port" || die "that address is already in use"
    elif proc_is_old_artisan "$pid" "$port"; then
      kill -TERM "$pid" 2>/dev/null || true
      sleep 0.2
    fi
  fi
  # A dry run has no listener. The version file is the stand-in for the process it already started.
  if [[ -n "$version" && "$recorded" == "$version" ]] && is_dry && ! site_running "$name" "$port"; then
    return 0
  fi
  if loopback_port_open "$port"; then
    die "that address is already in use"
  fi
  record_php_version "$name" "$version"
  local ini_dir="" serve_line prepend="" dump_flag="" dump_env=()
  ini_dir=$(php_ini_scan "$version" || true)
  prepend="$(plugin_root)/bin/dump-prepend.php"
  if [[ -f "$prepend" && ! -L "$prepend" ]] && path_ok "$prepend"; then
    dump_flag="-d auto_prepend_file=$prepend"
    dump_env=(YARD_DUMP_DIR="$state/dumps" YARD_DUMP_SITE="$name")
  fi
  serve_line="serve $mise --cd $dir exec -- $tool ${dump_flag:-} -S 127.0.0.1:$port -t $public $router"
  if [[ -n "$ini_dir" ]]; then
    serve_line="$serve_line PHP_INI_SCAN_DIR=:$ini_dir"
  fi
  if dry_line "$serve_line"; then
    return 0
  fi
  [[ -x /usr/bin/setsid ]] || die "could not start the site"
  # php@8.4 is not a program. mise exec runs the resolved binary.
  # The prepend file captures dump() into Yard's state. It is not a second server.
  if [[ -n "$ini_dir" ]]; then
    setsid env "${dump_env[@]}" "PHP_INI_SCAN_DIR=:$ini_dir" "$mise" --cd "$dir" exec -- "$bin" ${dump_flag:-} -S "127.0.0.1:$port" -t "$public" "$router" >"$log" 2>&1 </dev/null &
  else
    setsid env "${dump_env[@]}" "$mise" --cd "$dir" exec -- "$bin" ${dump_flag:-} -S "127.0.0.1:$port" -t "$public" "$router" >"$log" 2>&1 </dev/null &
  fi
  pid=$!
  printf '%s\n' "$pid" > "$pidfile"
  [[ "$pid" =~ ^[0-9]+$ ]] || die "the site did not start"
  wait_ready "$port" "$pid" "$log"
}


ini_value_ok() {
  [[ "$1" =~ ^(-1|[0-9]+[KMG]?)$ ]]
}


versions_match() {
  local a="$1" b="$2"
  [[ -n "$a" && -n "$b" ]] || return 1
  [[ "$a" == "$b" || "$a" == "$b."* || "$b" == "$a."* ]]
}


update_spec() {
  local version="$1" dots
  version_ok "$version" || return 1
  dots=${version//[^.]/}
  if [[ ${#dots} -ge 2 ]]; then
    printf '%s\n' "${version%.*}"
  else
    printf '%s\n' "$version"
  fi
}


active_tool_version() {
  local tool="$1" mise ls_json version=""
  known_tool "$tool" || return 1
  mise=$(mise_bin || true)
  [[ -n "$mise" ]] || return 1
  ls_json=$("$mise" ls --json 2>/dev/null || true)
  jq -e 'type == "object"' >/dev/null 2>&1 <<<"$ls_json" || return 1
  version=$(jq -r --arg id "$(mise_id "$tool")" '
    .[$id] // [] | map(select(.installed == true and .active == true)) | .[0].version // empty
  ' <<<"$ls_json" 2>/dev/null || true)
  version_ok "$version" || return 1
  printf '%s\n' "$version"
}


version_holder() {
  local tool="$1" version="$2" active="" root root_real dir name pin serving
  known_tool "$tool" || return 1
  version_ok "$version" || return 1
  active=$(active_tool_version "$tool" || true)
  if versions_match "$version" "$active"; then
    printf 'global\n'
    return 0
  fi
  while IFS=$'\t' read -r name dir linked missing hidden; do
    [[ "$missing" == "0" && -n "$dir" ]] || continue
    pin=$(read_pin "$dir" "$tool" || true)
    if versions_match "$version" "$pin"; then
      printf '%s\n' "$name"
      return 0
    fi
    if [[ "$tool" == "php" ]]; then
      serving=$(serving_php "$name")
      if versions_match "$version" "$serving"; then
        printf '%s\n' "$name"
        return 0
      fi
    fi
  done < <(each_site)
  return 1
}


php_ini_dir() {
  local version="$1" state dir
  version_ok "$version" || return 1
  state=$(state_path) || return 1
  dir="$state/php/$version"
  path_ok "$dir" || return 1
  printf '%s\n' "$dir"
}


php_install_dir() {
  local version="$1" mise install=""
  version_ok "$version" || return 1
  mise=$(mise_bin || true)
  [[ -n "$mise" ]] || return 1
  install=$("$mise" where "php@${version}" 2>/dev/null || true)
  install=${install//$'\r'/}
  install=${install%%$'\n'*}
  [[ "$install" =~ ^/[A-Za-z0-9._+/-]+$ && "$install" == */mise/installs/php/"$version" && -d "$install" && ! -L "$install" ]] || return 1
  printf '%s\n' "$install"
}


xdebug_status_for() {
  local version="$1" install php ext_dir module conf link="" owned_config status
  install=$(php_install_dir "$version" || true)
  [[ -n "$install" ]] || { printf 'unavailable\n'; return 0; }
  php="$install/bin/php"
  [[ -x "$php" && ! -L "$php" ]] || { printf 'unavailable\n'; return 0; }
  conf="$install/etc/php/conf.d/98-yard-xdebug.ini"
  if [[ -L "$conf" ]]; then link=$(readlink -- "$conf" 2>/dev/null || true); fi
  owned_config="$(php_ini_dir "$version")/98-yard-xdebug.ini"
  status=disabled
  if "$php" -r 'exit(extension_loaded("xdebug") ? 0 : 1);' >/dev/null 2>&1; then
    if [[ "$link" == "$owned_config" ]]; then status=enabled; else status=external; fi
  elif [[ "$link" == "$owned_config" ]]; then
    status=broken
  else
    ext_dir=$("$php" -r 'echo ini_get("extension_dir");' 2>/dev/null || true)
    path_ok "$ext_dir" || ext_dir=""
    module="$ext_dir/xdebug.so"
    if [[ -z "$ext_dir" || ! -f "$module" || -L "$module" ]]; then status=unavailable; fi
  fi
  printf '%s\n' "$status"
}


cmd_xdebug() {
  local action="${1:-}" version="${2:-}" all="" versions="" item status install php confdir state file tmp module ext_dir config_link=""
  case "$action" in
    status)
      [[ $# -eq 1 ]] || die "usage: yard xdebug status"
      local mise
      mise=$(mise_bin || true)
      if [[ -n "$mise" ]]; then
        all=$("$mise" ls --json 2>/dev/null || true)
        jq -e 'type == "object"' >/dev/null 2>&1 <<<"$all" || all='{}'
      fi
      versions=$(jq -r '.php // [] | .[] | select(.installed == true) | .version // empty' <<<"$all" \
        | while IFS= read -r item; do version_ok "$item" && printf '%s\n' "$item"; done \
        | sort -Vu | while IFS= read -r item; do
          status=$(xdebug_status_for "$item")
          printf '%s\t%s\n' "$item" "$status"
        done | jq -Rsc 'split("\n") | map(select(length > 0) | split("\t") | {version:.[0], status:.[1]})')
      [[ "$versions" == \[*\] ]] || versions='[]'
      jq -cn --argjson versions "$versions" '{ok:true, versions:$versions}'
      ;;
    enable|disable)
      [[ $# -eq 2 ]] || die "usage: yard xdebug <enable|disable> <version>"
      version_ok "$version" && [[ "$version" =~ ^[0-9]+(\.[0-9]+){1,3}$ ]] || die "invalid version"
      install=$(php_install_dir "$version" || true)
      [[ -n "$install" ]] || die "PHP version is not installed through mise"
      php="$install/bin/php"
      [[ -x "$php" && ! -L "$php" ]] || die "PHP is not installed for that version"
      confdir="$install/etc/php/conf.d"
      [[ -d "$confdir" && ! -L "$confdir" ]] || die "PHP configuration folder is unavailable"
      state=$(ensure_state) || die "could not store Xdebug settings"
      [[ -d "$state" && ! -L "$state" && ! -L "$state/php" ]] || die "could not store Xdebug settings"
      mkdir -p "$state/php" || die "could not store Xdebug settings"
      state="$state/php/$version"
      [[ ! -L "$state" ]] || die "could not store Xdebug settings"
      mkdir -p "$state" || die "could not store Xdebug settings"
      [[ -d "$state" && ! -L "$state" ]] || die "could not store Xdebug settings"
      chmod 700 "$state" || die "could not store Xdebug settings"
      file="$state/98-yard-xdebug.ini"
      config_link="$confdir/98-yard-xdebug.ini"
      if [[ "$action" == enable ]]; then
        status=$(xdebug_status_for "$version")
        [[ "$status" != unavailable ]] || die "Xdebug is not installed for this PHP version"
        if [[ "$status" == enabled ]]; then
          jq -cn --arg action "$action" --arg version "$version" \
            '{ok:true, action:$action, version:$version, status:"enabled", restartRequired:false}'
          return 0
        fi
        [[ "$status" != external ]] || die "Xdebug is already enabled by other PHP configuration"
        ext_dir=$("$php" -r 'echo ini_get("extension_dir");' 2>/dev/null || true)
        path_ok "$ext_dir" || die "Xdebug extension folder is unavailable"
        module="$ext_dir/xdebug.so"
        [[ -f "$module" && ! -L "$module" ]] || die "Xdebug extension is not installed for this PHP version"
        mkdir -p "$state" || die "could not store Xdebug settings"
        if [[ -e "$config_link" || -L "$config_link" ]]; then
          [[ -L "$config_link" && "$(readlink -- "$config_link" 2>/dev/null || true)" == "$file" ]] || die "PHP configuration already uses that Xdebug filename"
        fi
        tmp=$(mktemp "$state/.xdebug.XXXXXX") || die "could not store Xdebug settings"
        printf 'zend_extension=%s\n' "$module" > "$tmp"
        chmod 600 "$tmp"
        mv -f -- "$tmp" "$file" || die "could not store Xdebug settings"
        ln -sfn -- "$file" "$config_link" || die "could not enable Xdebug"
        status=enabled
      else
        if [[ -e "$config_link" || -L "$config_link" ]]; then
          [[ -L "$config_link" && "$(readlink -- "$config_link" 2>/dev/null || true)" == "$file" ]] || die "PHP configuration already uses that Xdebug filename"
          rm -f -- "$config_link" || die "could not disable Xdebug"
        elif "$php" -r 'exit(extension_loaded("xdebug") ? 0 : 1);' >/dev/null 2>&1; then
          die "Xdebug is enabled outside Yard; change its PHP configuration directly"
        fi
        rm -f -- "$file" || die "could not disable Xdebug"
        status=disabled
      fi
      jq -cn --arg action "$action" --arg version "$version" --arg status "$status" \
        '{ok:true, action:$action, version:$version, status:$status, restartRequired:true}'
      ;;
    *) die "usage: yard xdebug <status|enable|disable> [version]" ;;
  esac
}


php_ini_scan() {
  local version="$1" dir
  [[ -n "$version" ]] || return 1
  dir=$(php_ini_dir "$version" || true)
  [[ -n "$dir" && -f "$dir/99-yard.ini" ]] || return 1
  printf '%s\n' "$dir"
}


mise_php_bin() {
  local version="${1:-}" mise where="" install=""
  mise=$(mise_bin || true)
  [[ -n "$mise" ]] || return 1
  if [[ -n "$version" ]]; then
    version_ok "$version" || return 1
    install=$("$mise" where "php@${version}" 2>/dev/null || true)
    install=${install//$'\r'/}
    install=${install%%$'\n'*}
    where="$install/bin/php"
  else
    where=$("$mise" which php 2>/dev/null || true)
    where=${where//$'\r'/}
    where=${where%%$'\n'*}
  fi
  [[ "$where" =~ ^/[A-Za-z0-9._+/-]+$ && "$where" == */mise/installs/php/* && -x "$where" ]] || return 1
  printf '%s\n' "$where"
}


ini_bytes() {
  local value="$1" number unit
  [[ "$value" == "-1" ]] && { printf '0\n'; return 0; }
  ini_value_ok "$value" || return 1
  number=${value%[KMG]}
  unit=${value#"$number"}
  case "$unit" in
    K) number=$((number * 1024)) ;;
    M) number=$((number * 1024 * 1024)) ;;
    G) number=$((number * 1024 * 1024 * 1024)) ;;
  esac
  printf '%s\n' "$number"
}


link_yard_ini() {
  local version="$1" file="$2" mise install="" conf
  version_ok "$version" || return 0
  path_ok "$file" || return 0
  [[ -f "$file" ]] || return 0
  mise=$(mise_bin || true)
  [[ -n "$mise" ]] || return 0
  install=$("$mise" where "php@${version}" 2>/dev/null || true)
  install=${install//$'\r'/}
  install=${install%%$'\n'*}
  [[ "$install" == */mise/installs/php/* ]] || return 0
  path_ok "$install" || return 0
  conf="$install/etc/php/conf.d"
  [[ -d "$conf" && ! -L "$conf" ]] || return 0
  path_ok "$conf" || return 0
  ln -sfn "$file" "$conf/99-yard.ini" || true
}


restart_matching_php() {
  local version="$1" root root_real dir name pin serving port state pid
  version_ok "$version" || return 0
  while IFS=$'\t' read -r name dir linked missing hidden; do
    [[ "$hidden" == "0" && "$missing" == "0" && -n "$dir" ]] || continue
    [[ -n "$(site_public "$dir" || true)" ]] || continue
    port=$(port_for "$name" || true)
    site_running "$name" "$port" || continue
    pin=$(read_pin "$dir" php || true)
    serving=$(serving_php "$name")
    if ! versions_match "$version" "$pin" && ! versions_match "$version" "$serving"; then
      continue
    fi
    state=$(state_path || true)
    [[ -n "$state" ]] || continue
    rm -f "$state/serve/$name.version"
    if [[ -f "$state/serve/$name.pid" ]]; then
      IFS= read -r pid < "$state/serve/$name.pid" || true
      pid=${pid//$'\r'/}
      stop_ours "$pid" "$port" || die "that address is already in use"
    fi
    launch_serve "$name" "$dir" "$port"
  done < <(each_site)
}


read_php_values() {
  local php="$1" scan="${2:-}" out memory upload post ini
  [[ -x "$php" ]] || return 1
  if [[ -n "$scan" ]]; then
    path_ok "$scan" || return 1
    out=$(PHP_INI_SCAN_DIR=":$scan" "$php" -r 'echo ini_get("memory_limit"), "\n", ini_get("upload_max_filesize"), "\n", ini_get("post_max_size"), "\n", (php_ini_loaded_file() ?: ""), "\n";' 2>/dev/null || true)
  else
    out=$("$php" -r 'echo ini_get("memory_limit"), "\n", ini_get("upload_max_filesize"), "\n", ini_get("post_max_size"), "\n", (php_ini_loaded_file() ?: ""), "\n";' 2>/dev/null || true)
  fi
  memory=$(printf '%s\n' "$out" | sed -n '1p')
  upload=$(printf '%s\n' "$out" | sed -n '2p')
  post=$(printf '%s\n' "$out" | sed -n '3p')
  ini=$(printf '%s\n' "$out" | sed -n '4p')
  memory=${memory//$'\r'/}
  upload=${upload//$'\r'/}
  post=${post//$'\r'/}
  ini=${ini//$'\r'/}
  ini_value_ok "$memory" || memory=""
  ini_value_ok "$upload" || upload=""
  ini_value_ok "$post" || post=""
  path_ok "$ini" || ini=""
  printf '%s\n' "$memory" "$upload" "$post" "$ini"
}


cmd_phpini() {
  if [[ "${1:-}" == "save" ]]; then
    shift
    cmd_phpini_save "$@"
    return
  fi
  if [[ "${1:-}" == "open" ]]; then
    shift
    cmd_phpini_open "$@"
    return
  fi
  [[ $# -le 1 ]] || die "usage: yard phpini [version]"
  local version="${1:-}" php="" root="" memory="" upload="" post="" ini="" yard="" scan="" ini_read="" values=""
  if [[ -n "$version" ]]; then
    version_ok "$version" || die "invalid version"
  fi
  php=$(mise_php_bin "$version" || true)
  if [[ -z "$php" && -z "$version" ]]; then
    root=$(bin_root)
    php="$root/php"
  fi
  [[ -n "$php" && -x "$php" ]] || die "PHP is not installed. Open Install, Development, PHP."
  if [[ -n "$version" ]]; then
    yard=$(php_ini_dir "$version" || true)
    if [[ -n "$yard" && -f "$yard/99-yard.ini" ]]; then
      ini="$yard/99-yard.ini"
      scan="$yard"
    fi
  fi
  values=$(read_php_values "$php" "$scan" || true)
  memory=$(printf '%s\n' "$values" | sed -n '1p')
  upload=$(printf '%s\n' "$values" | sed -n '2p')
  post=$(printf '%s\n' "$values" | sed -n '3p')
  ini_read=$(printf '%s\n' "$values" | sed -n '4p')
  if [[ -z "$ini" ]]; then
    ini="$ini_read"
  fi
  jq -cn --arg memory "$memory" --arg upload "$upload" --arg post "$post" --arg ini "$ini" --arg version "$version" \
    '{ok:true, action:"phpini", memory:$memory, upload:$upload, post:$post, ini:$ini, version:$version}'
}


cmd_phpini_save() {
  [[ $# -eq 3 ]] || die "usage: yard phpini save <version> <memory> <upload>"
  local version="$1" memory="$2" upload="$3" dir file tmp post="" current="" up_bytes post_bytes
  version_ok "$version" || die "invalid version"
  ini_value_ok "$memory" || die "invalid memory limit"
  ini_value_ok "$upload" || die "invalid upload size"
  dir=$(php_ini_dir "$version") || die "could not store the settings"
  mkdir -p "$dir" || die "could not store the settings"
  file="$dir/99-yard.ini"
  path_ok "$file" || die "could not store the settings"
  post="$upload"
  if [[ -f "$file" ]]; then
    current=$(sed -n 's/^post_max_size=//p' "$file" | head -n 1 || true)
    if ini_value_ok "$current"; then
      up_bytes=$(ini_bytes "$upload")
      post_bytes=$(ini_bytes "$current")
      if [[ "$current" == "-1" || "$post_bytes" -ge "$up_bytes" ]]; then
        post="$current"
      fi
    fi
  fi
  tmp=$(mktemp "$dir/.ini.XXXXXX")
  printf 'memory_limit=%s\nupload_max_filesize=%s\npost_max_size=%s\n' "$memory" "$upload" "$post" > "$tmp"
  mv "$tmp" "$file"
  link_yard_ini "$version" "$file"
  restart_matching_php "$version"
  jq -cn --arg version "$version" --arg ini "$file" \
    '{ok:true, action:"phpini", step:"save", version:$version, ini:$ini}'
}


cmd_phpini_open() {
  [[ $# -eq 1 ]] || die "usage: yard phpini open <version>"
  local version="$1" dir file bin
  version_ok "$version" || die "invalid version"
  dir=$(php_ini_dir "$version") || die "could not store the settings"
  mkdir -p "$dir" || die "could not store the settings"
  file="$dir/99-yard.ini"
  path_ok "$file" || die "could not store the settings"
  if [[ ! -f "$file" ]]; then
    printf 'memory_limit=128M\nupload_max_filesize=2M\npost_max_size=8M\n' > "$file"
  fi
  bin=$(editor_bin || true)
  [[ -n "$bin" ]] || die "no editor"
  if ! dry_line "edit $bin $file"; then
    "$bin" "$file" >/dev/null 2>&1 || die "could not open the editor"
  fi
  jq -cn --arg version "$version" --arg ini "$file" \
    '{ok:true, action:"phpini", step:"open", version:$version, ini:$ini}'
}

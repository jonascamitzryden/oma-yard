# Sourced by bin/yard. services helpers.

config_home() {
  local dir
  if [[ -n "${XDG_CONFIG_HOME:-}" ]]; then
    path_ok "$XDG_CONFIG_HOME" || return 1
    printf '%s\n' "$XDG_CONFIG_HOME"
    return 0
  fi
  [[ -n "${HOME:-}" ]] || return 1
  dir=$HOME/.config
  path_ok "$dir" || return 1
  printf '%s\n' "$dir"
}


mailpit_unit() {
  local home
  home=$(config_home || true)
  [[ -n "$home" ]] || return 1
  printf '%s\n' "$home/systemd/user/mailpit.service"
}


systemctl_bin() {
  if [[ -n "${YARD_SYSTEMCTL:-}" ]]; then
    hook_bin "$YARD_SYSTEMCTL"
    return
  fi
  [[ -x /usr/bin/systemctl ]] || return 1
  printf '%s\n' /usr/bin/systemctl
}


mailpit_bin() {
  local root candidate
  root=$(bin_root)
  candidate="$root/mailpit"
  if [[ -f "$candidate" && -x "$candidate" ]]; then
    printf '%s\n' "$candidate"
    return 0
  fi
  if [[ "$root" == "/usr/bin" && -n "${HOME:-}" ]]; then
    candidate="$HOME/.local/libexec/mailpit"
    if path_ok "$candidate" && [[ -f "$candidate" && -x "$candidate" ]]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  fi
  return 1
}


mailpit_version() {
  local bin out version
  bin=$(mailpit_bin || true)
  [[ -n "$bin" ]] || return 0
  out=$(timeout 3 "$bin" version 2>/dev/null || true)
  version=$(printf '%s\n' "$out" | grep -Eo '[0-9]+\.[0-9]+(\.[0-9]+){0,2}' | head -n 1 || true)
  version_ok "$version" || version=""
  printf '%s' "$version"
}


mailpit_running() {
  local bin out
  bin=$(systemctl_bin || true)
  [[ -n "$bin" ]] || return 1
  out=$("$bin" --user is-active mailpit 2>/dev/null || true)
  out=${out//$'\r'/}
  out=${out%%$'\n'*}
  [[ "$out" == "active" ]]
}


service_catalog() {
  printf '%s\n' \
    'mailpit|mail|user' \
    'mysql|database|docker' \
    'mariadb|database|docker' \
    'postgresql|database|docker' \
    'mongodb|database|docker' \
    'redis|cache|docker' \
    'valkey|cache|docker' \
    'meilisearch|search|docker' \
    'typesense|search|docker' \
    'minio|storage|docker'
}


service_known() {
  case "$1" in
    mailpit|mysql|mariadb|postgresql|mongodb|redis|valkey|meilisearch|typesense|minio) return 0 ;;
  esac
  return 1
}


service_dir() {
  local state
  state=$(state_path || true)
  [[ -n "$state" ]] || return 1
  printf '%s\n' "$state/services"
}


service_mark() {
  local dir mark="$1"
  service_known "$mark" || return 1
  dir=$(service_dir || true)
  [[ -n "$dir" ]] || return 1
  [[ -f "$dir/$mark" && ! -L "$dir/$mark" ]]
}


service_port_open() {
  local port="$1"
  [[ "$port" =~ ^[0-9]+$ ]] || return 1
  if [[ ",${YARD_PORT_BUSY:-}," == *",$port," ]]; then
    return 0
  fi
  if [[ -n "${YARD_FAKE_LOG:-}" ]]; then
    return 1
  fi
  timeout 0.2 bash -c "echo >/dev/tcp/127.0.0.1/${port}" >/dev/null 2>&1
}


port_3306_busy() {
  service_mark mysql && return 0
  service_mark mariadb && return 0
  service_port_open 3306
}


port_6379_busy() {
  service_mark redis && return 0
  service_mark valkey && return 0
  service_port_open 6379
}


service_release() {
  case "$1" in
    mysql) printf '%s\n' 8.4 ;;
    mariadb) printf '%s\n' 11.8 ;;
    postgresql) printf '%s\n' 18 ;;
    redis) printf '%s\n' 7 ;;
    mongodb) printf '%s\n' noble ;;
    meilisearch) printf '%s\n' 1.12 ;;
    typesense) printf '%s\n' 27.1 ;;
    minio) printf '%s\n' latest ;;
    *) printf '\n' ;;
  esac
}


service_port() {
  case "$1" in
    mysql|mariadb) printf '%s\n' 3306 ;;
    postgresql) printf '%s\n' 5432 ;;
    redis) printf '%s\n' 6379 ;;
    mongodb) printf '%s\n' 27017 ;;
    meilisearch) printf '%s\n' 7700 ;;
    typesense) printf '%s\n' 8108 ;;
    minio) printf '%s\n' 9001 ;;
    mailpit) printf '%s\n' 8025 ;;
    *) printf '%s\n' 0 ;;
  esac
}


service_container() {
  case "$1" in
    mysql) printf '%s\n' yard-mysql ;;
    mariadb) printf '%s\n' yard-mariadb ;;
    postgresql) printf '%s\n' yard-postgres ;;
    redis) printf '%s\n' yard-redis ;;
    mongodb) printf '%s\n' yard-mongodb ;;
    meilisearch) printf '%s\n' yard-meilisearch ;;
    typesense) printf '%s\n' yard-typesense ;;
    minio) printf '%s\n' yard-minio ;;
    *) return 1 ;;
  esac
}


database_service() {
  case "$1" in
    mysql|mariadb|postgresql|mongodb) return 0 ;;
  esac
  return 1
}


service_volume() {
  case "$1" in
    mysql|mariadb) printf '%s\n' /var/lib/mysql ;;
    postgresql) printf '%s\n' /var/lib/postgresql ;;
    mongodb) printf '%s\n' /data/db ;;
    *) return 1 ;;
  esac
}


service_data_root() {
  local state
  state=$(state_path || true)
  [[ -n "$state" ]] || return 1
  path_ok "$state" || return 1
  printf '%s\n' "$state/service-data"
}


service_data_dir() {
  local id="$1" root
  service_known "$id" || return 1
  root=$(service_data_root || true)
  [[ -n "$root" ]] || return 1
  printf '%s\n' "$root/$id"
}


# Prints the data directory only when it is a real directory directly under
# the service-data root. A symlink, or a path that resolves somewhere else,
# is not this service's data.
data_dir_owned() {
  local id="$1" root dir real parent
  dir=$(service_data_dir "$id" || true)
  root=$(service_data_root || true)
  [[ -n "$dir" && -n "$root" ]] || return 1
  [[ -d "$dir" && ! -L "$dir" ]] || return 1
  real=$(realpath -e "$dir") || return 1
  parent=$(realpath -e "$root") || return 1
  [[ "$real" == "$parent/$id" ]] || return 1
  path_ok "$real" || return 1
  printf '%s\n' "$real"
}


ensure_service_data() {
  local id="$1" root dir
  root=$(service_data_root || true)
  dir=$(service_data_dir "$id" || true)
  [[ -n "$root" && -n "$dir" ]] || return 1
  path_ok "$dir" || return 1
  if [[ -L "$dir" || ( -e "$dir" && ! -d "$dir" ) ]]; then
    return 1
  fi
  mkdir -p -- "$dir"
  chmod 700 "$root" || true
  chmod 700 "$dir" || true
  data_dir_owned "$id"
}


remove_owned_data() {
  local real
  real=$(data_dir_owned "$1" || true)
  [[ -n "$real" ]] || return 0
  rm -rf -- "$real"
}


db_name_ok() {
  [[ "$1" =~ ^[A-Za-z][A-Za-z0-9_]{0,62}$ ]]
}


port_comm_ok() {
  [[ "$1" =~ ^[A-Za-z0-9_.-]{1,32}$ ]]
}


port_listener_comm() {
  local port="$1" line comm ss
  [[ "$port" =~ ^[0-9]+$ ]] || return 1
  if [[ -n "${YARD_PORT_OWNER:-}" ]]; then
    [[ "$YARD_PORT_OWNER" == "$port:"* ]] || return 1
    comm="${YARD_PORT_OWNER#*:}"
    port_comm_ok "$comm" || return 1
    printf '%s\n' "$comm"
    return 0
  fi
  if [[ -n "${YARD_FAKE_LOG:-}" ]]; then
    return 1
  fi
  if [[ -n "${YARD_SS:-}" ]]; then
    ss=$(hook_bin "$YARD_SS" || true)
  else
    [[ -x /usr/bin/ss ]] || return 1
    ss=/usr/bin/ss
  fi
  [[ -n "$ss" ]] || return 1
  while IFS= read -r line; do
    [[ "$line" =~ users:\(\(\"([A-Za-z0-9_.-]{1,32})\",pid= ]] || continue
    comm="${BASH_REMATCH[1]}"
    port_comm_ok "$comm" || continue
    printf '%s\n' "$comm"
    return 0
  done < <(timeout 2 "$ss" -H -ltnp "sport = :${port}" 2>/dev/null || true)
  return 1
}


port_busy_sentence() {
  local port="$1" comm
  [[ "$port" =~ ^[0-9]+$ ]] || port=0
  comm=$(port_listener_comm "$port" || true)
  if port_comm_ok "$comm"; then
    printf 'Port %s is used by %s.' "$port" "$comm"
  else
    printf 'Port %s is already in use.' "$port"
  fi
}


refuse_open_port() {
  local port="$1"
  [[ "$port" =~ ^[0-9]+$ ]] || return 0
  service_port_open "$port" || return 0
  die "$(port_busy_sentence "$port")"
}


# A mail file Yard is allowed to delete: the reported /tmp mailpit database,
# or mailpit.db inside this install's service-data directory. Nothing else.
mail_file_owned() {
  local path="$1" real root dir parent
  [[ -n "$path" ]] || return 1
  [[ -f "$path" && ! -L "$path" ]] || return 1
  real=$(realpath -e "$path") || return 1
  [[ "$real" == "$path" ]] || return 1
  if [[ "$real" =~ ^/tmp/mailpit-[0-9]+\.db$ ]]; then
    printf '%s\n' "$real"
    return 0
  fi
  root=$(service_data_root || true)
  [[ -n "$root" ]] || return 1
  dir="$root/mailpit"
  [[ -d "$dir" && ! -L "$dir" ]] || return 1
  parent=$(realpath -e "$dir") || return 1
  [[ "$real" == "$parent/mailpit.db" ]] || return 1
  path_ok "$real" || return 1
  printf '%s\n' "$real"
}


mail_sidecars_ok() {
  local real="$1" side target
  for side in "${real}-wal" "${real}-shm"; do
    [[ -e "$side" || -L "$side" ]] || continue
    [[ -f "$side" && ! -L "$side" ]] || return 1
    target=$(realpath -e "$side" || true)
    [[ "$target" == "$side" ]] || return 1
  done
  return 0
}


remove_owned_mail() {
  local real side
  real=$(mail_file_owned "$1" || true)
  [[ -n "$real" ]] || return 1
  mail_sidecars_ok "$real" || return 1
  for side in "${real}-wal" "${real}-shm"; do
    if [[ -f "$side" && ! -L "$side" ]]; then
      rm -f -- "$side"
    fi
  done
  rm -f -- "$real"
}


mailpit_unit_database() {
  local unit line path root
  unit=$(mailpit_unit || true)
  [[ -n "$unit" && -f "$unit" && ! -L "$unit" ]] || return 1
  line=$(grep -E '^ExecStart=' "$unit" | head -n 1 || true)
  [[ "$line" =~ --database[[:space:]]+([^[:space:]]+) ]] || return 1
  path="${BASH_REMATCH[1]}"
  path_ok "$path" || return 1
  root=$(service_data_root || true)
  if [[ -n "$root" && "$path" == "$root/mailpit/mailpit.db" ]]; then
    printf '%s\n' "$path"
    return 0
  fi
  if [[ "$path" =~ ^/tmp/mailpit-[0-9]+\.db$ && -f "$path" && ! -L "$path" ]]; then
    printf '%s\n' "$path"
    return 0
  fi
  return 1
}


mailpit_open_database() {
  local bin pid comm fd target
  bin=$(systemctl_bin || true)
  [[ -n "$bin" ]] || return 1
  pid=$("$bin" --user show -p MainPID --value mailpit 2>/dev/null || true)
  pid=${pid//$'\r'/}
  pid=${pid%%$'\n'*}
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  (( pid > 1 )) || return 1
  [[ -r "/proc/${pid}/comm" ]] || return 1
  comm=$(tr -d '\n' < "/proc/${pid}/comm" || true)
  [[ "$comm" == "mailpit" ]] || return 1
  for fd in /proc/"${pid}"/fd/*; do
    [[ -L "$fd" ]] || continue
    target=$(readlink -- "$fd" || true)
    [[ "$target" =~ ^/tmp/mailpit-[0-9]+\.db$ ]] || continue
    [[ -f "$target" && ! -L "$target" ]] || continue
    [[ "$(realpath -e "$target" 2>/dev/null || true)" == "$target" ]] || continue
    printf '%s\n' "$target"
    return 0
  done
  return 1
}


mailpit_data_path() {
  local path real root
  if [[ -n "${YARD_MAIL_DATA:-}" ]]; then
    path="${YARD_MAIL_DATA}"
  else
    path=$(mailpit_unit_database || true)
    if [[ -z "$path" && -z "${YARD_FAKE_LOG:-}" ]]; then
      path=$(mailpit_open_database || true)
    fi
  fi
  [[ -n "$path" ]] || return 1
  real=$(mail_file_owned "$path" || true)
  if [[ -n "$real" ]]; then
    printf '%s\n' "$real"
    return 0
  fi
  path_ok "$path" || return 1
  root=$(service_data_root || true)
  [[ -n "$root" && "$path" == "$root/mailpit/mailpit.db" ]] || return 1
  printf '%s\n' "$path"
}


service_health_word() {
  local running="$1" port="$2"
  if [[ "$running" != true ]]; then
    printf '%s\n' stopped
    return 0
  fi
  if [[ "$port" != 0 ]] && service_port_open "$port"; then
    printf '%s\n' healthy
  else
    printf '%s\n' down
  fi
}


mark_service() {
  local id="$1" dir old
  service_known "$id" || return 1
  dir=$(service_dir || true)
  [[ -n "$dir" ]] || return 1
  mkdir -p "$dir"
  chmod 700 "$dir" || true
  old=$(umask)
  umask 077
  printf 'ok\n' > "$dir/$id"
  umask "$old"
}


unmark_service() {
  local id="$1" dir mark
  service_known "$id" || return 1
  dir=$(service_dir || true)
  [[ -n "$dir" ]] || return 0
  mark="$dir/$id"
  if [[ -f "$mark" && ! -L "$mark" ]]; then
    rm -f "$mark"
  fi
  if [[ "$id" == meilisearch && -f "$dir/meilisearch.key" && ! -L "$dir/meilisearch.key" ]]; then
    rm -f "$dir/meilisearch.key"
  fi
}


meili_key() {
  local dir key
  dir=$(service_dir || true)
  [[ -n "$dir" && -f "$dir/meilisearch.key" && ! -L "$dir/meilisearch.key" ]] || return 0
  IFS= read -r key < "$dir/meilisearch.key" || true
  key=${key//$'\r'/}
  [[ "$key" =~ ^[0-9a-f]{32}$ ]] || return 0
  printf '%s\n' "$key"
}


new_meili_key() {
  local key dir old
  key=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
  [[ "$key" =~ ^[0-9a-f]{32}$ ]] || return 1
  dir=$(service_dir || true)
  [[ -n "$dir" ]] || return 1
  mkdir -p "$dir"
  chmod 700 "$dir" || true
  old=$(umask)
  umask 077
  printf '%s\n' "$key" > "$dir/meilisearch.key"
  chmod 600 "$dir/meilisearch.key" || true
  umask "$old"
  printf '%s\n' "$key"
}


docker_bin() {
  if [[ -n "${YARD_DOCKER:-}" ]]; then
    hook_bin "$YARD_DOCKER"
    return
  fi
  [[ -x /usr/bin/docker && -x /usr/bin/pkexec ]] || return 1
  printf '%s\n' /usr/bin/docker
}


run_docker() {
  local log status err
  local -a cmd=()
  if [[ -n "${YARD_DOCKER:-}" ]]; then
    cmd=("$(docker_bin)") || die "docker is not installed"
  else
    docker_bin >/dev/null || die "docker is not installed"
    cmd=(/usr/bin/pkexec /usr/bin/docker)
  fi
  if dry_line "${cmd[*]} $*"; then
    return 0
  fi
  log=$(mktemp)
  set +e
  "${cmd[@]}" "$@" >"$log" 2>&1
  status=$?
  set -e
  if (( status == 126 )); then
    rm -f "$log"
    cancel "cancelled"
  fi
  if (( status != 0 )); then
    err=$(sanitize "$(tail -n 5 "$log" | tr '\n' ' ')")
    rm -f "$log"
    [[ -n "$err" ]] || err="docker failed"
    die "$err"
  fi
  rm -f "$log"
}


mailpit_managed_bin() {
  local root
  if [[ -n "${YARD_BIN_ROOT:-}" ]]; then
    root=$(bin_root)
    printf '%s\n' "$root/mailpit"
    return
  fi
  [[ -n "${HOME:-}" ]] || return 1
  printf '%s\n' "$HOME/.local/libexec/mailpit"
}


mailpit_asset() {
  case "$(uname -m)" in
    x86_64) printf '%s\n' mailpit-linux-amd64.tar.gz ;;
    aarch64|arm64) printf '%s\n' mailpit-linux-arm64.tar.gz ;;
    *) return 1 ;;
  esac
}


cmd_services() {
  [[ $# -eq 0 ]] || die "services takes no arguments"
  local row id group kind unit="" installed running controllable version release port extra autostart secret obj busy=false
  local data_path="" health="stopped" port_owner="" port_busy=false
  local -a objects=()
  unit=$(mailpit_unit || true)
  if port_3306_busy; then
    busy=true
  fi
  while IFS= read -r row; do
    [[ -n "$row" ]] || continue
    IFS='|' read -r id group kind <<<"$row"
    token_ok "$id" || continue
    [[ "$group" == "mail" || "$group" == "database" || "$group" == "cache" || "$group" == "search" || "$group" == "storage" ]] || continue
    [[ "$kind" == "user" || "$kind" == "docker" ]] || continue
    installed=false
    running=false
    controllable=false
    version=""
    release=""
    port=0
    extra=0
    autostart=false
    secret=""
    if [[ "$id" == "mailpit" ]]; then
      if [[ -n "$unit" && -f "$unit" && ! -L "$unit" ]]; then
        installed=true
        controllable=true
        if grep -qx 'WantedBy=default.target' "$unit"; then
          autostart=true
        fi
      fi
      if mailpit_bin >/dev/null; then
        installed=true
        version=$(mailpit_version || true)
      fi
      if [[ "$installed" == true ]]; then
        port=8025
        extra=1025
      fi
      if [[ "$controllable" == true ]] && mailpit_running; then
        running=true
      fi
    elif service_mark "$id"; then
      installed=true
      controllable=true
      autostart=true
      release=$(service_release "$id")
      port=$(service_port "$id")
      if service_port_open "$port"; then
        running=true
      fi
      if [[ "$id" == meilisearch ]]; then
        secret=$(meili_key || true)
      fi
    fi
    if [[ "$installed" != true ]]; then
      continue
    fi
    data_path=""
    port_owner=""
    port_busy=false
    if [[ "$id" == mailpit ]]; then
      data_path=$(mailpit_data_path || true)
    else
      data_path=$(data_dir_owned "$id" || true)
    fi
    path_ok "$data_path" || data_path=""
    health=$(service_health_word "$running" "$port")
    if [[ "$running" != true && "$port" != 0 ]] && service_port_open "$port"; then
      port_busy=true
      port_owner=$(port_listener_comm "$port" || true)
      port_comm_ok "$port_owner" || port_owner=""
    fi
    obj=$(jq -cn \
      --arg id "$id" \
      --arg group "$group" \
      --arg kind "$kind" \
      --arg version "$version" \
      --arg release "$release" \
      --arg secret "$secret" \
      --arg dataPath "$data_path" \
      --arg health "$health" \
      --arg portOwner "$port_owner" \
      --argjson installed true \
      --argjson running "$([[ $running == true ]] && echo true || echo false)" \
      --argjson controllable "$([[ $controllable == true ]] && echo true || echo false)" \
      --argjson autostart "$([[ $autostart == true ]] && echo true || echo false)" \
      --argjson port "$port" \
      --argjson extraPort "$extra" \
      --argjson portBusy "$([[ $port_busy == true ]] && echo true || echo false)" \
      '{id:$id, group:$group, kind:$kind, version:$version, release:$release, secret:$secret, dataPath:$dataPath, health:$health, portOwner:$portOwner, installed:$installed, running:$running, controllable:$controllable, autostart:$autostart, port:$port, extraPort:$extraPort, portBusy:$portBusy}')
    objects+=("$obj")
  done < <(service_catalog)

  if (( ${#objects[@]} )); then
    printf '%s\n' "${objects[@]}" | jq -sc --argjson port3306 "$([[ $busy == true ]] && echo true || echo false)" \
      '{ok:true, port3306:$port3306, services:.}'
  else
    jq -cn --argjson port3306 "$([[ $busy == true ]] && echo true || echo false)" \
      '{ok:true, port3306:$port3306, services:[]}'
  fi
}


mailpit_archive_ok() {
  local archive="$1" line kind name saw=0
  [[ -f "$archive" && ! -L "$archive" ]] || return 1
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ -n "$line" ]] || continue
    kind="${line:0:1}"
    [[ "$line" =~ [[:space:]][0-9]{4}-[0-9]{2}-[0-9]{2}[[:space:]][0-9]{2}:[0-9]{2}[[:space:]]+(.+)$ ]] || return 1
    name="${BASH_REMATCH[1]}"
    [[ "$name" != *..* && "$name" != /* ]] || return 1
    case "$name" in
      mailpit)
        [[ "$kind" == "-" ]] || return 1
        saw=1
        ;;
      LICENSE|README.md)
        [[ "$kind" == "-" ]] || return 1
        ;;
      *)
        return 1
        ;;
    esac
  done < <(LC_ALL=C tar -tzvf "$archive" 2>/dev/null)
  [[ "$saw" == 1 ]]
}


install_mailpit() {
  local dest src asset url tmp dir unit home bin meta got hex data db
  local -a rel=()
  if mailpit_bin >/dev/null; then
    die "that service is already installed"
  fi
  dest=$(mailpit_managed_bin || true)
  [[ -n "$dest" ]] || die "could not store the service"
  path_ok "$dest" || die "could not store the service"
  dir=$(dirname "$dest")
  path_ok "$dir" || die "could not store the service"
  mkdir -p "$dir"
  if [[ -n "${YARD_MAILPIT_SRC:-}" ]]; then
    src="$YARD_MAILPIT_SRC"
    path_ok "$src" || die "could not store the service"
    [[ -f "$src" && ! -L "$src" ]] || die "could not store the service"
    install -m 755 "$src" "$dest"
  else
    asset=$(mailpit_asset || true)
    [[ -n "$asset" ]] || die "could not store the service"
    meta=$(mktemp)
    if ! release_fetch "https://api.github.com/repos/axllent/mailpit/releases/latest" "$meta" 500000; then
      rm -f "$meta"
      die "could not download Mailpit"
    fi
    mapfile -t rel < <(release_asset "$meta" "$asset" "https://github.com/axllent/mailpit/releases/download" || true)
    rm -f "$meta"
    [[ "${#rel[@]}" -eq 2 ]] || die "could not download Mailpit"
    url="${rel[0]}"
    hex="${rel[1]}"
    [[ "$hex" =~ ^[0-9a-f]{64}$ ]] || die "could not download Mailpit"
    tmp=$(mktemp)
    if ! release_fetch "$url" "$tmp" 40000000; then
      rm -f "$tmp"
      die "could not download Mailpit"
    fi
    got=$(sha256_file "$tmp" || true)
    if [[ "$got" != "$hex" ]] || ! mailpit_archive_ok "$tmp"; then
      rm -f "$tmp"
      die "could not download Mailpit"
    fi
    rm -f -- "$dest"
    tar -xzf "$tmp" -C "$dir" mailpit
    rm -f "$tmp"
    [[ -f "$dest" && ! -L "$dest" ]] || die "could not store the service"
    if [[ "$(head -c 4 "$dest" | od -An -tx1 | tr -d ' \n')" != "7f454c46" ]]; then
      rm -f "$dest"
      die "could not download Mailpit"
    fi
    chmod 755 "$dest"
  fi
  home=$(config_home || true)
  [[ -n "$home" ]] || die "could not store the service"
  data=$(ensure_service_data mailpit || true)
  [[ -n "$data" ]] || die "could not store the service"
  db="$data/mailpit.db"
  path_ok "$db" || die "could not store the service"
  mkdir -p "$home/systemd/user"
  unit="$home/systemd/user/mailpit.service"
  bin="$dest"
  tmp=$(mktemp "$home/systemd/user/.mailpit.XXXXXX")
  {
    printf '%s\n' \
      '[Unit]' \
      'Description=Mailpit local email testing server' \
      'After=network.target' \
      '' \
      '[Service]' \
      "ExecStart=${bin} --smtp 127.0.0.1:1025 --listen 127.0.0.1:8025 --database ${db}" \
      'Restart=on-failure' \
      '' \
      '[Install]' \
      'WantedBy=default.target'
  } > "$tmp"
  mv "$tmp" "$unit"
  bin=$(systemctl_bin || true)
  [[ -n "$bin" ]] || die "systemctl is not available"
  if ! dry_line "$bin --user daemon-reload"; then
    run_mise "$bin" --user daemon-reload
  fi
  if ! dry_line "$bin --user enable --now mailpit"; then
    run_mise "$bin" --user enable --now mailpit
  fi
}


run_service_container() {
  local id="$1" name="$2" port vol host
  local -a args=()
  shift 2
  port=$(service_port "$id")
  refuse_open_port "$port"
  if [[ "$id" == minio ]]; then
    refuse_open_port 9000
  fi
  args=(run -d --restart unless-stopped --name "$name")
  if [[ "$id" == minio ]]; then
    args+=(-p 127.0.0.1:9001:9001 -p 127.0.0.1:9000:9000)
  elif [[ "$port" != 0 ]]; then
    args+=(-p "127.0.0.1:${port}:${port}")
  fi
  if vol=$(service_volume "$id"); then
    host=$(ensure_service_data "$id" || true)
    [[ -n "$host" ]] || die "could not store the service"
    args+=(-v "${host}:${vol}")
  fi
  run_docker "${args[@]}" "$@"
}


install_docker_service() {
  local id="$1" name key
  name=$(service_container "$id" || true)
  [[ -n "$name" ]] || die "unknown service"
  case "$id" in
    mysql)
      run_service_container "$id" "$name" -e MYSQL_ROOT_PASSWORD= -e MYSQL_ALLOW_EMPTY_PASSWORD=true mysql:8.4
      ;;
    mariadb)
      run_service_container "$id" "$name" -e MARIADB_ROOT_PASSWORD= -e MARIADB_ALLOW_EMPTY_ROOT_PASSWORD=true mariadb:11.8
      ;;
    postgresql)
      run_service_container "$id" "$name" -e POSTGRES_HOST_AUTH_METHOD=trust postgres:18
      ;;
    redis)
      run_service_container "$id" "$name" redis:7
      ;;
    mongodb)
      run_service_container "$id" "$name" -e MONGO_INITDB_ROOT_USERNAME=admin -e MONGO_INITDB_ROOT_PASSWORD=admin123 mongo:noble
      ;;
    meilisearch)
      key=$(new_meili_key || true)
      [[ "$key" =~ ^[0-9a-f]{32}$ ]] || die "could not store the service"
      run_service_container "$id" "$name" -e MEILI_ENV=development -e "MEILI_MASTER_KEY=${key}" getmeili/meilisearch:v1.12
      ;;
    valkey)
      run_service_container "$id" "$name" valkey/valkey:8
      ;;
    typesense)
      run_service_container "$id" "$name" -e TYPESENSE_DATA_DIR=/data typesense/typesense:27.1
      ;;
    minio)
      run_service_container "$id" "$name" \
        -e MINIO_ROOT_USER=minioadmin -e MINIO_ROOT_PASSWORD=minioadmin minio/minio:latest server /data --console-address ":9001"
      ;;
    *)
      die "unknown service"
      ;;
  esac
}


cmd_service_install() {
  [[ $# -eq 1 ]] || die "usage: yard service-install <id>"
  local id="$1"
  service_known "$id" || die "unknown service"
  if [[ "$id" == mailpit ]]; then
    install_mailpit
  else
    if service_mark "$id"; then
      die "that service is already installed"
    fi
    if [[ "$id" == mysql || "$id" == mariadb ]] && port_3306_busy; then
      die "$(port_busy_sentence 3306)"
    fi
    if [[ "$id" == redis || "$id" == valkey ]] && port_6379_busy; then
      die "$(port_busy_sentence 6379)"
    fi
    install_docker_service "$id"
    mark_service "$id"
  fi
  jq -cn --arg id "$id" '{ok:true, action:"service-install", id:$id}'
}


remove_mailpit() {
  local bin dest unit
  bin=$(systemctl_bin || true)
  if [[ -n "$bin" ]]; then
    if ! dry_line "$bin --user disable --now mailpit"; then
      "$bin" --user disable --now mailpit >/dev/null 2>&1 || true
    fi
  fi
  unit=$(mailpit_unit || true)
  if [[ -n "$unit" && -f "$unit" && ! -L "$unit" ]]; then
    rm -f "$unit"
  fi
  dest=$(mailpit_managed_bin || true)
  if [[ -n "$dest" && -f "$dest" && ! -L "$dest" ]]; then
    rm -f "$dest"
  fi
  if [[ -n "$bin" ]]; then
    if ! dry_line "$bin --user daemon-reload"; then
      "$bin" --user daemon-reload >/dev/null 2>&1 || true
    fi
  fi
}


cmd_service_remove() {
  local id delete_data=0 delete_mail=0 arg mail_path="" name unit
  [[ $# -ge 1 && $# -le 2 ]] || die "usage: yard service-remove <id> [delete-data|delete-mail]"
  id="$1"
  shift
  service_known "$id" || die "unknown service"
  while [[ $# -gt 0 ]]; do
    arg="$1"
    case "$arg" in
      delete-data) delete_data=1 ;;
      delete-mail) delete_mail=1 ;;
      *) die "unknown command" ;;
    esac
    shift
  done
  if [[ "$id" == mailpit ]]; then
    [[ "$delete_data" == 0 ]] || die "unknown command"
    unit=$(mailpit_unit || true)
    if ! mailpit_bin >/dev/null && ! { [[ -n "$unit" && -f "$unit" ]]; }; then
      die "that service is not installed"
    fi
    mail_path=$(mailpit_data_path || true)
    if [[ "$delete_mail" == 1 && -n "${YARD_MAIL_DATA:-}" && ( -e "${YARD_MAIL_DATA}" || -L "${YARD_MAIL_DATA}" ) ]]; then
      mail_file_owned "${YARD_MAIL_DATA}" >/dev/null || die "could not delete the mail"
      mail_sidecars_ok "${YARD_MAIL_DATA}" || die "could not delete the mail"
    fi
    if [[ "$delete_mail" == 1 && -n "$mail_path" && ( -e "$mail_path" || -L "$mail_path" ) ]]; then
      mail_file_owned "$mail_path" >/dev/null || die "could not delete the mail"
      mail_sidecars_ok "$mail_path" || die "could not delete the mail"
    fi
    remove_mailpit
    if [[ "$delete_mail" == 1 && -n "$mail_path" && -f "$mail_path" && ! -L "$mail_path" ]]; then
      remove_owned_mail "$mail_path" || die "could not delete the mail"
    fi
  else
    [[ "$delete_mail" == 0 ]] || die "unknown command"
    if [[ "$delete_data" == 1 ]] && ! database_service "$id"; then
      die "unknown command"
    fi
    service_mark "$id" || die "that service is not installed"
    name=$(service_container "$id" || true)
    [[ "$name" =~ ^yard-[a-z]+$ ]] || die "unknown service"
    if [[ "$delete_data" == 1 ]]; then
      run_docker rm -f "$name"
      remove_owned_data "$id"
    elif database_service "$id" && data_dir_owned "$id" >/dev/null; then
      run_docker rm -f "$name"
    elif database_service "$id"; then
      run_docker stop "$name"
    else
      run_docker rm -f "$name"
    fi
    unmark_service "$id"
  fi
  jq -cn --arg id "$id" '{ok:true, action:"service-remove", id:$id}'
}


cmd_service() {
  [[ $# -eq 2 ]] || die "usage: yard service <start|stop|restart|open> <id>"
  local action="$1" id="$2" unit bin running=false restarted=false name port
  [[ "$action" == "start" || "$action" == "stop" || "$action" == "open" || "$action" == "restart" ]] || die "unknown command"
  service_known "$id" || die "that service is not installed"
  if [[ "$id" == mailpit ]]; then
    unit=$(mailpit_unit || true)
    [[ -n "$unit" && -f "$unit" ]] || die "that service is not installed"
    if [[ "$action" == "open" ]]; then
      mailpit_running || die "that service is not running"
      open_http "http://127.0.0.1:8025"
      jq -cn '{ok:true, action:"service", id:"mailpit", running:true}'
      return
    fi
    if [[ "$action" == "start" ]]; then
      refuse_open_port 8025
    fi
    bin=$(systemctl_bin || true)
    [[ -n "$bin" ]] || die "systemctl is not available"
    if ! dry_line "$bin --user $action mailpit"; then
      run_mise "$bin" --user "$action" mailpit
    fi
    if [[ "$action" == "start" || "$action" == "restart" ]]; then
      running=true
    fi
    if [[ "$action" == "restart" ]]; then
      restarted=true
    fi
    jq -cn \
      --argjson running "$([[ $running == true ]] && echo true || echo false)" \
      --argjson restarted "$([[ $restarted == true ]] && echo true || echo false)" \
      '{ok:true, action:"service", id:"mailpit", running:$running, restarted:$restarted}'
    return
  fi
  [[ "$action" != "open" ]] || die "that service is not installed"
  service_mark "$id" || die "that service is not installed"
  name=$(service_container "$id" || true)
  [[ "$name" =~ ^yard-[a-z]+$ ]] || die "unknown service"
  port=$(service_port "$id")
  if [[ "$action" == "restart" ]]; then
    run_docker restart "$name"
    jq -cn --arg id "$id" '{ok:true, action:"service", id:$id, running:true, restarted:true}'
    return
  fi
  if [[ "$action" == "start" ]]; then
    refuse_open_port "$port"
    if [[ "$id" == minio ]]; then
      refuse_open_port 9000
    fi
    run_docker start "$name"
    running=true
  else
    run_docker stop "$name"
  fi
  jq -cn --arg id "$id" --argjson running "$([[ $running == true ]] && echo true || echo false)" \
    '{ok:true, action:"service", id:$id, running:$running, restarted:false}'
}


log_lines_json() {
  printf '%s' "$1" | jq -Rs '
    split("\n")
    | map(gsub("[\u0000-\u001f<>&]"; "") | .[0:180])
    | map(select(length > 0))
    | .[:40]
  '
}


journalctl_bin() {
  if [[ -n "${YARD_JOURNALCTL:-}" ]]; then
    hook_bin "$YARD_JOURNALCTL"
    return
  fi
  [[ -x /usr/bin/journalctl ]] || return 1
  printf '%s\n' /usr/bin/journalctl
}


docker_logs_available() {
  if [[ -n "${YARD_DOCKER:-}" ]]; then
    return 0
  fi
  [[ -r /var/run/docker.sock ]]
}


cmd_service_logs() {
  [[ $# -eq 1 ]] || die "usage: yard service-logs <id>"
  local id="$1" name bin text="" lines="" locked=false
  service_known "$id" || die "unknown service"
  if [[ "$id" == mailpit ]]; then
    bin=$(journalctl_bin || true)
    if [[ -n "$bin" ]]; then
      text=$(timeout 3 "$bin" --user -u mailpit -n 40 --no-pager -o cat 2>/dev/null | head -c 20000 || true)
    fi
  else
    name=$(service_container "$id" || true)
    if [[ "$name" =~ ^yard-[a-z]+$ ]] && docker_logs_available; then
      if [[ -n "${YARD_DOCKER:-}" ]]; then
        bin=$(docker_bin || true)
      else
        bin=/usr/bin/docker
      fi
      if [[ -n "$bin" ]]; then
        text=$(timeout 3 "$bin" logs --tail 40 "$name" 2>/dev/null | head -c 20000 || true)
      fi
    elif [[ "$name" =~ ^yard-[a-z]+$ ]]; then
      locked=true
    fi
  fi
  lines=$(log_lines_json "$text" || true)
  [[ "$lines" == \[* ]] || lines='[]'
  jq -cn --arg id "$id" --argjson lines "$lines" \
    --argjson locked "$([[ $locked == true ]] && echo true || echo false)" \
    '{ok:true, action:"service-logs", id:$id, lines:$lines, locked:$locked}'
}


mysql_client() {
  if [[ -n "${YARD_MYSQL:-}" ]]; then
    hook_bin "$YARD_MYSQL"
    return
  fi
  if [[ -n "${YARD_FAKE_LOG:-}" ]]; then
    return 1
  fi
  if [[ -x /usr/bin/mysql ]]; then
    printf '%s\n' /usr/bin/mysql
    return 0
  fi
  if [[ -x /usr/bin/mariadb ]]; then
    printf '%s\n' /usr/bin/mariadb
    return 0
  fi
  return 1
}


psql_client() {
  if [[ -n "${YARD_PSQL:-}" ]]; then
    hook_bin "$YARD_PSQL"
    return
  fi
  if [[ -n "${YARD_FAKE_LOG:-}" ]]; then
    return 1
  fi
  [[ -x /usr/bin/psql ]] || return 1
  printf '%s\n' /usr/bin/psql
}


create_mysql_database() {
  local name="$1" bin
  bin=$(mysql_client || true)
  [[ -n "$bin" ]] || die "the database client is not installed"
  if dry_line "$bin --protocol=TCP -h 127.0.0.1 -P 3306 -u root --skip-password -e CREATE DATABASE IF NOT EXISTS ${name}"; then
    return 0
  fi
  "$bin" --protocol=TCP -h 127.0.0.1 -P 3306 -u root --skip-password -e "CREATE DATABASE IF NOT EXISTS \`$name\`"
}


create_psql_database() {
  local name="$1" bin
  bin=$(psql_client || true)
  [[ -n "$bin" ]] || die "the database client is not installed"
  if dry_line "$bin -h 127.0.0.1 -p 5432 -U postgres -d postgres -v ON_ERROR_STOP=1 -c CREATE DATABASE ${name}"; then
    return 0
  fi
  "$bin" -h 127.0.0.1 -p 5432 -U postgres -d postgres -v ON_ERROR_STOP=1 -c "CREATE DATABASE ${name}"
}


cmd_service_db() {
  [[ $# -eq 2 ]] || die "usage: yard service-db <id> <name>"
  local id="$1" name="$2" port
  case "$id" in
    mysql|mariadb|postgresql) ;;
    *) die "that service cannot create a database" ;;
  esac
  db_name_ok "$name" || die "Use a database name that starts with a letter. Letters, numbers, and underscores only."
  service_mark "$id" || die "that service is not installed"
  port=$(service_port "$id")
  service_port_open "$port" || die "that service is not running"
  case "$id" in
    mysql|mariadb) create_mysql_database "$name" ;;
    postgresql) create_psql_database "$name" ;;
  esac
  jq -cn --arg id "$id" --arg name "$name" '{ok:true, action:"service-db", id:$id, name:$name}'
}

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
    obj=$(jq -cn \
      --arg id "$id" \
      --arg group "$group" \
      --arg kind "$kind" \
      --arg version "$version" \
      --arg release "$release" \
      --arg secret "$secret" \
      --argjson installed true \
      --argjson running "$([[ $running == true ]] && echo true || echo false)" \
      --argjson controllable "$([[ $controllable == true ]] && echo true || echo false)" \
      --argjson autostart "$([[ $autostart == true ]] && echo true || echo false)" \
      --argjson port "$port" \
      --argjson extraPort "$extra" \
      '{id:$id, group:$group, kind:$kind, version:$version, release:$release, secret:$secret, installed:$installed, running:$running, controllable:$controllable, autostart:$autostart, port:$port, extraPort:$extraPort}')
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
  local dest src asset url tmp dir unit home bin meta got hex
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
      "ExecStart=${bin} --smtp 127.0.0.1:1025 --listen 127.0.0.1:8025" \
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


install_docker_service() {
  local id="$1" name key
  name=$(service_container "$id" || true)
  [[ -n "$name" ]] || die "unknown service"
  case "$id" in
    mysql)
      run_docker run -d --restart unless-stopped -p 127.0.0.1:3306:3306 --name "$name" -e MYSQL_ROOT_PASSWORD= -e MYSQL_ALLOW_EMPTY_PASSWORD=true mysql:8.4
      ;;
    mariadb)
      run_docker run -d --restart unless-stopped -p 127.0.0.1:3306:3306 --name "$name" -e MARIADB_ROOT_PASSWORD= -e MARIADB_ALLOW_EMPTY_ROOT_PASSWORD=true mariadb:11.8
      ;;
    postgresql)
      run_docker run -d --restart unless-stopped -p 127.0.0.1:5432:5432 --name "$name" -e POSTGRES_HOST_AUTH_METHOD=trust postgres:18
      ;;
    redis)
      run_docker run -d --restart unless-stopped -p 127.0.0.1:6379:6379 --name "$name" redis:7
      ;;
    mongodb)
      run_docker run -d --restart unless-stopped -p 127.0.0.1:27017:27017 --name "$name" -e MONGO_INITDB_ROOT_USERNAME=admin -e MONGO_INITDB_ROOT_PASSWORD=admin123 mongo:noble
      ;;
    meilisearch)
      key=$(new_meili_key || true)
      [[ "$key" =~ ^[0-9a-f]{32}$ ]] || die "could not store the service"
      run_docker run -d --restart unless-stopped -p 127.0.0.1:7700:7700 --name "$name" -e MEILI_ENV=development -e "MEILI_MASTER_KEY=${key}" getmeili/meilisearch:v1.12
      ;;
    valkey)
      run_docker run -d --restart unless-stopped -p 127.0.0.1:6379:6379 --name "$name" valkey/valkey:8
      ;;
    typesense)
      run_docker run -d --restart unless-stopped -p 127.0.0.1:8108:8108 --name "$name" -e TYPESENSE_DATA_DIR=/data typesense/typesense:27.1
      ;;
    minio)
      run_docker run -d --restart unless-stopped -p 127.0.0.1:9001:9001 -p 127.0.0.1:9000:9000 --name "$name" \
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
      die "port 3306 is already in use"
    fi
    if [[ "$id" == redis || "$id" == valkey ]] && port_6379_busy; then
      die "port 6379 is already in use"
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
  [[ $# -eq 1 ]] || die "usage: yard service-remove <id>"
  local id="$1" name
  service_known "$id" || die "unknown service"
  if [[ "$id" == mailpit ]]; then
    if ! mailpit_bin >/dev/null && ! { unit=$(mailpit_unit || true); [[ -n "$unit" && -f "$unit" ]]; }; then
      die "that service is not installed"
    fi
    remove_mailpit
  else
    service_mark "$id" || die "that service is not installed"
    name=$(service_container "$id" || true)
    [[ "$name" =~ ^yard-[a-z]+$ ]] || die "unknown service"
    run_docker rm -f "$name"
    unmark_service "$id"
  fi
  jq -cn --arg id "$id" '{ok:true, action:"service-remove", id:$id}'
}


cmd_service() {
  [[ $# -eq 2 ]] || die "usage: yard service <start|stop|open> <id>"
  local action="$1" id="$2" unit bin running=false name port
  [[ "$action" == "start" || "$action" == "stop" || "$action" == "open" ]] || die "unknown command"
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
    bin=$(systemctl_bin || true)
    [[ -n "$bin" ]] || die "systemctl is not available"
    if ! dry_line "$bin --user $action mailpit"; then
      run_mise "$bin" --user "$action" mailpit
    fi
    if [[ "$action" == "start" ]]; then
      running=true
    fi
    jq -cn --argjson running "$([[ $running == true ]] && echo true || echo false)" \
      '{ok:true, action:"service", id:"mailpit", running:$running}'
    return
  fi
  [[ "$action" != "open" ]] || die "that service is not installed"
  service_mark "$id" || die "that service is not installed"
  name=$(service_container "$id" || true)
  [[ "$name" =~ ^yard-[a-z]+$ ]] || die "unknown service"
  port=$(service_port "$id")
  if [[ "$action" == "start" ]]; then
    run_docker start "$name"
    running=true
  else
    run_docker stop "$name"
  fi
  jq -cn --arg id "$id" --argjson running "$([[ $running == true ]] && echo true || echo false)" \
    '{ok:true, action:"service", id:$id, running:$running}'
}

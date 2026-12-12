# Sourced by bin/yard. create helpers.

create_name_ok() {
  [[ "$1" =~ ^[A-Za-z][A-Za-z0-9-]{0,80}$ ]]
}


create_catalog() {
  printf '%s\n' \
    'laravel|0|php,composer,node|php' \
    'livewire|1|php,composer,node,git,laravel-cli|php' \
    'react|1|php,composer,node,git,laravel-cli|php' \
    'vue|1|php,composer,node,git,laravel-cli|php' \
    'filament|0|php,composer,node|php' \
    'statamic|0|php,composer|cms' \
    'rust|1|rust,node,git,laravel-cli|systems' \
    'go|1|go,node,git,laravel-cli|systems' \
    'rust-native|0|rust|systems' \
    'go-native|0|go|systems' \
    'typescript|0|node|js' \
    'react-app|0|node|js' \
    'vue-app|0|node|js'
}


create_kind_ok() {
  local row id catalog
  catalog=$(create_catalog)
  while IFS='|' read -r id _ _ _; do
    [[ "$id" == "$1" ]] && return 0
  done <<< "$catalog"
  return 1
}


create_needs_cli() {
  local row id needs_cli catalog
  catalog=$(create_catalog)
  while IFS='|' read -r id needs_cli _ _; do
    [[ "$id" == "$1" ]] && [[ "$needs_cli" == 1 ]] && return 0
  done <<< "$catalog"
  return 1
}


create_require_native_rust() {
  local bin ver
  bin=$(create_rust_bin || true)
  [[ -n "$bin" ]] || die "Rust 1.99 or newer is required."
  ver=$(pick_version "$("$bin" --version 2>/dev/null || true)")
  version_at_least "$ver" 1 99 || die "Rust 1.99 or newer is required."
}


create_require_native_go() {
  local bin ver
  bin=$(create_go_bin || true)
  [[ -n "$bin" ]] || die "Go 1.27 or newer is required."
  ver=$(pick_version "$("$bin" version 2>/dev/null || true)")
  version_at_least "$ver" 1 27 || die "Go 1.27 or newer is required."
}


projects_root() {
  local dir
  if [[ -n "${YARD_PROJECTS:-}" ]]; then
    path_ok "$YARD_PROJECTS" || return 1
    [[ -d "$YARD_PROJECTS" && ! -L "$YARD_PROJECTS" ]] || return 1
    dir=$(realpath -e "$YARD_PROJECTS" 2>/dev/null || true)
    [[ "$dir" == "$YARD_PROJECTS" ]] || return 1
    printf '%s\n' "$dir"
    return 0
  fi
  [[ -n "${HOME:-}" ]] || return 1
  dir=$(settings_default_root || true)
  [[ -n "$dir" ]] || return 1
  path_ok "$dir" || return 1
  if [[ ! -e "$dir" ]]; then
    mkdir -p -- "$dir" || return 1
  fi
  [[ -d "$dir" && ! -L "$dir" ]] || return 1
  printf '%s\n' "$dir"
}


version_at_least() {
  local ver="$1" need_maj="$2" need_min="$3" maj min
  [[ "$ver" =~ ^([0-9]+)\.([0-9]+) ]] || return 1
  maj=${BASH_REMATCH[1]}
  min=${BASH_REMATCH[2]}
  if (( 10#$maj > 10#$need_maj )); then
    return 0
  fi
  if (( 10#$maj == 10#$need_maj && 10#$min >= 10#$need_min )); then
    return 0
  fi
  return 1
}


create_node_bin() {
  local bin
  if [[ -n "${YARD_NODE:-}" ]]; then
    path_ok "$YARD_NODE" || return 1
    [[ -f "$YARD_NODE" && ! -L "$YARD_NODE" && -x "$YARD_NODE" ]] || return 1
    printf '%s\n' "$YARD_NODE"
    return 0
  fi
  bin=$(command -v node 2>/dev/null || true)
  [[ -n "$bin" ]] || return 1
  printf '%s\n' "$bin"
}


create_php_bin() {
  local bin
  if [[ -n "${YARD_PHP:-}" ]]; then
    path_ok "$YARD_PHP" || return 1
    [[ -f "$YARD_PHP" && ! -L "$YARD_PHP" && -x "$YARD_PHP" ]] || return 1
    printf '%s\n' "$YARD_PHP"
    return 0
  fi
  bin=$(command -v php 2>/dev/null || true)
  [[ -n "$bin" ]] || return 1
  printf '%s\n' "$bin"
}


create_rust_bin() {
  local bin
  if [[ -n "${YARD_RUSTC:-}" ]]; then
    path_ok "$YARD_RUSTC" || return 1
    [[ -f "$YARD_RUSTC" && ! -L "$YARD_RUSTC" && -x "$YARD_RUSTC" ]] || return 1
    printf '%s\n' "$YARD_RUSTC"
    return 0
  fi
  bin=$(command -v rustc 2>/dev/null || true)
  [[ -n "$bin" ]] || return 1
  printf '%s\n' "$bin"
}


create_go_bin() {
  local bin
  if [[ -n "${YARD_GO:-}" ]]; then
    path_ok "$YARD_GO" || return 1
    [[ -f "$YARD_GO" && ! -L "$YARD_GO" && -x "$YARD_GO" ]] || return 1
    printf '%s\n' "$YARD_GO"
    return 0
  fi
  bin=$(command -v go 2>/dev/null || true)
  [[ -n "$bin" ]] || return 1
  printf '%s\n' "$bin"
}


create_require_php() {
  local bin ver
  bin=$(create_php_bin || true)
  [[ -n "$bin" ]] || die "PHP 8.3 or newer is required."
  ver=$(pick_version "$("$bin" -r 'echo PHP_VERSION;' 2>/dev/null || true)")
  version_at_least "$ver" 8 3 || die "PHP 8.3 or newer is required."
}


create_require_composer() {
  composer_bin >/dev/null || die "Composer is required."
}


create_require_node() {
  create_node_bin >/dev/null || die "Node.js is required."
}


create_require_git() {
  command -v git >/dev/null 2>&1 || die "Git is required."
}


create_tool_info() {
  local id="$1" bin="" version="" ready=false
  case "$id" in
    php)
      bin=$(create_php_bin || true)
      if [[ -n "$bin" ]]; then
        version=$(pick_version "$("$bin" -r 'echo PHP_VERSION;' 2>/dev/null || true)")
        version_at_least "$version" 8 3 && ready=true
      fi
      ;;
    composer)
      composer_bin >/dev/null 2>&1 && ready=true
      ;;
    node)
      bin=$(create_node_bin || true)
      if [[ -n "$bin" ]]; then
        version=$(pick_version "$("$bin" --version 2>/dev/null || true)")
        ready=true
      fi
      ;;
    git)
      bin=$(command -v git 2>/dev/null || true)
      if [[ -n "$bin" ]]; then
        version=$(pick_version "$("$bin" --version 2>/dev/null || true)")
        ready=true
      fi
      ;;
    rust)
      bin=$(create_rust_bin || true)
      if [[ -n "$bin" ]]; then
        version=$(pick_version "$("$bin" --version 2>/dev/null || true)")
        version_at_least "$version" 1 99 && ready=true
      fi
      ;;
    go)
      bin=$(create_go_bin || true)
      if [[ -n "$bin" ]]; then
        version=$(pick_version "$("$bin" version 2>/dev/null || true)")
        version_at_least "$version" 1 27 && ready=true
      fi
      ;;
    laravel-cli)
      if laravel_cli_ok; then
        ready=true
        bin=$(laravel_cli_bin || true)
        version=$("$bin" --version 2>/dev/null | head -n 1 || true)
        version=$(sanitize "$version")
      fi
      ;;
  esac
  jq -cn --arg id "$id" --arg version "$version" \
    --argjson ready "$([[ "$ready" == true ]] && echo true || echo false)" \
    '{id:$id, ready:$ready, version:$version}'
}


create_require_rust() {
  local bin ver
  bin=$(create_rust_bin || true)
  [[ -n "$bin" ]] || die "Rust 1.99 or newer is required."
  ver=$(pick_version "$("$bin" --version 2>/dev/null || true)")
  version_at_least "$ver" 1 99 || die "Rust 1.99 or newer is required."
  create_require_node
  create_require_git
}


create_require_go() {
  local bin ver
  bin=$(create_go_bin || true)
  [[ -n "$bin" ]] || die "Go 1.27 or newer is required."
  ver=$(pick_version "$("$bin" version 2>/dev/null || true)")
  version_at_least "$ver" 1 27 || die "Go 1.27 or newer is required."
  create_require_node
  create_require_git
}


laravel_cli_bin() {
  local bin
  if [[ -n "${YARD_LARAVEL:-}" ]]; then
    path_ok "$YARD_LARAVEL" || return 1
    [[ -f "$YARD_LARAVEL" && ! -L "$YARD_LARAVEL" && -x "$YARD_LARAVEL" ]] || return 1
    printf '%s\n' "$YARD_LARAVEL"
    return 0
  fi
  [[ -n "${HOME:-}" ]] || return 1
  bin="$HOME/.laravel/bin/laravel"
  path_ok "$bin" || return 1
  [[ -f "$bin" && ! -L "$bin" && -x "$bin" ]] || return 1
  printf '%s\n' "$bin"
}


laravel_cli_ok() {
  local bin ver
  bin=$(laravel_cli_bin) || return 1
  ver=$("$bin" --version 2>/dev/null | head -n 1 || true)
  [[ "$ver" == "Laravel CLI"* ]]
}


composer_bin() {
  local bin
  if [[ -n "${YARD_COMPOSER:-}" ]]; then
    path_ok "$YARD_COMPOSER" || return 1
    [[ -f "$YARD_COMPOSER" && ! -L "$YARD_COMPOSER" && -x "$YARD_COMPOSER" ]] || return 1
    printf '%s\n' "$YARD_COMPOSER"
    return 0
  fi
  bin=$(command -v composer 2>/dev/null || true)
  [[ -n "$bin" ]] || return 1
  printf '%s\n' "$bin"
}


create_running() {
  local state pid cmd
  state=$(state_path || true)
  [[ -n "$state" && -f "$state/create/pid" && ! -L "$state/create/pid" ]] || return 1
  IFS= read -r pid < "$state/create/pid" || return 1
  pid=${pid//$'\r'/}
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  kill -0 "$pid" 2>/dev/null || return 1
  [[ -r "/proc/$pid/cmdline" ]] || return 1
  cmd=$(tr '\0' ' ' < "/proc/$pid/cmdline" || true)
  [[ "$cmd" == *"create-run"* ]]
}


create_line_is_secret() {
  local line="$1"
  [[ "$line" =~ ^[A-Z][A-Z0-9_]*= ]] && return 0
  [[ "$line" == *APP_KEY* ]] && return 0
  return 1
}


create_line_is_question() {
  local line="$1"
  create_line_is_secret "$line" && return 1
  [[ ${#line} -ge 8 && ${#line} -le 180 ]] || return 1
  [[ "$line" == *"?" ]] || return 1
  [[ "$line" != *"://"* ]] || return 1
  return 0
}


create_scrub_log() {
  local log="$1" tmp
  [[ -f "$log" && ! -L "$log" ]] || return 0
  tmp=$(mktemp)
  grep -vE '^[A-Z][A-Z0-9_]*=' "$log" | grep -v 'APP_KEY' > "$tmp" || true
  mv "$tmp" "$log"
  chmod 600 "$log" || true
}


create_public_error() {
  local log="$1" line="" last=""
  # A final read at end of file clears the variable, so the kept line is separate.
  if [[ -f "$log" && ! -L "$log" ]]; then
    while IFS= read -r line || [[ -n "${line:-}" ]]; do
      [[ -n "$line" ]] || continue
      create_line_is_secret "$line" && continue
      last="$line"
    done < "$log"
  fi
  last=$(sanitize "$last")
  [[ "$last" != *APP_KEY* ]] || last=""
  [[ -n "$last" ]] || last="the installer failed"
  printf '%s\n' "$last"
}


create_finish() {
  local ok_flag="$1" kind="$2" name="$3" error="${4:-}" state result
  state=$(state_path) || exit 1
  mkdir -p "$state/create"
  result="$state/create/result"
  umask 077
  if [[ "$ok_flag" == "true" ]]; then
    jq -cn --arg site "$name" --arg kind "$kind" \
      '{ok:true, action:"create", phase:"done", site:$site, kind:$kind}' > "$result"
  else
    error=$(sanitize "$error")
    [[ "$error" != *APP_KEY* ]] || error="the installer failed"
    [[ -n "$error" ]] || error="the installer failed"
    jq -cn --arg site "$name" --arg kind "$kind" --arg error "$error" \
      '{ok:false, action:"create", phase:"failed", site:$site, kind:$kind, error:$error}' > "$result"
  fi
  chmod 600 "$result" || true
  rm -f "$state/create/pid"
}


create_dir_ready() {
  local kind="$1" dir="$2"
  [[ -d "$dir" && ! -L "$dir" ]] || return 1
  case "$kind" in
    rust|rust-native) [[ -f "$dir/Cargo.toml" && ! -L "$dir/Cargo.toml" ]] ;;
    go|go-native) [[ -f "$dir/go.mod" && ! -L "$dir/go.mod" ]] ;;
    typescript|react-app|vue-app) [[ -f "$dir/package.json" && ! -L "$dir/package.json" ]] ;;
    *) [[ -f "$dir/composer.json" && ! -L "$dir/composer.json" ]] || [[ -f "$dir/artisan" && ! -L "$dir/artisan" ]] ;;
  esac
}


create_run_step() {
  local log="$1" cd_dir="$2"
  shift 2
  local mise arg joined="" pid i asked=0 status=0 limit=1800 line=""
  (( $# >= 1 )) || return 1
  mise=$(mise_bin || true)
  [[ -n "$mise" && -x "$mise" ]] || return 1
  if [[ -n "$cd_dir" ]]; then
    path_ok "$cd_dir" || return 1
    joined="$mise --cd $cd_dir exec --"
  else
    joined="$mise exec --"
  fi
  for arg in "$@"; do
    [[ "$arg" != *$'\n'* && "$arg" != *$'\t'* && "$arg" != *" "* ]] || return 1
    [[ "$arg" != *"<"* && "$arg" != *">"* && "$arg" != *"&"* ]] || return 1
    joined+=" $arg"
  done
  if is_dry; then
    dry_line "$joined"
    return 0
  fi
  [[ -x /usr/bin/setsid ]] || return 1
  # No --fork: this process stays a child, so wait returns its real status.
  if [[ -n "$cd_dir" ]]; then
    if [[ "${YARD_CREATE_VISIBLE:-0}" == 1 ]]; then
      setsid bash -c 'exec "$1" --cd "$2" exec -- "${@:3}"' \
        bash "$mise" "$cd_dir" "$@" </dev/null > >(tee -a "$log") 2>&1 &
    else
      setsid bash -c 'exec "$1" --cd "$2" exec -- "${@:3}"' \
        bash "$mise" "$cd_dir" "$@" </dev/null >>"$log" 2>&1 &
    fi
  else
    if [[ "${YARD_CREATE_VISIBLE:-0}" == 1 ]]; then
      setsid bash -c 'exec "$1" exec -- "${@:2}"' \
        bash "$mise" "$@" </dev/null > >(tee -a "$log") 2>&1 &
    else
      setsid bash -c 'exec "$1" exec -- "${@:2}"' \
        bash "$mise" "$@" </dev/null >>"$log" 2>&1 &
    fi
  fi
  pid=$!
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  if [[ -n "${YARD_FAKE_LOG:-}" && "${YARD_CREATE_LIMIT:-}" =~ ^[0-9]+$ ]] && (( YARD_CREATE_LIMIT >= 1 && YARD_CREATE_LIMIT <= 1800 )); then
    limit=$YARD_CREATE_LIMIT
  fi
  for ((i = 0; i < limit * 2; i++)); do
    asked=0
    if [[ -f "$log" && ! -L "$log" ]]; then
      while IFS= read -r line || [[ -n "${line:-}" ]]; do
        if create_line_is_question "$line"; then
          asked=1
          break
        fi
      done < "$log"
    fi
    if (( asked == 1 )); then
      kill -TERM -- -"$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
      sleep 0.2
      kill -KILL -- -"$pid" 2>/dev/null || kill -KILL "$pid" 2>/dev/null || true
      wait "$pid" 2>/dev/null || true
      return 2
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
      status=0
      wait "$pid" 2>/dev/null || status=$?
      return "$status"
    fi
    sleep 0.5
  done
  kill -TERM -- -"$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
  sleep 0.2
  kill -KILL -- -"$pid" 2>/dev/null || kill -KILL "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  return 3
}


create_steps() {
  local kind="$1" name="$2" projects="$3" dir="$4" log="$5"
  local comp="" cli
  case "$kind" in
    laravel|filament|statamic) comp=$(composer_bin) || return 1 ;;
  esac
  case "$kind" in
    laravel|filament)
      create_run_step "$log" "" "$comp" create-project laravel/laravel "$dir" --no-interaction --prefer-dist || return $?
      create_run_step "$log" "$dir" npm install || return $?
      create_run_step "$log" "$dir" npm run build || return $?
      ;;
  esac
  if [[ "$kind" == "filament" ]]; then
    create_run_step "$log" "$dir" "$comp" require 'filament/filament:^5.0' --no-interaction || return $?
    create_run_step "$log" "$dir" php artisan filament:install --panels --no-interaction || return $?
  fi
  if [[ "$kind" == "statamic" ]]; then
    create_run_step "$log" "" "$comp" create-project statamic/statamic "$dir" --no-interaction --prefer-dist || return $?
  fi
  if create_needs_cli "$kind"; then
    cli=$(laravel_cli_bin) || return 1
    case "$kind" in
      livewire)
        ( cd "$projects" && create_run_step "$log" "" "$cli" new "$name" --php --livewire --database=sqlite --npm --no-boost --pest ) || return $?
        ;;
      react)
        ( cd "$projects" && create_run_step "$log" "" "$cli" new "$name" --php --react --database=sqlite --npm --no-boost --pest ) || return $?
        ;;
      vue)
        ( cd "$projects" && create_run_step "$log" "" "$cli" new "$name" --php --vue --database=sqlite --npm --no-boost --pest ) || return $?
        ;;
    rust)
      ( cd "$projects" && create_run_step "$log" "" "$cli" new "$name" --rust ) || return $?
      ;;
    go)
      ( cd "$projects" && create_run_step "$log" "" "$cli" new "$name" --go ) || return $?
      ;;
    esac
  fi
  case "$kind" in
    rust-native)
      create_require_native_rust
      create_run_step "$log" "" cargo new "$dir" --bin || return $?
      cat >"$dir/src/main.rs" <<'EOF' || return 1
use std::io::{Read, Write};
use std::net::TcpListener;

fn main() {
    let listener = TcpListener::bind("127.0.0.1:0").expect("listen on 127.0.0.1");
    println!("{}", listener.local_addr().expect("local address"));
    for stream in listener.incoming() {
        let mut stream = match stream {
            Ok(stream) => stream,
            Err(_) => continue,
        };
        let mut buf = [0_u8; 1024];
        let _ = stream.read(&mut buf);
        let body = "Hello from Rust\n";
        let response = format!(
            "HTTP/1.1 200 OK\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{}",
            body.len(),
            body
        );
        let _ = stream.write_all(response.as_bytes());
    }
}
EOF
      ;;
    go-native)
      create_require_native_go
      mkdir -p -- "$dir" || return 1
      create_run_step "$log" "$dir" go mod init "example.com/${name}" || return $?
      cat >"$dir/main.go" <<'EOF' || return 1
package main

import (
	"fmt"
	"net"
	"net/http"
)

func main() {
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		panic(err)
	}
	fmt.Println(ln.Addr().String())
	http.Serve(ln, http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		fmt.Fprintln(w, "Hello from Go")
	}))
}
EOF
      ;;
    typescript)
      create_require_node
      create_run_step "$log" "$projects" npm create vite@latest "$name" -- --template vanilla-ts --no-interactive || return $?
      create_run_step "$log" "$dir" npm install || return $?
      create_run_step "$log" "$dir" npm run build || return $?
      ;;
    react-app)
      create_require_node
      create_run_step "$log" "$projects" npm create vite@latest "$name" -- --template react-ts --no-interactive || return $?
      create_run_step "$log" "$dir" npm install || return $?
      create_run_step "$log" "$dir" npm run build || return $?
      ;;
    vue-app)
      create_require_node
      create_run_step "$log" "$projects" npm create vite@latest "$name" -- --template vue-ts --no-interactive || return $?
      create_run_step "$log" "$dir" npm install || return $?
      create_run_step "$log" "$dir" npm run build || return $?
      ;;
  esac
  return 0
}


cmd_create_run() {
  [[ $# -eq 0 ]] || exit 1
  local state job kind name projects dir status error log
  state=$(state_path) || exit 1
  job="$state/create/job"
  [[ -f "$job" && ! -L "$job" ]] || exit 1
  IFS=$'\t' read -r kind name < "$job" || exit 1
  kind=${kind//$'\r'/}
  name=${name//$'\r'/}
  create_kind_ok "$kind" || exit 1
  create_name_ok "$name" || exit 1
  mkdir -p "$state/create"
  printf '%s\n' "$$" > "$state/create/pid"
  projects=$(projects_root) || { create_finish false "$kind" "$name" "invalid path"; exit 0; }
  dir="$projects/$name"
  path_ok "$dir" || { create_finish false "$kind" "$name" "invalid path"; exit 0; }
  log="$state/create/log"
  : > "$log"
  chmod 600 "$log" || true
  status=0
  create_steps "$kind" "$name" "$projects" "$dir" "$log" || status=$?
  create_scrub_log "$log"
  if (( status == 0 )); then
    if is_dry || create_dir_ready "$kind" "$dir"; then
      create_finish true "$kind" "$name"
    else
      create_finish false "$kind" "$name" "the installer did not create the application."
    fi
  elif (( status == 2 )); then
    create_finish false "$kind" "$name" "Yard cannot answer a question from the installer."
  elif (( status == 3 )); then
    create_finish false "$kind" "$name" "Creating the application took too long."
  else
    error=$(create_public_error "$log")
    create_finish false "$kind" "$name" "$error"
  fi
  exit 0
}


cmd_create() {
  [[ $# -eq 2 ]] || die "usage: yard create <kind> <name>"
  local kind="$1" name="$2" projects dir state count self i show_terminal terminal
  create_kind_ok "$kind" || die "unknown kind"
  create_name_ok "$name" || die "Use a name that starts with a letter. Letters, numbers, and dashes only."
  projects=$(projects_root) || die "invalid path"
  dir="$projects/$name"
  path_ok "$dir" || die "invalid path"
  if [[ -e "$dir" || -L "$dir" ]]; then
    die "A folder with that name is already in ~/Projects."
  fi
  if find_site "$name" >/dev/null; then
    die "that name is already in use."
  fi
  count=0
  while IFS= read -r _; do
    count=$((count + 1))
  done < <(each_site)
  if (( count >= 40 )); then
    die "the list is full."
  fi
  case "$kind" in
    laravel|filament)
      create_require_php
      create_require_composer
      create_require_node
      ;;
    typescript|react-app|vue-app)
      create_require_node
      ;;
    statamic)
      create_require_php
      create_require_composer
      ;;
    livewire|react|vue)
      create_require_php
      create_require_composer
      create_require_node
      create_require_git
      ;;
    rust)
      create_require_rust
      ;;
    go)
      create_require_go
      ;;
    rust-native)
      create_require_native_rust
      command -v cargo >/dev/null 2>&1 || die "Cargo is required."
      ;;
    go-native)
      create_require_native_go
      ;;
  esac
  if create_needs_cli "$kind"; then
    laravel_cli_ok || die "Install the Laravel CLI first."
  fi
  if create_running; then
    die "Yard is already creating an application."
  fi
  state=$(ensure_state) || die "could not store the site"
  mkdir -p "$state/create"
  chmod 700 "$state/create" || true
  umask 077
  printf '%s\t%s\n' "$kind" "$name" > "$state/create/job"
  chmod 600 "$state/create/job" || true
  rm -f "$state/create/result" "$state/create/pid"
  : > "$state/create/log"
  chmod 600 "$state/create/log" || true
  self=$(yard_self)
  [[ -n "$self" && -x "$self" ]] || die "could not start"
  show_terminal=$(jq -r '.showCreateTerminal == true' <<<"$(settings_load)")
  if [[ "$show_terminal" == true ]]; then
    terminal=$(terminal_bin || true)
    [[ -n "$terminal" ]] || die "no terminal"
    launch_terminal_closing "$terminal" "$projects" env YARD_CREATE_VISIBLE=1 "$self" create-run \
      || die "could not open the project creation terminal"
  else
    setsid --fork -- "$self" create-run </dev/null >>"$state/create/log" 2>&1 || die "could not start"
  fi
  for ((i = 0; i < 30; i++)); do
    if [[ -f "$state/create/pid" || -f "$state/create/result" ]]; then
      break
    fi
    sleep 0.1
  done
  if [[ ! -f "$state/create/pid" && ! -f "$state/create/result" ]]; then
    die "could not start"
  fi
  jq -cn --arg site "$name" --arg kind "$kind" \
    '{ok:true, action:"create", started:true, site:$site, kind:$kind}'
}


cmd_create_status() {
  [[ $# -eq 0 ]] || die "usage: yard create-status"
  local state job kind="" name="" result reading ok_flag error site phase
  state=$(state_path || true)
  if [[ -z "$state" ]]; then
    jq -cn '{ok:true, action:"create-status", phase:"idle"}'
    return 0
  fi
  result="$state/create/result"
  if [[ -f "$result" && ! -L "$result" ]]; then
    reading="$state/create/result.reading"
    mv "$result" "$reading" 2>/dev/null || reading=""
    if [[ -n "$reading" && -f "$reading" ]]; then
       site=$(jq -r '.site // ""' "$reading" 2>/dev/null || true)
       kind=$(jq -r '.kind // ""' "$reading" 2>/dev/null || true)
       ok_flag=$(jq -r '.ok // false' "$reading" 2>/dev/null || true)
       phase=$(jq -r '.phase // ""' "$reading" 2>/dev/null || true)
       error=$(jq -r '.error // ""' "$reading" 2>/dev/null || true)
       rm -f "$state/create/pid"
       mv "$reading" "$state/create/result.seen" 2>/dev/null || rm -f "$reading"
      if create_name_ok "$site" && create_kind_ok "$kind" && [[ "$ok_flag" == "true" ]]; then
         jq -cn --arg site "$site" --arg kind "$kind" \
           '{ok:true, action:"create-status", phase:"done", site:$site, kind:$kind}'
         return 0
       fi
       if create_name_ok "$site" && create_kind_ok "$kind"; then
         error=$(sanitize "$error")
         [[ "$error" != *APP_KEY* ]] || error="the installer failed"
         [[ -n "$error" ]] || error="the installer failed"
         if [[ "$phase" == cancelled ]]; then
           jq -cn --arg site "$site" --arg kind "$kind" --arg error "$error" \
             '{ok:true, action:"create-status", phase:"cancelled", site:$site, kind:$kind, error:$error}'
           return 0
         fi
         jq -cn --arg site "$site" --arg kind "$kind" --arg error "$error" \
           '{ok:false, action:"create-status", phase:"failed", site:$site, kind:$kind, error:$error}'
         return 0
      fi
    fi
  fi
  if create_running; then
    job="$state/create/job"
    if [[ -f "$job" && ! -L "$job" ]]; then
      IFS=$'\t' read -r kind name < "$job" || true
      kind=${kind//$'\r'/}
      name=${name//$'\r'/}
    fi
    if create_name_ok "$name" && create_kind_ok "$kind"; then
      jq -cn --arg site "$name" --arg kind "$kind" \
        '{ok:true, action:"create-status", phase:"running", site:$site, kind:$kind}'
      return 0
    fi
  fi
  jq -cn '{ok:true, action:"create-status", phase:"idle"}'
}


cmd_create_cancel() {
  [[ $# -eq 0 ]] || die "usage: yard create-cancel"
  local state job kind="" name="" pid result
  state=$(state_path || true)
  [[ -n "$state" ]] || die "no project creation is running"
  job="$state/create/job"
  result="$state/create/result"
  [[ -f "$job" && ! -L "$job" ]] || die "no project creation is running"
  IFS=$'\t' read -r kind name < "$job" || true
  kind=${kind//$'\r'/}
  name=${name//$'\r'/}
  create_kind_ok "$kind" || die "no project creation is running"
  create_name_ok "$name" || die "no project creation is running"
  create_running || die "no project creation is running"
  IFS= read -r pid < "$state/create/pid" || die "no project creation is running"
  [[ "$pid" =~ ^[0-9]+$ ]] || die "no project creation is running"
  kill -TERM -- -"$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
  sleep 0.2
  kill -KILL -- -"$pid" 2>/dev/null || kill -KILL "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  umask 077
  jq -cn --arg site "$name" --arg kind "$kind" \
    '{ok:false, action:"create", phase:"cancelled", site:$site, kind:$kind, error:"creation cancelled"}' > "$result"
  chmod 600 "$result" || true
  rm -f "$state/create/pid"
  jq -cn --arg site "$name" --arg kind "$kind" \
    '{ok:true, action:"create-cancel", phase:"cancelled", site:$site, kind:$kind}'
}


cmd_create_info() {
  [[ $# -eq 0 ]] || die "usage: yard create-info"
  local row id needs_cli requirements category obj tool project_root project_root_display
  local -a kinds=() tools=()
  project_root=$(settings_default_root || true)
  [[ -n "$project_root" ]] || project_root="${HOME:-}/Projects"
  project_root_display="$project_root"
  if [[ -n "${HOME:-}" && "$project_root" == "$HOME/"* ]]; then
    project_root_display="~/${project_root#"$HOME"/}"
  fi
  while IFS='|' read -r id needs_cli requirements category; do
    [[ -n "$id" ]] || continue
    obj=$(jq -cn \
      --arg id "$id" \
      --arg category "$category" \
      --argjson needsCli "$([[ "$needs_cli" == 1 ]] && echo true || echo false)" \
      --arg requirements "$requirements" \
      '{id:$id, category:$category, needsCli:$needsCli, requirements:($requirements | split(","))}')
    kinds+=("$obj")
  done < <(create_catalog)
  for tool in php composer node git rust go laravel-cli; do
    tools+=("$(create_tool_info "$tool")")
  done
  printf '%s\n' "${kinds[@]}" | jq -sc \
    --argjson tools "$(printf '%s\n' "${tools[@]}" | jq -sc 'map({key:.id, value:{ready:.ready, version:.version}}) | from_entries')" \
    --arg projectRoot "$project_root" \
    --arg projectRootDisplay "$project_root_display" \
    '{ok:true, action:"create-info", kinds:., tools:$tools, cli:$tools["laravel-cli"].ready, projectRoot:$projectRoot, projectRootDisplay:$projectRootDisplay}'
}


cli_arch() {
  case "$(uname -m)" in
    x86_64) printf '%s\n' x86_64 ;;
    aarch64|arm64) printf '%s\n' aarch64 ;;
    *) return 1 ;;
  esac
}


cli_archive_ok() {
  local archive="$1" arch="$2" prefix line kind name saw_dir=0 saw_bin=0
  prefix="laravel-cli-${arch}-unknown-linux-gnu"
  [[ -f "$archive" && ! -L "$archive" ]] || return 1
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ -n "$line" ]] || continue
    kind="${line:0:1}"
    [[ "$line" =~ [[:space:]][0-9]{4}-[0-9]{2}-[0-9]{2}[[:space:]][0-9]{2}:[0-9]{2}[[:space:]]+(.+)$ ]] || return 1
    name="${BASH_REMATCH[1]}"
    [[ "$name" != *..* && "$name" != /* ]] || return 1
    case "$name" in
      "${prefix}/")
        [[ "$kind" == "d" ]] || return 1
        saw_dir=1
        ;;
      "${prefix}/laravel")
        [[ "$kind" == "-" ]] || return 1
        saw_bin=1
        ;;
      "${prefix}/LICENSE.md"|"${prefix}/README.md")
        [[ "$kind" == "-" ]] || return 1
        ;;
      *)
        return 1
        ;;
    esac
  done < <(LC_ALL=C tar -tJvf "$archive" 2>/dev/null)
  [[ "$saw_dir" == 1 && "$saw_bin" == 1 ]]
}


laravel_cli_dest() {
  local dest
  if [[ -n "${YARD_FAKE_LOG:-}" && -n "${YARD_LARAVEL:-}" ]]; then
    dest="$YARD_LARAVEL"
  else
    [[ -n "${HOME:-}" ]] || return 1
    dest="$HOME/.laravel/bin/laravel"
  fi
  path_ok "$dest" || return 1
  printf '%s\n' "$dest"
}


cmd_cli_install() {
  [[ $# -eq 0 ]] || die "usage: yard cli-install"
  local arch asset meta url hex got side stage prefix extracted dest dir tmpdest ver archive
  local -a rel=()
  if laravel_cli_ok; then
    jq -cn '{ok:true, action:"cli-install"}'
    return 0
  fi
  if is_dry; then
    dry_line "cli-install laravel/cli-releases"
    jq -cn '{ok:true, action:"cli-install"}'
    return 0
  fi
  meta=""
  side=""
  archive=""
  stage=""
  tmpdest=""
  cli_fail() {
    [[ -n "$meta" ]] && rm -f "$meta"
    [[ -n "$side" ]] && rm -f "$side"
    [[ -n "$archive" ]] && rm -f "$archive"
    [[ -n "$tmpdest" ]] && rm -f "$tmpdest"
    [[ -n "$stage" ]] && rm -rf "$stage"
    die "could not install the Laravel CLI"
  }
  arch=$(cli_arch || true)
  [[ -n "$arch" ]] || die "could not install the Laravel CLI"
  asset="laravel-cli-${arch}-unknown-linux-gnu.tar.xz"
  prefix="$asset"
  prefix="${prefix%.tar.xz}"
  meta=$(mktemp)
  side=$(mktemp)
  archive=$(mktemp)
  stage=$(mktemp -d)
  if ! release_fetch "https://api.github.com/repos/laravel/cli-releases/releases/latest" "$meta" 500000; then
    cli_fail
  fi
  mapfile -t rel < <(release_asset "$meta" "$asset" "https://github.com/laravel/cli-releases/releases/download" || true)
  [[ "${#rel[@]}" -eq 2 ]] || cli_fail
  url="${rel[0]}"
  hex="${rel[1]}"
  [[ "$hex" =~ ^[0-9a-f]{64}$ ]] || cli_fail
  if ! release_fetch "$url" "$archive" 8000000; then
    cli_fail
  fi
  if ! release_fetch "${url}.sha256" "$side" 4000; then
    cli_fail
  fi
  got=$(sha256_file "$archive" || true)
  if [[ "$got" != "$hex" ]] || ! sha_sidecar_ok "$side" "$hex" "$asset"; then
    cli_fail
  fi
  cli_archive_ok "$archive" "$arch" || cli_fail
  tar -xJf "$archive" -C "$stage" "${prefix}/laravel" || cli_fail
  extracted="$stage/${prefix}/laravel"
  [[ -f "$extracted" && ! -L "$extracted" ]] || cli_fail
  chmod 755 "$extracted" || cli_fail
  ver=$(timeout 15 "$extracted" --version 2>/dev/null | head -n 1 || true)
  ver=${ver//$'\r'/}
  [[ "$ver" == "Laravel CLI"* ]] || cli_fail
  dest=$(laravel_cli_dest || true)
  [[ -n "$dest" ]] || cli_fail
  dir=$(dirname "$dest")
  path_ok "$dir" || cli_fail
  mkdir -p -- "$dir" || cli_fail
  [[ -d "$dir" && ! -L "$dir" ]] || cli_fail
  tmpdest=$(mktemp "$dir/.laravel.XXXXXX")
  cp -- "$extracted" "$tmpdest" || cli_fail
  chmod 755 "$tmpdest" || cli_fail
  mv "$tmpdest" "$dest" || cli_fail
  tmpdest=""
  rm -f "$meta" "$side" "$archive"
  rm -rf "$stage"
  laravel_cli_ok || die "could not install the Laravel CLI"
  jq -cn '{ok:true, action:"cli-install"}'
}

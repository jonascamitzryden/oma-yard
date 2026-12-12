# Sourced by bin/yard. User preferences for Yard.

settings_file() {
  local home
  home=$(config_home) || return 1
  path_ok "$home" || return 1
  printf '%s\n' "$home/omarchy/yard.json"
}


settings_root_syntax_ok() {
  path_ok "$1" && [[ "$1" != "/" ]]
}


settings_defaults() {
  [[ -n "${HOME:-}" ]] || return 1
  local projects="$HOME/Projects" work="$HOME/Work"
  settings_root_syntax_ok "$projects" || return 1
  settings_root_syntax_ok "$work" || return 1
  jq -cn --arg projects "$projects" --arg work "$work" \
    '{version:1, projectRoots:[$projects,$work], defaultProjectRoot:$projects,
      terminal:"system", showCreateTerminal:true,
      updates:{automatic:false, yard:true, runtimes:true, mailpit:true, laravelCli:true},
      ai:{enabled:false, provider:""}, share:{enabled:false},
      onboarding:{completed:false}}'
}


settings_load() {
  local file size root default_root found=false raw_updates updates terminal show_create_terminal ai share onboarding
  local -a roots=()
  file=$(settings_file) || return 1
  if [[ ! -e "$file" && ! -L "$file" ]]; then
    settings_defaults
    return
  fi
  [[ -f "$file" && ! -L "$file" ]] || return 1
  size=$(stat -c '%s' "$file" 2>/dev/null || true)
  [[ "$size" =~ ^[0-9]+$ ]] && (( size <= 32768 )) || return 1
  jq -e 'type == "object" and .version == 1 and (.projectRoots | type == "array")' \
    "$file" >/dev/null 2>&1 || return 1
  while IFS= read -r root; do
    settings_root_syntax_ok "$root" || continue
    local duplicate=false current
    for current in "${roots[@]}"; do
      [[ "$current" == "$root" ]] && duplicate=true
    done
    [[ "$duplicate" == true ]] || roots+=("$root")
    ((${#roots[@]} >= 12)) && break
  done < <(jq -r '.projectRoots[]? | strings' "$file")
  ((${#roots[@]} > 0)) || return 1
  default_root=$(jq -r '.defaultProjectRoot // empty' "$file" 2>/dev/null || true)
  for root in "${roots[@]}"; do
    [[ "$root" == "$default_root" ]] && found=true
  done
  [[ "$found" == true ]] || default_root=${roots[0]}
  raw_updates=$(jq -c '.updates // {}' "$file" 2>/dev/null || printf '{}')
  updates=$(jq -cn --argjson raw "$raw_updates" \
    '{automatic:($raw.automatic == true),
      yard:($raw.yard != false),
      runtimes:($raw.runtimes != false),
      mailpit:($raw.mailpit != false),
      laravelCli:($raw.laravelCli != false)}')
  terminal=$(jq -r '.terminal // "system"' "$file" 2>/dev/null || printf system)
  terminal_id_ok "$terminal" || terminal=system
  show_create_terminal=$(jq -r '.showCreateTerminal != false' "$file" 2>/dev/null || printf true)
  [[ "$show_create_terminal" == true ]] || show_create_terminal=false
  ai=$(ai_normalize "$(jq -c '.ai // {}' "$file" 2>/dev/null || printf '{}')")
  share=$(share_normalize "$(jq -c '.share // {}' "$file" 2>/dev/null || printf '{}')")
  onboarding=$(jq -cn --argjson raw "$(jq -c '.onboarding // {}' "$file" 2>/dev/null || printf '{}')" \
    '{completed:($raw.completed == true)}')
  printf '%s\n' "${roots[@]}" | jq -Rsc \
    --arg default "$default_root" --argjson updates "$updates" --arg terminal "$terminal" \
    --argjson showCreateTerminal "$show_create_terminal" --argjson ai "$ai" --argjson share "$share" \
    --argjson onboarding "$onboarding" \
    '{version:1, projectRoots:(split("\n") | map(select(length > 0))),
      defaultProjectRoot:$default, terminal:$terminal, showCreateTerminal:$showCreateTerminal,
      updates:$updates, ai:$ai, share:$share, onboarding:$onboarding}'
}


settings_project_roots() {
  local data
  data=$(settings_load) || return 1
  jq -r '.projectRoots[]' <<<"$data"
}


settings_default_root() {
  local data
  data=$(settings_load) || return 1
  jq -r '.defaultProjectRoot' <<<"$data"
}


settings_write() {
  local roots_json="$1" default_root="$2" file dir tmp raw_updates updates terminal show_create_terminal ai share onboarding
  jq -e --arg default "$default_root" \
    '(.projectRoots | type == "array" and length > 0 and length <= 12)
     and (.projectRoots | index($default) != null)
     and all(.projectRoots[]; type == "string" and startswith("/") and test("^/[^<>&[:cntrl:]]+$") and (contains("..") | not))' \
    <<<"$roots_json" >/dev/null || return 1
  raw_updates=$(jq -c '.updates // {}' <<<"$roots_json" 2>/dev/null || printf '{}')
  updates=$(jq -cn --argjson raw "$raw_updates" \
    '{automatic:($raw.automatic == true),
      yard:($raw.yard != false),
      runtimes:($raw.runtimes != false),
      mailpit:($raw.mailpit != false),
      laravelCli:($raw.laravelCli != false)}')
  terminal=$(jq -r '.terminal // "system"' <<<"$roots_json")
  terminal_id_ok "$terminal" || return 1
  show_create_terminal=$(jq -r '.showCreateTerminal != false' <<<"$roots_json")
  ai=$(ai_normalize "$(jq -c '.ai // {}' <<<"$roots_json" 2>/dev/null || printf '{}')")
  share=$(share_normalize "$(jq -c '.share // {}' <<<"$roots_json" 2>/dev/null || printf '{}')")
  onboarding=$(jq -cn --argjson raw "$(jq -c '.onboarding // {}' <<<"$roots_json" 2>/dev/null || printf '{}')" \
    '{completed:($raw.completed == true)}')
  file=$(settings_file) || return 1
  dir=$(dirname "$file")
  mkdir -p -- "$dir" || return 1
  [[ -d "$dir" && ! -L "$dir" ]] || return 1
  tmp=$(mktemp "$dir/.yard-settings.XXXXXX") || return 1
  jq -cn --argjson roots "$roots_json" --argjson updates "$updates" --arg default "$default_root" --arg terminal "$terminal" --argjson showCreateTerminal "$show_create_terminal" --argjson ai "$ai" --argjson share "$share" --argjson onboarding "$onboarding" \
    '{version:1, projectRoots:$roots.projectRoots, defaultProjectRoot:$default, terminal:$terminal, showCreateTerminal:$showCreateTerminal, updates:$updates, ai:$ai, share:$share, onboarding:$onboarding}' >"$tmp" || {
    rm -f -- "$tmp"
    return 1
  }
  chmod 600 "$tmp" || {
    rm -f -- "$tmp"
    return 1
  }
  mv -- "$tmp" "$file"
}


settings_emit() {
  local data="$1"
  jq -cn --argjson settings "$data" '{ok:true, action:"settings", settings:$settings}'
}


settings_path_canonical() {
  local path="$1" real
  settings_root_syntax_ok "$path" || return 1
  [[ -d "$path" && ! -L "$path" ]] || return 1
  real=$(realpath -e "$path" 2>/dev/null || true)
  [[ "$real" == "$path" ]] || return 1
  printf '%s\n' "$real"
}


cmd_settings() {
  [[ $# -ge 1 ]] || die "usage: yard settings <get|root-add|root-remove|root-default|updates-set|terminal-set|create-terminal-set|ai-set|share-set|onboarding-set>"
  local action="$1" path="" data="" default_root="" current="" found=false updates key value terminal_path=""
  local -a roots=()
  shift
  case "$action" in
    get)
      [[ $# -eq 0 ]] || die "usage: yard settings get"
      data=$(settings_load) || die "Yard settings are invalid; no changes were made"
      settings_emit "$data"
      ;;
    root-add)
      [[ $# -eq 1 ]] || die "usage: yard settings root-add <directory>"
      path=$(settings_path_canonical "$1" || true)
      [[ -n "$path" ]] || die "choose an existing, canonical folder path"
      data=$(settings_load) || die "Yard settings are invalid; no changes were made"
      default_root=$(jq -r '.defaultProjectRoot' <<<"$data")
      mapfile -t roots < <(jq -r '.projectRoots[]' <<<"$data")
      for current in "${roots[@]}"; do
        [[ "$current" == "$path" ]] && found=true
      done
      if [[ "$found" == false ]]; then
        ((${#roots[@]} < 12)) || die "Yard can scan at most 12 project folders."
        roots+=("$path")
      fi
      data=$(printf '%s\n' "${roots[@]}" | jq -Rsc \
        --arg default "$default_root" --arg terminal "$(jq -r '.terminal' <<<"$data")" \
        --argjson showCreateTerminal "$(jq -c '.showCreateTerminal' <<<"$data")" \
        --argjson updates "$(jq -c '.updates' <<<"$data")" \
        --argjson ai "$(jq -c '.ai' <<<"$data")" --argjson share "$(jq -c '.share' <<<"$data")" \
        --argjson onboarding "$(jq -c '.onboarding' <<<"$data")" \
        '{projectRoots:(split("\n") | map(select(length > 0))), defaultProjectRoot:$default,
          terminal:$terminal, showCreateTerminal:$showCreateTerminal, updates:$updates,
          ai:$ai, share:$share, onboarding:$onboarding}')
      settings_write "$data" "$default_root" || die "could not save Yard settings"
      data=$(settings_load) || die "could not read Yard settings"
      settings_emit "$data"
      ;;
    root-remove)
      [[ $# -eq 1 ]] || die "usage: yard settings root-remove <directory>"
      path="$1"
      settings_root_syntax_ok "$path" || die "invalid project folder"
      data=$(settings_load) || die "Yard settings are invalid; no changes were made"
      default_root=$(jq -r '.defaultProjectRoot' <<<"$data")
      mapfile -t roots < <(jq -r '.projectRoots[]' <<<"$data")
      local -a kept=()
      for current in "${roots[@]}"; do
        if [[ "$current" == "$path" ]]; then
          found=true
        else
          kept+=("$current")
        fi
      done
      [[ "$found" == true ]] || die "project folder is not in Yard settings"
      ((${#kept[@]} > 0)) || die "Yard needs at least one project folder"
      if [[ "$default_root" == "$path" ]]; then default_root=${kept[0]}; fi
      data=$(printf '%s\n' "${kept[@]}" | jq -Rsc \
        --arg default "$default_root" --arg terminal "$(jq -r '.terminal' <<<"$data")" \
        --argjson showCreateTerminal "$(jq -c '.showCreateTerminal' <<<"$data")" \
        --argjson updates "$(jq -c '.updates' <<<"$data")" \
        --argjson ai "$(jq -c '.ai' <<<"$data")" --argjson share "$(jq -c '.share' <<<"$data")" \
        --argjson onboarding "$(jq -c '.onboarding' <<<"$data")" \
        '{projectRoots:(split("\n") | map(select(length > 0))), defaultProjectRoot:$default,
          terminal:$terminal, showCreateTerminal:$showCreateTerminal, updates:$updates,
          ai:$ai, share:$share, onboarding:$onboarding}')
      settings_write "$data" "$default_root" || die "could not save Yard settings"
      data=$(settings_load) || die "could not read Yard settings"
      settings_emit "$data"
      ;;
    root-default)
      [[ $# -eq 1 ]] || die "usage: yard settings root-default <directory>"
      path="$1"
      settings_root_syntax_ok "$path" || die "invalid project folder"
      data=$(settings_load) || die "Yard settings are invalid; no changes were made"
      mapfile -t roots < <(jq -r '.projectRoots[]' <<<"$data")
      for current in "${roots[@]}"; do
        [[ "$current" == "$path" ]] && found=true
      done
      [[ "$found" == true ]] || die "project folder is not in Yard settings"
      settings_write "$(jq -c '{projectRoots:.projectRoots, terminal:.terminal, showCreateTerminal:.showCreateTerminal, updates:.updates, ai:.ai, share:.share, onboarding:.onboarding}' <<<"$data")" "$path" \
        || die "could not save Yard settings"
      data=$(settings_load) || die "could not read Yard settings"
      settings_emit "$data"
      ;;
    updates-set)
      [[ $# -eq 2 ]] || die "usage: yard settings updates-set <automatic|yard|runtimes|mailpit|laravel-cli> <true|false>"
      key="$1"
      value="$2"
      if [[ "$key" == laravel-cli ]]; then key=laravelCli; fi
      case "$key" in
        automatic|yard|runtimes|mailpit|laravelCli) ;;
        *) die "unknown update preference" ;;
      esac
      [[ "$value" == true || "$value" == false ]] || die "update preference must be true or false"
      data=$(settings_load) || die "Yard settings are invalid; no changes were made"
      default_root=$(jq -r '.defaultProjectRoot' <<<"$data")
      updates=$(jq -cn --argjson raw "$(jq -c '.updates' <<<"$data")" \
        --arg key "$key" --argjson value "$value" '$raw | .[$key] = $value')
      data=$(jq -cn --argjson settings "$data" --argjson updates "$updates" \
        '$settings | .updates = $updates')
      settings_write "$data" "$default_root" || die "could not save Yard settings"
      data=$(settings_load) || die "could not read Yard settings"
      settings_emit "$data"
      ;;
    terminal-set)
      [[ $# -eq 1 ]] || die "usage: yard settings terminal-set <system|foot|ghostty|kitty|alacritty>"
      terminal_id_ok "$1" || die "unknown terminal"
      terminal_path=""
      case "$1" in
        system) terminal_path=/usr/bin/xdg-terminal-exec ;;
        foot) terminal_path=/usr/bin/foot ;;
        ghostty) terminal_path=/usr/bin/ghostty ;;
        kitty) terminal_path=/usr/bin/kitty ;;
        alacritty) terminal_path=/usr/bin/alacritty ;;
      esac
      [[ -x "$terminal_path" ]] || die "that terminal is not installed"
      data=$(settings_load) || die "Yard settings are invalid; no changes were made"
      default_root=$(jq -r '.defaultProjectRoot' <<<"$data")
      data=$(jq -cn --argjson settings "$data" --arg terminal "$1" '$settings | .terminal = $terminal')
      settings_write "$data" "$default_root" || die "could not save Yard settings"
      data=$(settings_load) || die "could not read Yard settings"
      settings_emit "$data"
      ;;
    create-terminal-set)
      [[ $# -eq 1 ]] || die "usage: yard settings create-terminal-set <true|false>"
      [[ "$1" == true || "$1" == false ]] || die "setting must be true or false"
      data=$(settings_load) || die "Yard settings are invalid; no changes were made"
      default_root=$(jq -r '.defaultProjectRoot' <<<"$data")
      data=$(jq -cn --argjson settings "$data" --argjson value "$1" '$settings | .showCreateTerminal = $value')
      settings_write "$data" "$default_root" || die "could not save Yard settings"
      data=$(settings_load) || die "could not read Yard settings"
      settings_emit "$data"
      ;;
    ai-set)
      [[ $# -eq 1 ]] || die "usage: yard settings ai-set <off|local|xai>"
      data=$(settings_load) || die "Yard settings are invalid; no changes were made"
      default_root=$(jq -r '.defaultProjectRoot' <<<"$data")
      case "$1" in
        off) data=$(jq -c '.ai = {enabled:false, provider:""}' <<<"$data") ;;
        local) data=$(jq -c '.ai = {enabled:true, provider:"local"}' <<<"$data") ;;
        xai) data=$(jq -c '.ai = {enabled:true, provider:"xai"}' <<<"$data") ;;
        *) die "unknown project summary choice" ;;
      esac
      settings_write "$data" "$default_root" || die "could not save Yard settings"
      data=$(settings_load) || die "could not read Yard settings"
      settings_emit "$data"
      ;;
    share-set)
      [[ $# -eq 1 ]] || die "usage: yard settings share-set <true|false>"
      [[ "$1" == true || "$1" == false ]] || die "setting must be true or false"
      data=$(settings_load) || die "Yard settings are invalid; no changes were made"
      default_root=$(jq -r '.defaultProjectRoot' <<<"$data")
      data=$(jq -c --argjson enabled "$1" '.share = {enabled:$enabled}' <<<"$data")
      settings_write "$data" "$default_root" || die "could not save Yard settings"
      data=$(settings_load) || die "could not read Yard settings"
      settings_emit "$data"
      ;;
    onboarding-set)
      [[ $# -eq 1 ]] || die "usage: yard settings onboarding-set <true|false>"
      [[ "$1" == true || "$1" == false ]] || die "setting must be true or false"
      data=$(settings_load) || die "Yard settings are invalid; no changes were made"
      default_root=$(jq -r '.defaultProjectRoot' <<<"$data")
      data=$(jq -c --argjson completed "$1" '.onboarding = {completed:$completed}' <<<"$data")
      settings_write "$data" "$default_root" || die "could not save Yard settings"
      data=$(settings_load) || die "could not read Yard settings"
      settings_emit "$data"
      ;;
    *) die "usage: yard settings <get|root-add|root-remove|root-default|updates-set|terminal-set|create-terminal-set|ai-set|share-set|onboarding-set>" ;;
  esac
}

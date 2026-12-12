# Sourced by bin/yard. Inventory and removal of Yard-owned files.
# Project folders are never removed. Service data is removed only with
# --delete-data. The plugin directory itself stays; Omarchy removes that.

footprint_state_ok() {
  local state="$1" real
  path_ok "$state" || return 1
  [[ "$state" != "/" && "$state" == */yard ]] || return 1
  [[ -d "$state" && ! -L "$state" ]] || return 1
  real=$(realpath -e "$state" 2>/dev/null || true)
  [[ "$real" == "$state" ]]
}

footprint_owned_names() {
  printf '%s\n' \
    error.log updates.json ai-conversation.json ports shares.json dnsmasq.conf front-install.sh \
    serve create nginx php services
}

footprint_list() {
  local state="$1" config name path kind files='[]' data=false
  config=$(settings_file || true)
  if footprint_state_ok "$state"; then
    while IFS= read -r name; do
      path="$state/$name"
      if [[ -e "$path" && ! -L "$path" ]]; then
        if [[ -d "$path" ]]; then kind=directory; else kind=file; fi
        files=$(jq -cn --argjson cur "$files" --arg name "$name" --arg kind "$kind" '$cur + [{name:$name, kind:$kind}]')
      fi
    done < <(footprint_owned_names)
    if [[ -d "$state/service-data" && ! -L "$state/service-data" ]]; then
      data=true
    fi
  fi
  jq -cn --arg config "$config" --arg state "$state" \
    --argjson configExists "$([[ -n "$config" && -f "$config" && ! -L "$config" ]] && echo true || echo false)" \
    --argjson stateExists "$(footprint_state_ok "$state" && echo true || echo false)" \
    --argjson files "$files" --argjson serviceData "$data" \
    '{config:$config, configExists:$configExists, state:$state, stateExists:$stateExists, files:$files, serviceData:$serviceData}'
}

cmd_footprint() {
  [[ $# -eq 0 ]] || die "usage: yard footprint"
  local state
  state=$(state_path || true)
  [[ -n "$state" ]] || die "could not read Yard state"
  jq -cn --argjson inventory "$(footprint_list "$state")" \
    '$inventory + {ok:true, action:"footprint", projects:"kept", plugin:"The plugin directory stays. Remove it with Omarchy if you want the program gone.",
      front:"Front-door repair is Settings → Local .test domains, and it does not remove Yard."}'
}

remove_owned_unit() {
  local unit="$1" marker="$2"
  [[ -n "$unit" && -f "$unit" && ! -L "$unit" ]] || return 0
  grep -Fqx "$marker" "$unit" || return 0
  rm -f -- "$unit"
}

cmd_remove_yard() {
  local delete_data=0 yes=0 arg state inventory name path config
  while [[ $# -gt 0 ]]; do
    arg="$1"
    case "$arg" in
      --yes) yes=1 ;;
      --delete-data) delete_data=1 ;;
      *) die "usage: yard remove-yard --yes [--delete-data]" ;;
    esac
    shift
  done
  [[ "$yes" == 1 ]] || die "Yard removal needs --yes. Run yard footprint first. Projects are kept. Service data is kept unless you also pass --delete-data."
  state=$(state_path || true)
  [[ -n "$state" ]] || die "could not read Yard state"
  inventory=$(footprint_list "$state")
  if footprint_state_ok "$state"; then
    while IFS= read -r name; do
      path="$state/$name"
      if [[ -e "$path" && ! -L "$path" ]]; then
        rm -rf -- "$path"
      fi
    done < <(footprint_owned_names)
    if [[ "$delete_data" == 1 && -d "$state/service-data" && ! -L "$state/service-data" ]]; then
      rm -rf -- "$state/service-data"
    fi
  fi
  config=$(settings_file || true)
  if [[ -n "$config" && -f "$config" && ! -L "$config" ]]; then
    rm -f -- "$config"
  fi
  remove_owned_unit "$(mailpit_unit || true)" "Description=Mailpit local email testing server"
  local home root
  home=$(config_home || true)
  root=$(plugin_root)
  if [[ -n "$home" && -n "$root" ]]; then
    local ensure="$home/systemd/user/yard-ensure.service"
    if user_ensure_owned "$ensure" "$root/bin/yard" "$root/bin/yard-ensure"; then
      rm -f -- "$ensure"
    fi
  fi
  jq -cn --argjson deleted "$inventory" --argjson deleteData "$([[ $delete_data == 1 ]] && echo true || echo false)" \
    '{ok:true, action:"remove-yard", projects:"kept", deleteData:$deleteData, removed:$deleted}'
}

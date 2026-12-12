# Sourced by bin/yard. Remote update checks only; never installs or changes anything.

updates_cache_file() {
  local state
  state=$(state_path || true)
  [[ -n "$state" ]] || return 1
  printf '%s\n' "$state/updates.json"
}


updates_empty() {
  jq -cn '{version:1, checkedAt:0, checkedAtText:"", yard:{status:"unchecked"}, runtimes:[], laravelCli:{status:"unchecked"}, mailpit:{status:"unchecked"}, containers:{status:"manual"}}'
}


updates_read_cache() {
  local file size
  file=$(updates_cache_file || true)
  if [[ -z "$file" || ! -f "$file" || -L "$file" ]]; then
    updates_empty
    return 0
  fi
  size=$(stat -c '%s' "$file" 2>/dev/null || true)
  if [[ ! "$size" =~ ^[0-9]+$ ]] || (( size > 262144 )) \
    || ! jq -e 'type == "object" and .version == 1 and (.checkedAt | type == "number")' "$file" >/dev/null 2>&1; then
    updates_empty
    return 0
  fi
  jq -c '{version:1, checkedAt:(.checkedAt // 0), checkedAtText:(.checkedAtText // ""), yard:(.yard // {status:"unchecked"}), runtimes:(.runtimes // []), laravelCli:(.laravelCli // {status:"unchecked"}), mailpit:(.mailpit // {status:"unchecked"}), containers:(.containers // {status:"manual"})}' "$file"
}


updates_write_cache() {
  local data="$1" file dir tmp
  jq -e 'type == "object" and .version == 1 and (.checkedAt | type == "number")' <<<"$data" >/dev/null || return 1
  file=$(updates_cache_file) || return 1
  dir=$(dirname "$file")
  mkdir -p -- "$dir" || return 1
  chmod 700 "$dir" 2>/dev/null || true
  tmp=$(mktemp "$dir/.updates.XXXXXX") || return 1
  printf '%s\n' "$data" >"$tmp" || {
    rm -f -- "$tmp"
    return 1
  }
  chmod 600 "$tmp" || {
    rm -f -- "$tmp"
    return 1
  }
  mv -- "$tmp" "$file"
}


version_is_newer() {
  local current="$1" latest="$2" newest
  [[ -n "$current" && -n "$latest" && "$current" != "$latest" ]] || return 1
  newest=$(printf '%s\n%s\n' "$current" "$latest" | LC_ALL=C sort -V | tail -n 1)
  [[ "$newest" == "$latest" ]]
}


check_yard_release() {
  local manifest current major_minor_patch channel prefix file tags latest tag latest_version
  manifest="$(plugin_root)/manifest.json"
  [[ -f "$manifest" && ! -L "$manifest" ]] || {
    jq -cn '{status:"unavailable", current:"", latest:""}'
    return 0
  }
  current=$(jq -r '.version // empty' "$manifest" 2>/dev/null || true)
  if [[ "$current" =~ ^([0-9]+\.[0-9]+\.[0-9]+)(-([a-z]+)\.([0-9]+))?$ ]]; then
    major_minor_patch=${BASH_REMATCH[1]}
    channel=${BASH_REMATCH[3]:-stable}
  else
    jq -cn --arg current "$current" '{status:"unavailable", current:$current, latest:""}'
    return 0
  fi
  file=$(mktemp) || {
    jq -cn --arg current "$current" '{status:"unavailable", current:$current, latest:""}'
    return 0
  }
  if ! release_fetch "https://api.github.com/repos/jonascamitzryden/oma-yard/releases?per_page=100" "$file" 500000 8; then
    rm -f -- "$file"
    jq -cn --arg current "$current" '{status:"unavailable", current:$current, latest:""}'
    return 0
  fi
  if [[ "$channel" == "stable" ]]; then
    tags=$(jq -r '
      if type != "array" then empty else
        .[] | select(.draft != true and .prerelease != true)
        | .tag_name // empty | select(test("^v[0-9]+\\.[0-9]+\\.[0-9]+$"))
      end
    ' "$file" 2>/dev/null | LC_ALL=C sort -V || true)
  else
    prefix="v${major_minor_patch}-${channel}."
    tags=$(jq -r --arg prefix "$prefix" '
      if type != "array" then empty else
        .[] | select(.draft != true and .prerelease == true)
        | .tag_name // empty
        | select(startswith($prefix))
        | select(test("^v[0-9]+\\.[0-9]+\\.[0-9]+-(alpha|beta|rc)\\.[0-9]+$"))
      end
    ' "$file" 2>/dev/null | LC_ALL=C sort -V || true)
  fi
  rm -f -- "$file"
  latest=$(printf '%s\n' "$tags" | tail -n 1)
  [[ -n "$latest" ]] || {
    jq -cn --arg current "$current" '{status:"unavailable", current:$current, latest:""}'
    return 0
  }
  latest_version=${latest#v}
  if version_is_newer "v${current}" "$latest"; then
    jq -cn --arg current "$current" --arg latest "$latest_version" \
      '{status:"available", current:$current, latest:$latest}'
  else
    jq -cn --arg current "$current" --arg latest "$latest_version" \
      '{status:"up-to-date", current:$current, latest:$latest}'
  fi
}


check_runtime_releases() {
  local mise ls_json tool current latest tmp status size
  local -a entries=()
  mise=$(mise_bin || true)
  if [[ -z "$mise" ]]; then
    jq -cn '[{id:"php",status:"unavailable"},{id:"node",status:"unavailable"},{id:"go",status:"unavailable"},{id:"rust",status:"unavailable"}]'
    return 0
  fi
  ls_json=$("$mise" ls --json 2>/dev/null || true)
  jq -e 'type == "object"' >/dev/null 2>&1 <<<"$ls_json" || ls_json='{}'
  for tool in php node go rust; do
    current=$(jq -r --arg tool "$tool" '
      .[$tool] // []
      | map(select(.installed == true and .active == true))
      | .[0].version // empty
    ' <<<"$ls_json")
    if ! version_ok "$current"; then
      current=$(jq -r --arg tool "$tool" '
        .[$tool] // [] | map(select(.installed == true) | .version // empty) | .[]
      ' <<<"$ls_json" | grep -E '^[0-9]+(\.[0-9]+){0,3}$' | LC_ALL=C sort -V | tail -n 1 || true)
    fi
    if ! version_ok "$current" || [[ "$current" == latest || "$current" == lts ]]; then
      entries+=("$(jq -cn --arg id "$tool" '{id:$id,status:"not-installed",current:"",latest:""}')")
      continue
    fi
    tmp=$(mktemp) || {
      entries+=("$(jq -cn --arg id "$tool" --arg current "$current" '{id:$id,status:"unavailable",current:$current,latest:""}')")
      continue
    }
    set +e
    timeout 6 "$mise" ls-remote "$tool" >"$tmp" 2>/dev/null
    status=$?
    set -e
    size=$(stat -c '%s' "$tmp" 2>/dev/null || true)
    if (( status != 0 )) || [[ ! "$size" =~ ^[0-9]+$ ]] || (( size > 1048576 )); then
      rm -f -- "$tmp"
      entries+=("$(jq -cn --arg id "$tool" --arg current "$current" '{id:$id,status:"unavailable",current:$current,latest:""}')")
      continue
    fi
    latest=$(grep -E '^[0-9]+(\.[0-9]+){0,3}$' "$tmp" | LC_ALL=C sort -V | tail -n 1 || true)
    rm -f -- "$tmp"
    if ! version_ok "$latest"; then
      entries+=("$(jq -cn --arg id "$tool" --arg current "$current" '{id:$id,status:"unavailable",current:$current,latest:""}')")
    elif version_is_newer "$current" "$latest"; then
      entries+=("$(jq -cn --arg id "$tool" --arg current "$current" --arg latest "$latest" '{id:$id,status:"available",current:$current,latest:$latest}')")
    else
      entries+=("$(jq -cn --arg id "$tool" --arg current "$current" --arg latest "$latest" '{id:$id,status:"up-to-date",current:$current,latest:$latest}')")
    fi
  done
  printf '%s\n' "${entries[@]}" | jq -sc .
}


check_mailpit_release() {
  local current file json tag latest latest_version
  current=$(mailpit_version || true)
  if [[ -z "$current" ]]; then
    jq -cn '{status:"not-installed", current:"", latest:""}'
    return 0
  fi
  file=$(mktemp) || {
    jq -cn --arg current "$current" '{status:"unavailable", current:$current, latest:""}'
    return 0
  }
  if ! release_fetch "https://api.github.com/repos/axllent/mailpit/releases/latest" "$file" 500000 8; then
    rm -f -- "$file"
    jq -cn --arg current "$current" '{status:"unavailable", current:$current, latest:""}'
    return 0
  fi
  tag=$(jq -r '.tag_name // empty' "$file" 2>/dev/null || true)
  rm -f -- "$file"
  latest=${tag#v}
  if ! version_ok "$latest"; then
    jq -cn --arg current "$current" '{status:"unavailable", current:$current, latest:""}'
  elif version_is_newer "$current" "$latest"; then
    jq -cn --arg current "$current" --arg latest "$latest" \
      '{status:"available", current:$current, latest:$latest}'
  else
    jq -cn --arg current "$current" --arg latest "$latest" \
      '{status:"up-to-date", current:$current, latest:$latest}'
  fi
}


check_laravel_cli_release() {
  local bin output current file tag latest
  bin=$(laravel_cli_bin || true)
  if [[ -z "$bin" ]]; then
    jq -cn '{status:"not-installed",current:"",latest:""}'
    return 0
  fi
  output=$(timeout 10 "$bin" --version 2>/dev/null | head -n 1 || true)
  current=$(sed -nE 's/.*([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' <<<"$output" | head -n 1)
  if ! version_ok "$current"; then
    jq -cn '{status:"unavailable",current:"",latest:""}'
    return 0
  fi
  file=$(mktemp) || {
    jq -cn --arg current "$current" '{status:"unavailable",current:$current,latest:""}'
    return 0
  }
  if ! release_fetch "https://api.github.com/repos/laravel/cli-releases/releases/latest" "$file" 500000 8; then
    rm -f -- "$file"
    jq -cn --arg current "$current" '{status:"unavailable",current:$current,latest:""}'
    return 0
  fi
  tag=$(jq -r '.tag_name // empty' "$file" 2>/dev/null || true)
  rm -f -- "$file"
  latest=${tag#v}
  if ! version_ok "$latest"; then
    jq -cn --arg current "$current" '{status:"unavailable",current:$current,latest:""}'
  elif version_is_newer "$current" "$latest"; then
    jq -cn --arg current "$current" --arg latest "$latest" '{status:"available",current:$current,latest:$latest}'
  else
    jq -cn --arg current "$current" --arg latest "$latest" '{status:"up-to-date",current:$current,latest:$latest}'
  fi
}


cmd_updates() {
  [[ $# -ge 1 ]] || die "usage: yard updates <status|check [--force]>"
  local action="$1" force=false prefs automatic yard_enabled runtimes_enabled mailpit_enabled laravel_cli_enabled
  local cache checked_at now checked_at_text yard_result runtimes_result mailpit_result laravel_cli_result data
  shift
  case "$action" in
    status)
      [[ $# -eq 0 ]] || die "usage: yard updates status"
      cache=$(updates_read_cache) || cache=$(updates_empty)
      jq -cn --argjson result "$cache" '{ok:true, action:"updates-status", result:$result}'
      ;;
    check)
      [[ $# -le 1 ]] || die "usage: yard updates check [--force]"
      if [[ $# -eq 1 ]]; then
        [[ "$1" == "--force" ]] || die "usage: yard updates check [--force]"
        force=true
      fi
      prefs=$(settings_load) || die "Yard settings are invalid; no changes were made"
      automatic=$(jq -r '.updates.automatic == true' <<<"$prefs")
      yard_enabled=$(jq -r '.updates.yard == true' <<<"$prefs")
      runtimes_enabled=$(jq -r '.updates.runtimes == true' <<<"$prefs")
      mailpit_enabled=$(jq -r '.updates.mailpit == true' <<<"$prefs")
      laravel_cli_enabled=$(jq -r '.updates.laravelCli == true' <<<"$prefs")
      cache=$(updates_read_cache) || cache=$(updates_empty)
      checked_at=$(jq -r '.checkedAt // 0' <<<"$cache")
      now=$(date -u +%s)
      checked_at_text=$(date -u +%Y-%m-%dT%H:%M:%SZ)
      if [[ "$force" != true ]]; then
        if [[ "$automatic" != true ]]; then
          jq -cn --argjson result "$cache" '{ok:true, action:"updates-check", cached:true, skipped:"automatic-disabled", result:$result}'
          return 0
        fi
        if [[ "$checked_at" =~ ^[0-9]+$ ]] && (( now - checked_at < 86400 )); then
          jq -cn --argjson result "$cache" '{ok:true, action:"updates-check", cached:true, result:$result}'
          return 0
        fi
      fi
      if [[ "$yard_enabled" == true ]]; then
        yard_result=$(check_yard_release)
      else
        yard_result='{"status":"disabled","current":"","latest":""}'
      fi
      if [[ "$runtimes_enabled" == true ]]; then
        runtimes_result=$(check_runtime_releases)
      else
        runtimes_result='[]'
      fi
      if [[ "$mailpit_enabled" == true ]]; then
        mailpit_result=$(check_mailpit_release)
      else
        mailpit_result='{"status":"disabled","current":"","latest":""}'
      fi
      if [[ "$laravel_cli_enabled" == true ]]; then
        laravel_cli_result=$(check_laravel_cli_release)
      else
        laravel_cli_result='{"status":"disabled","current":"","latest":""}'
      fi
      data=$(jq -cn \
        --argjson checkedAt "$now" \
        --arg checkedAtText "$checked_at_text" \
        --argjson yard "$yard_result" \
        --argjson runtimes "$runtimes_result" \
        --argjson mailpit "$mailpit_result" \
        --argjson laravelCli "$laravel_cli_result" \
        --arg yardSource "https://github.com/jonascamitzryden/oma-yard/releases" \
        --arg runtimeSource "mise" \
        --arg mailpitSource "https://github.com/axllent/mailpit/releases" \
        --arg laravelCliSource "https://github.com/laravel/cli-releases/releases" \
        '{version:1,checkedAt:$checkedAt,checkedAtText:$checkedAtText,
          yard:($yard + {source:$yardSource}),
          runtimes:($runtimes | map(. + {source:$runtimeSource})),
          laravelCli:($laravelCli + {source:$laravelCliSource}),
          mailpit:($mailpit + {source:$mailpitSource}),
          containers:{status:"manual"}}')
      updates_write_cache "$data" || die "could not save update check results"
      jq -cn --argjson result "$data" '{ok:true, action:"updates-check", cached:false, result:$result}'
      ;;
    *) die "usage: yard updates <status|check [--force]>" ;;
  esac
}

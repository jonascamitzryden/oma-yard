# Sourced by bin/yard. Sharing stays off until the user enables it.
# A share records a project name and an expiration. Yard does not start a
# tunnel, so a share is not reachable from another computer.

share_normalize() {
  local raw="${1:-}"
  [[ -n "$raw" ]] || raw='{}'
  jq -cn --argjson raw "$raw" '{enabled:($raw.enabled == true)}'
}

share_enabled() {
  local data
  data=$(settings_load) || return 1
  [[ "$(jq -r '.share.enabled' <<<"$data")" == true ]]
}

share_file() {
  local state
  state=$(state_path || true)
  [[ -n "$state" ]] || return 1
  printf '%s\n' "$state/shares.json"
}

share_read() {
  local file size
  file=$(share_file || true)
  if [[ -z "$file" || ! -f "$file" || -L "$file" ]]; then
    printf '%s\n' '[]'
    return 0
  fi
  size=$(stat -c '%s' "$file" 2>/dev/null || true)
  if [[ ! "$size" =~ ^[0-9]+$ ]] || (( size > 65536 )); then
    printf '%s\n' '[]'
    return 0
  fi
  jq -c 'if type == "array" then . else [] end' "$file" 2>/dev/null || printf '%s\n' '[]'
}

share_write() {
  local data="$1" file dir tmp
  jq -e 'type == "array"' <<<"$data" >/dev/null || return 1
  file=$(share_file) || return 1
  dir=$(dirname "$file")
  mkdir -p -- "$dir" || return 1
  tmp=$(mktemp "$dir/.shares.XXXXXX") || return 1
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

share_active() {
  local now="$1"
  jq -c --argjson now "$now" '[.[] | select(.expiresAt > $now)]'
}

cmd_share() {
  local action="${1:-}" site="" scope="" minutes="" yes=0 id="" rows now stamp active
  shift || true
  case "$action" in
    status)
      [[ $# -eq 0 ]] || die "usage: yard share status"
      now=$(date +%s)
      rows=$(share_read)
      active=$(jq -c --argjson now "$now" '[.[] | select(.expiresAt > $now)]' <<<"$rows")
      jq -cn --argjson enabled "$(share_enabled && echo true || echo false)" --argjson shares "$active" \
        '{ok:true, action:"share", enabled:$enabled, reachable:false,
          tunnel:"Yard does not start a tunnel. A share is not reachable from another computer.",
          shares:$shares}'
      ;;
    create)
      while [[ $# -gt 0 ]]; do
        case "$1" in
          --yes) yes=1 ;;
          --scope) shift; scope="${1:-}" ;;
          --minutes) shift; minutes="${1:-}" ;;
          *)
            [[ -z "$site" ]] || die "usage: yard share create <project> --scope name --minutes <15|60|240> --yes"
            site="$1"
            ;;
        esac
        shift
      done
      [[ -n "$site" && "$scope" == name && "$minutes" =~ ^(15|60|240)$ ]] || die "usage: yard share create <project> --scope name --minutes <15|60|240> --yes"
      name_ok "$site" || die "invalid name"
      site_dir "$site" >/dev/null || die "unknown project"
      [[ "$yes" == 1 ]] || die "Confirm the share with --yes. Yard will store the project name and an expiration. It will not start a tunnel."
      share_enabled || die "Sharing is off. Turn it on in Settings before creating a share."
      now=$(date +%s)
      stamp=$((now + minutes * 60))
      id=$(od -An -N4 -tx1 /dev/urandom | tr -d ' \n')
      [[ "$id" =~ ^[0-9a-f]{8}$ ]] || die "could not store the share"
      rows=$(share_read)
      rows=$(jq -c --argjson now "$now" '[.[] | select(.expiresAt > $now)]' <<<"$rows")
      rows=$(jq -cn --argjson rows "$rows" --arg id "$id" --arg site "$site" --argjson expires "$stamp" --argjson created "$now" \
        '$rows + [{id:$id, site:$site, scope:"name", createdAt:$created, expiresAt:$expires}]')
      share_write "$rows" || die "could not store the share"
      jq -cn --arg id "$id" --arg site "$site" --argjson expires "$stamp" \
        '{ok:true, action:"share-create", id:$id, site:$site, scope:"name", expiresAt:$expires, reachable:false,
          tunnel:"Yard does not start a tunnel. This share is not reachable from another computer."}'
      ;;
    revoke)
      [[ $# -eq 1 ]] || die "usage: yard share revoke <id>"
      id="$1"
      [[ "$id" =~ ^[0-9a-f]{8}$ ]] || die "unknown share"
      now=$(date +%s)
      rows=$(share_read)
      if ! jq -e --arg id "$id" 'any(.[]; .id == $id)' <<<"$rows" >/dev/null; then
        die "unknown share"
      fi
      rows=$(jq -c --arg id "$id" '[.[] | select(.id != $id)]' <<<"$rows")
      share_write "$rows" || die "could not store the share"
      jq -cn --arg id "$id" '{ok:true, action:"share-revoke", id:$id, reachable:false}'
      ;;
    *) die "usage: yard share <status|create|revoke>" ;;
  esac
}

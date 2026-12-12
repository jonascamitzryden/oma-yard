# Sourced by bin/yard. Optional read-only project summary.
# The preview is the only project payload an enabled provider can receive.
# Local stays on this computer. xAI receives that JSON and nothing else.

ai_normalize() {
  local raw="${1:-}"
  [[ -n "$raw" ]] || raw='{}'
  jq -cn --argjson raw "$raw" \
    'if ($raw.enabled == true and ($raw.provider == "local" or $raw.provider == "xai"))
     then {enabled:true, provider:$raw.provider}
     else {enabled:false, provider:""} end'
}

ai_current() {
  local data
  data=$(settings_load) || return 1
  jq -c '.ai // {enabled:false, provider:""}' <<<"$data"
}

ai_sensitive_name() {
  case "$1" in
    .env | .env.* | *.pem | *.key | *.p12 | *.pfx | id_rsa | id_dsa | id_ecdsa | id_ed25519 | credentials | credentials.json | secrets | secrets.json | *.secret)
      return 0
      ;;
  esac
  return 1
}

ai_entry_ok() {
  [[ "$1" =~ ^[A-Za-z0-9._-]{1,80}$ && "$1" != *..* ]]
}

ai_dev_ok() {
  [[ "$1" =~ ^[A-Za-z0-9._:/[:space:]-]{1,80}$ ]]
}

ai_preview_object() {
  local site="$1" dir name php="" dev="" entries='[]' excluded='[]' omitted=0
  dir=$(site_dir "$site" || true)
  [[ -n "$dir" ]] || die "unknown project"
  path_ok "$dir" || die "invalid path"
  [[ -d "$dir" && ! -L "$dir" ]] || die "unknown project"
  while IFS= read -r name; do
    [[ -n "$name" ]] || continue
    if ai_sensitive_name "$name"; then
      if ai_entry_ok "$name"; then
        excluded=$(jq -cn --argjson cur "$excluded" --arg item "$name" '$cur + [$item]')
      else
        omitted=$((omitted + 1))
      fi
      continue
    fi
    if ! ai_entry_ok "$name"; then
      omitted=$((omitted + 1))
      continue
    fi
    if (( $(jq -r 'length' <<<"$entries") >= 80 )); then
      omitted=$((omitted + 1))
      continue
    fi
    entries=$(jq -cn --argjson cur "$entries" --arg item "$name" '$cur + [$item]')
  done < <(find "$dir" -mindepth 1 -maxdepth 1 -printf '%f\n' | LC_ALL=C sort)
  if [[ -f "$dir/composer.json" && ! -L "$dir/composer.json" ]]; then
    php=$(jq -r '.require.php // empty' "$dir/composer.json" 2>/dev/null || true)
    constraint_ok "$php" || php=""
  fi
  if [[ -f "$dir/package.json" && ! -L "$dir/package.json" ]]; then
    dev=$(jq -r '.scripts.dev // empty' "$dir/package.json" 2>/dev/null || true)
    ai_dev_ok "$dev" || dev=""
  fi
  jq -cn \
    --arg name "$site" \
    --arg path "$dir" \
    --arg php "$php" \
    --arg dev "$dev" \
    --argjson entries "$entries" \
    --argjson excluded "$excluded" \
    --argjson omitted "$omitted" \
    '{name:$name, path:$path, php:$php, devScript:$dev, entries:$entries, excluded:$excluded, omitted:$omitted}'
}

ai_conversation_file() {
  local state
  state=$(state_path || true)
  [[ -n "$state" ]] || return 1
  printf '%s\n' "$state/ai-conversation.json"
}

ai_conversation_read() {
  local file size
  file=$(ai_conversation_file || true)
  if [[ -z "$file" || ! -f "$file" || -L "$file" ]]; then
    printf '%s\n' '[]'
    return 0
  fi
  size=$(stat -c '%s' "$file" 2>/dev/null || true)
  if [[ ! "$size" =~ ^[0-9]+$ ]] || (( size > 262144 )); then
    printf '%s\n' '[]'
    return 0
  fi
  jq -c 'if type == "array" then .[:20] else [] end' "$file" 2>/dev/null || printf '%s\n' '[]'
}

ai_conversation_write() {
  local data="$1" file dir tmp
  jq -e 'type == "array" and length <= 20' <<<"$data" >/dev/null || return 1
  file=$(ai_conversation_file) || return 1
  dir=$(dirname "$file")
  mkdir -p -- "$dir" || return 1
  chmod 700 "$dir" 2>/dev/null || true
  tmp=$(mktemp "$dir/.ai-conversation.XXXXXX") || return 1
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

ai_remember() {
  local site="$1" source="$2" text="$3" now rows
  text=$(flatten_notice "$text" 2000)
  [[ -n "$text" ]] || return 1
  now=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  rows=$(ai_conversation_read)
  rows=$(jq -cn --argjson rows "$rows" --arg site "$site" --arg source "$source" --arg text "$text" --arg at "$now" \
    '($rows + [{site:$site, source:$source, at:$at, text:$text}]) | .[-20:]')
  ai_conversation_write "$rows"
}

ai_local_text() {
  local preview="$1"
  jq -r '
    "Local summary for \(.name). PHP request: \(.php). Development script: \(.devScript). Entries: \(.entries | join(", ")). Excluded: \(.excluded | join(", ")). Omitted unsafe names: \(.omitted). Nothing left this computer."
  ' <<<"$preview"
}

ai_key_ok() {
  [[ "$1" =~ ^[A-Za-z0-9_-]{8,256}$ ]]
}

ai_xai_text() {
  local preview="$1" body dest response text key
  key="${XAI_API_KEY:-}"
  ai_key_ok "$key" || die "Set XAI_API_KEY to use the xAI summary. The key is not stored."
  body=$(jq -cn --arg preview "$preview" \
    '{model:"grok-4.7", stream:false, messages:[
      {role:"system", content:"Summarize the approved project JSON in a few sentences. Do not request files, secrets, or shell commands, and do not suggest edits."},
      {role:"user", content:$preview}
    ]}')
  [[ "$(printf '%s' "$body" | wc -c)" -le 12000 ]] || die "the project summary is too large to send"
  if [[ -n "${YARD_FAKE_LOG:-}" ]]; then
    path_ok "${YARD_FAKE_LOG}" || die "could not record the summary request"
    jq -cn --arg body "$body" '{aiRequest:true, body:$body}' >> "${YARD_FAKE_LOG}"
    [[ -n "${YARD_RELEASE_ROOT:-}" ]] || die "could not read the summary"
    path_ok "${YARD_RELEASE_ROOT}" || die "could not read the summary"
    [[ -f "${YARD_RELEASE_ROOT}/ai-chat.json" && ! -L "${YARD_RELEASE_ROOT}/ai-chat.json" ]] || die "could not read the summary"
    response=$(jq -r '.choices[0].message.content // empty' "${YARD_RELEASE_ROOT}/ai-chat.json" 2>/dev/null || true)
    text=$(flatten_notice "$response" 2000)
    [[ -n "$text" ]] || die "could not read the summary"
    printf '%s\n' "$text"
    return 0
  fi
  dest=$(mktemp) || die "could not read the summary"
  if ! curl -fsS --proto '=https' --tlsv1.2 --max-time 25 --max-filesize 200000 \
    -o "$dest" \
    -H 'Content-Type: application/json' \
    -H "Authorization: Bearer ${key}" \
    --data-binary "$body" \
    https://api.x.ai/v1/chat/completions; then
    rm -f -- "$dest"
    die "could not read the summary"
  fi
  response=$(jq -r '.choices[0].message.content // empty' "$dest" 2>/dev/null || true)
  rm -f -- "$dest"
  text=$(flatten_notice "$response" 2000)
  [[ -n "$text" ]] || die "could not read the summary"
  printf '%s\n' "$text"
}

cmd_ai() {
  local action="${1:-}" site="" send=0 preview text source leaves=false settings provider enabled
  shift || true
  case "$action" in
    status)
      [[ $# -eq 0 ]] || die "usage: yard ai status"
      settings=$(ai_current) || die "Yard settings are invalid; no changes were made"
      jq -cn --argjson ai "$settings" \
        '{ok:true, action:"ai", enabled:$ai.enabled, provider:$ai.provider,
          leavesMachine:($ai.enabled and $ai.provider == "xai"),
          retention:"Saved summaries stay on this computer until you clear them."}'
      ;;
    preview)
      [[ $# -eq 1 ]] || die "usage: yard ai preview <project>"
      site="$1"
      name_ok "$site" || die "invalid name"
      preview=$(ai_preview_object "$site")
      settings=$(ai_current) || die "Yard settings are invalid; no changes were made"
      jq -cn --argjson preview "$preview" --argjson ai "$settings" \
        '{ok:true, action:"ai-preview", preview:$preview,
          leavesMachine:($ai.enabled and $ai.provider == "xai"),
          enabled:$ai.enabled, provider:$ai.provider}'
      ;;
    ask)
      while [[ $# -gt 0 ]]; do
        case "$1" in
          --send) send=1 ;;
          *)
            [[ -z "$site" ]] || die "usage: yard ai ask <project> --send"
            site="$1"
            ;;
        esac
        shift
      done
      [[ -n "$site" && "$send" == 1 ]] || die "Show the preview, then run: yard ai ask <project> --send"
      name_ok "$site" || die "invalid name"
      settings=$(ai_current) || die "Yard settings are invalid; no changes were made"
      enabled=$(jq -r '.enabled' <<<"$settings")
      provider=$(jq -r '.provider' <<<"$settings")
      [[ "$enabled" == true ]] || die "The project summary is off. Turn it on in Settings."
      preview=$(ai_preview_object "$site")
      case "$provider" in
        local)
          text=$(ai_local_text "$preview")
          source=local
          leaves=false
          ;;
        xai)
          text=$(ai_xai_text "$preview")
          source=xai
          leaves=true
          ;;
        *) die "The project summary is off. Turn it on in Settings." ;;
      esac
      ai_remember "$site" "$source" "$text" || die "could not save the summary"
      jq -cn --arg site "$site" --arg source "$source" --arg text "$text" \
        --argjson leaves "$leaves" --argjson preview "$preview" \
        '{ok:true, action:"ai-ask", site:$site, source:$source, text:$text, leavesMachine:$leaves, preview:$preview}'
      ;;
    clear)
      [[ $# -eq 0 ]] || die "usage: yard ai clear"
      local file
      file=$(ai_conversation_file || true)
      if [[ -n "$file" && -f "$file" && ! -L "$file" ]]; then
        rm -f -- "$file"
      fi
      jq -cn '{ok:true, action:"ai-clear"}'
      ;;
    *) die "usage: yard ai <status|preview|ask|clear>" ;;
  esac
}

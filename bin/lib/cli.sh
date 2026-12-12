# Sourced by bin/yard. Stable commands a person can type.
# The window passes --json. Other yard commands stay internal.

cli_text_mode() {
  [[ "${CLI_PUBLIC:-0}" == 1 ]] || return 1
  [[ "${CLI_JSON:-0}" == 1 ]] && return 1
  [[ "${CLI_TEXT:-0}" == 1 ]] && return 0
  [[ -t 1 ]]
}

cli_usage() {
  local msg="$1"
  if cli_text_mode; then
    printf '%s\n' "$msg" >&2
  else
    jq -cn --arg error "$msg" '{ok:false, error:$error}'
  fi
  exit 2
}

cli_run() {
  local raw status msg
  set +e
  raw=$("$@")
  status=$?
  set -e
  if (( status != 0 )); then
    if cli_text_mode; then
      msg=$(jq -r '.error // empty' <<<"$raw" 2>/dev/null || true)
      [[ -n "$msg" ]] || msg="failed"
      printf '%s\n' "$msg" >&2
    else
      printf '%s\n' "$raw"
    fi
    exit "$status"
  fi
  CLI_RAW=$raw
}

cli_emit() {
  if cli_text_mode; then
    printf '%s\n' "$1"
  else
    printf '%s\n' "$CLI_RAW"
  fi
}

cmd_help() {
  cat <<'EOF'
Yard

  yard status
  yard sites
  yard start <project>
  yard stop <project>
  yard browser <project>
  yard services
  yard runtimes
  yard logs
  yard help

A terminal shows short sentences. --json prints one JSON object. --text forces the sentences when the output is piped.
Exit 0 on success, 1 when the command fails, and 2 on a usage error.
Yard does not run an arbitrary shell command.
EOF
}

cli_public() {
  local cmd="$1"
  shift
  local arg
  local -a pos=()
  CLI_PUBLIC=1
  CLI_JSON=${CLI_JSON:-0}
  CLI_TEXT=${CLI_TEXT:-0}
  for arg in "$@"; do
    case "$arg" in
      --json) CLI_JSON=1 ;;
      --text) CLI_TEXT=1 ;;
      -*) cli_usage "unknown flag" ;;
      *) pos+=("$arg") ;;
    esac
  done
  if [[ "$CLI_JSON" == 1 && "$CLI_TEXT" == 1 ]]; then
    cli_usage "choose --json or --text"
  fi
  case "$cmd" in
    status)
      [[ ${#pos[@]} -eq 0 ]] || cli_usage "usage: yard status"
      cli_cmd_status
      ;;
    sites)
      [[ ${#pos[@]} -eq 0 ]] || cli_usage "usage: yard sites"
      cli_cmd_sites
      ;;
    start)
      [[ ${#pos[@]} -eq 1 ]] || cli_usage "usage: yard start <project>"
      cli_cmd_start "${pos[0]}"
      ;;
    stop)
      [[ ${#pos[@]} -eq 1 ]] || cli_usage "usage: yard stop <project>"
      cli_cmd_stop "${pos[0]}"
      ;;
    browser)
      [[ ${#pos[@]} -eq 1 ]] || cli_usage "usage: yard browser <project>"
      cli_cmd_browser "${pos[0]}"
      ;;
    services)
      [[ ${#pos[@]} -eq 0 ]] || cli_usage "usage: yard services"
      cli_cmd_services
      ;;
    runtimes)
      [[ ${#pos[@]} -eq 0 ]] || cli_usage "usage: yard runtimes"
      cli_cmd_runtimes
      ;;
    logs)
      [[ ${#pos[@]} -eq 0 ]] || cli_usage "usage: yard logs"
      cli_cmd_logs
      ;;
    *) cli_usage "unknown command" ;;
  esac
}

cli_site_running() {
  local name="$1" dir="$2" state="$3" port="" pid="" kind=""
  if [[ -n "$state" && -f "$state/ports" && ! -L "$state/ports" && -f "$state/serve/$name.pid" && ! -L "$state/serve/$name.pid" ]]; then
    port=$(awk -F '\t' -v n="$name" '$1 == n { print $2; exit }' "$state/ports")
    if [[ "$port" =~ ^81[0-9][0-9]$ ]]; then
      IFS= read -r pid < "$state/serve/$name.pid" || pid=""
      pid=${pid//$'\r'/}
      if proc_is_ours "$pid" "$port"; then
        return 0
      fi
    fi
  fi
  kind=$(dev_kind "$dir" || true)
  [[ -n "$kind" ]] || return 1
  dev_owned "$name" "$dir" "$kind"
}

cli_cmd_status() {
  local projects=0 running=0 services=0 front=false state name dir linked missing hidden
  state=$(state_path || true)
  while IFS=$'\t' read -r name dir linked missing hidden; do
    name_ok "$name" || continue
    projects=$((projects + 1))
    [[ "$missing" == "0" && -n "$dir" ]] || continue
    if cli_site_running "$name" "$dir" "$state"; then
      running=$((running + 1))
    fi
  done < <(each_site)
  cli_run cmd_services
  services=$(jq -r '.services | length' <<<"$CLI_RAW")
  [[ "$services" =~ ^[0-9]+$ ]] || services=0
  if systemctl is-active --quiet yard-nginx.service && systemctl is-active --quiet yard-dnsmasq.service; then
    front=true
  fi
  CLI_RAW=$(jq -cn \
    --argjson projects "$projects" \
    --argjson running "$running" \
    --argjson services "$services" \
    --argjson front "$front" \
    '{ok:true, action:"status", projects:$projects, running:$running, services:$services, front:$front}')
  if cli_text_mode; then
    local door="off"
    [[ "$front" == true ]] && door="on"
    cli_emit "Projects: ${projects}. Running: ${running}. Services: ${services}. Front door: ${door}."
  else
    cli_emit ""
  fi
}

cli_cmd_sites() {
  local text
  cli_run cmd_sites
  if cli_text_mode; then
    text=$(jq -r '
      if (.sites | length) == 0 then "No projects."
      else
        .sites[] |
        (if .holds == false then "Name held"
         elif .missing == true then "Missing"
         elif (.setupComposer == "composer install" or .setupNpm == "npm install" or .setupBuild == "npm run build" or ((.setupMissing // 0) > 0)
               or ((.devKind == "go" or .devKind == "rust") and .dbConfigured != true)
               or ((.devKind == "go" or .devKind == "rust") and .dbDriver != "sqlite" and .dbLocal == true and ((.dbPort // 0) > 0) and .dbPortOpen != true))
           then "Setup required"
         elif (.hasDev == true and .devOwned == true and ((.devPort // 0) <= 0)) then "Running without a browser URL"
         elif ((.hasDev == true and ((.devPort // 0) > 0 or .devOwned == true)) or (.hasFront == true and ((.port // 0) > 0))) then "Running"
         elif (.hasDev == true or .hasFront == true) then "Ready"
         else "Ready to configure" end) as $status |
        (if .hasFront == true and .holds != false and .missing != true then "http://\(.name).test"
         elif ((.devPort // 0) > 0) then "http://127.0.0.1:\(.devPort)"
         else "-" end) as $url |
        "\(.name)  \($status)  \($url)"
      end
    ' <<<"$CLI_RAW")
    cli_emit "$text"
  else
    cli_emit ""
  fi
}

cli_cmd_start() {
  local name="$1" text
  cli_run cmd_dev_start "$name"
  CLI_RAW=$(jq -c '.action = "start"' <<<"$CLI_RAW")
  if cli_text_mode; then
    text=$(jq -r '
      if .finished == true then "\(.site) finished."
      elif (.port | type) == "number" and .port > 0 then "Started \(.site). Listening on 127.0.0.1:\(.port)."
      else "Started \(.site)." end
    ' <<<"$CLI_RAW")
    cli_emit "$text"
  else
    cli_emit ""
  fi
}

cli_cmd_stop() {
  local name="$1" text
  cli_run cmd_dev_stop "$name"
  CLI_RAW=$(jq -c '.action = "stop"' <<<"$CLI_RAW")
  if cli_text_mode; then
    text=$(jq -r '"Stopped \(.site)."' <<<"$CLI_RAW")
    cli_emit "$text"
  else
    cli_emit ""
  fi
}

cli_cmd_browser() {
  local name="$1" text
  cli_run cmd_browser "$name"
  if cli_text_mode; then
    text=$(jq -r '
      if .dev == true then "Opened http://127.0.0.1:\(.port)."
      else "Opened http://\(.site).test." end
    ' <<<"$CLI_RAW")
    cli_emit "$text"
  else
    cli_emit ""
  fi
}

cli_cmd_services() {
  local text
  cli_run cmd_services
  if cli_text_mode; then
    text=$(jq -r '
      if (.services | length) == 0 then "No services."
      else .services[] | "\(.id)  \(.health)  \(.port)" end
    ' <<<"$CLI_RAW")
    cli_emit "$text"
  else
    cli_emit ""
  fi
}

cli_cmd_runtimes() {
  local text
  cli_run cmd_status
  if cli_text_mode; then
    text=$(jq -r '
      if (.languages | length) == 0 then "No runtimes."
      else .languages[] |
        "\(.label)  \(if .active == "" then "not installed" else .active end)  \(.source)"
      end
    ' <<<"$CLI_RAW")
    cli_emit "$text"
  else
    cli_emit ""
  fi
}

cli_cmd_logs() {
  local text
  cli_run cmd_logs
  if cli_text_mode; then
    text=$(jq -r '
      if (.logs | length) == 0 then "No logs."
      else .logs[] |
        "\(.title)  \(.place)\(if .exists == false then "  not there" else "" end)"
      end
    ' <<<"$CLI_RAW")
    cli_emit "$text"
  else
    cli_emit ""
  fi
}

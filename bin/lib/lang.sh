# Sourced by bin/yard. lang helpers.

cmd_use() {
  [[ $# -eq 2 ]] || die "usage: yard use <tool> <version>"
  local tool="$1" version="$2" mise
  mise_tool "$tool" || die "unknown tool"
  version_ok "$version" || die "invalid version"
  mise=$(mise_bin)
  [[ -n "$mise" ]] || die "mise is not installed"
  run_mise "$mise" --yes --quiet use --global --pin "$(mise_id "$tool")@${version}"
  if [[ "$tool" == "php" ]]; then
    restart_unpinned_php
  fi
  jq -cn --arg id "$tool" --arg version "$version" '{ok:true, action:"use", id:$id, version:$version}'
}


cmd_unuse() {
  [[ $# -eq 1 ]] || die "usage: yard unuse <tool>"
  local tool="$1" mise
  mise_tool "$tool" || die "unknown tool"
  mise=$(mise_bin)
  [[ -n "$mise" ]] || die "mise is not installed"
  run_mise "$mise" --yes --quiet unuse --global --no-prune "$(mise_id "$tool")"
  jq -cn --arg id "$tool" '{ok:true, action:"system", id:$id}'
}


cmd_releases() {
  [[ $# -eq 1 ]] || die "usage: yard releases <tool>"
  local tool="$1" mise log status versions_json=""
  mise_tool "$tool" || die "unknown tool"
  mise=$(mise_bin)
  [[ -n "$mise" ]] || die "mise is not installed"
  log=$(mktemp)
  set +e
  timeout 25 "$mise" ls-remote "$(mise_id "$tool")" >"$log" 2>&1
  status=$?
  set -e
  if (( status != 0 )); then
    rm -f "$log"
    die "could not load releases"
  fi
  versions_json=$(grep -E '^(latest|lts|[0-9]+(\.[0-9]+){1,3})$' "$log" | sort -V | tail -n 8 | tac | jq -R . | jq -sc . || true)
  [[ -n "$versions_json" ]] || versions_json='[]'
  rm -f "$log"
  jq -cn --arg id "$tool" --argjson versions "$versions_json" \
    '{ok:true, action:"releases", id:$id, versions:$versions}'
}


lang_add_ok() {
  case "$1" in
    elixir|bun|deno|zig|clojure|scala|vue|react) return 0 ;;
  esac
  return 1
}


cmd_lang_add() {
  [[ $# -eq 1 ]] || die "usage: yard lang-add <tool>"
  local tool="$1" mise
  known_tool "$tool" || die "unknown tool"
  lang_add_ok "$tool" || die "unknown tool"
  mise=$(mise_bin)
  [[ -n "$mise" ]] || die "mise is not installed"
  if [[ "$tool" == vue || "$tool" == react ]]; then
    if ! node_present; then
      run_mise "$mise" --yes --quiet use --global --pin node@lts
    fi
    run_mise "$mise" --yes --quiet use --global --pin "$(mise_id "$tool")@latest"
  elif [[ "$tool" == elixir ]]; then
    run_mise "$mise" --yes --quiet use --global --pin erlang@latest
    run_mise "$mise" --yes --quiet use --global --pin elixir@latest
    run_mise "$mise" x elixir@latest -- mix local.hex --force
  elif [[ "$tool" == scala ]]; then
    run_mise "$mise" --yes --quiet use --global --pin scala@latest
    run_mise "$mise" --yes --quiet use --global --pin scala-cli@latest
  else
    run_mise "$mise" --yes --quiet use --global --pin "${tool}@latest"
  fi
  jq -cn --arg id "$tool" '{ok:true, action:"lang-add", id:$id}'
}


cmd_install() {
  [[ $# -eq 2 ]] || die "usage: yard install <tool> <version>"
  local tool="$1" version="$2" mise
  mise_tool "$tool" || die "unknown tool"
  version_ok "$version" || die "invalid version"
  mise=$(mise_bin)
  [[ -n "$mise" ]] || die "mise is not installed"
  run_mise "$mise" install "$(mise_id "$tool")@${version}"
  jq -cn --arg id "$tool" --arg version "$version" '{ok:true, action:"install", id:$id, version:$version}'
}


cmd_remove() {
  [[ $# -eq 2 ]] || die "usage: yard remove <tool> <version>"
  local tool="$1" version="$2" mise holder=""
  mise_tool "$tool" || die "unknown tool"
  version_ok "$version" || die "invalid version"
  holder=$(version_holder "$tool" "$version" || true)
  if [[ "$holder" == "global" ]]; then
    die "${tool} ${version} is the version for every terminal."
  fi
  if [[ -n "$holder" ]]; then
    die "${holder} is using ${tool} ${version}."
  fi
  mise=$(mise_bin)
  [[ -n "$mise" ]] || die "mise is not installed"
  run_mise "$mise" uninstall --yes --quiet "$(mise_id "$tool")@${version}"
  jq -cn --arg id "$tool" --arg version "$version" '{ok:true, action:"remove", id:$id, version:$version}'
}


cmd_update() {
  [[ $# -eq 2 ]] || die "usage: yard update <tool> <version>"
  local tool="$1" version="$2" mise spec
  mise_tool "$tool" || die "unknown tool"
  version_ok "$version" || die "invalid version"
  spec=$(update_spec "$version")
  version_ok "$spec" || die "invalid version"
  mise=$(mise_bin)
  [[ -n "$mise" ]] || die "mise is not installed"
  run_mise "$mise" install "$(mise_id "$tool")@${spec}"
  if [[ "$tool" == "php" ]]; then
    restart_matching_php "$version"
  fi
  jq -cn --arg id "$tool" --arg version "$spec" '{ok:true, action:"update", id:$id, version:$version}'
}

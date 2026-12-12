# Sourced by bin/yard. sites helpers.

declare -ga YARD_PARK_ROOT_CACHE=()
declare -g YARD_PARK_ROOT_CACHE_READY=0
declare -gA YARD_STACK_ROWS=()
declare -gA YARD_STACK_BAD=()
declare -gA YARD_STACK_SEEN=()
declare -gA YARD_PHP_WANTS=()
declare -gA YARD_PHP_SEEN=()
declare -g YARD_STACK_READY=0
declare -gA PARK_LABEL_BY_PARENT=()
declare -g PARK_LABEL_READY=0
declare -gA ALIAS_INDEX=()
declare -g ALIAS_INDEX_READY=0
declare -ga CATALOG_TOOL_IDS=()
declare -g CATALOG_TOOLS_READY=0

cache_park_roots() {
  local root
  [[ "$YARD_PARK_ROOT_CACHE_READY" == 1 ]] && return 0
  YARD_PARK_ROOT_CACHE=()
  if [[ -n "${YARD_PARK_ROOT:-}" ]]; then
    if [[ ${YARD_PARK_ROOT} =~ ^/[A-Za-z0-9._+/-]+$ && -d ${YARD_PARK_ROOT} ]]; then
      YARD_PARK_ROOT_CACHE+=("$YARD_PARK_ROOT")
    fi
  else
    while IFS= read -r root; do
      [[ -d "$root" && ! -L "$root" ]] || continue
      YARD_PARK_ROOT_CACHE+=("$root")
    done < <(settings_project_roots || true)
  fi
  YARD_PARK_ROOT_CACHE_READY=1
}

park_roots() {
  local root
  cache_park_roots
  for root in "${YARD_PARK_ROOT_CACHE[@]}"; do
    printf '%s\n' "$root"
  done
}


cache_package_metadata_for_projects() {
  local site_rows="${1:-}" root root_real file dir name linked missing hidden holds dev vite build node
  local count=0
  local -a files=()
  local -A seen=()
  if [[ -n "$site_rows" ]]; then
    while IFS=$'\t' read -r name dir linked missing hidden holds; do
      (( count >= 40 )) && break
      [[ "$holds" == 1 && "$missing" == 0 ]] || continue
      path_ok "$dir" || continue
      file="$dir/package.json"
      name_ok "$name" || continue
      [[ -d "$dir" && ! -L "$dir" && -f "$file" && ! -L "$file" ]] || continue
      [[ -z "${seen[$file]+x}" ]] || continue
      seen[$file]=1
      files+=("$file")
      count=$((count + 1))
    done <<< "$site_rows"
  else
    cache_park_roots
    for root in "${YARD_PARK_ROOT_CACHE[@]}"; do
      root_real=$(realpath -e "$root" 2>/dev/null || true)
      [[ -n "$root_real" ]] || continue
      while IFS= read -r file; do
        dir=${file%/package.json}
        name=${dir##*/}
        name_ok "$name" || continue
        [[ -d "$dir" && ! -L "$dir" && -f "$file" && ! -L "$file" ]] || continue
        [[ -z "${seen[$file]+x}" ]] || continue
        seen[$file]=1
        files+=("$file")
        count=$((count + 1))
        (( count >= 40 )) && break
      done < <(find "$root_real" -mindepth 2 -maxdepth 2 -type f -name package.json ! -path '*/.*/*' | sort)
      (( count >= 40 )) && break
    done
    while IFS=$'\t' read -r name dir; do
      path_ok "$dir" || continue
      file="$dir/package.json"
      name_ok "$name" || continue
      [[ -d "$dir" && ! -L "$dir" && -f "$file" && ! -L "$file" ]] || continue
      [[ -z "${seen[$file]+x}" ]] || continue
      seen[$file]=1
      files+=("$file")
      count=$((count + 1))
      (( count >= 40 )) && break
    done < <(read_link_rows)
  fi
  ((${#files[@]})) || return 0
  while IFS=$'\t' read -r file dev vite build node; do
    path_ok "$file" || continue
    YARD_PACKAGE_DEV_CACHE[$file]="$dev"
    YARD_PACKAGE_VITE_CACHE[$file]="$vite"
    YARD_PACKAGE_BUILD_CACHE[$file]="$build"
    YARD_PACKAGE_NODE_CACHE[$file]="$node"
  done < <(jq -r '
    input_filename as $file
    | (.scripts.dev // null) as $dev
    | [
        $file,
        (($dev | type) == "string"
          and (($dev | sub("\\n+$"; "")) | length) > 0
          and (($dev | sub("\\n+$"; "")) | length) <= 400
          and (($dev | sub("\\n+$"; "")) | contains("\\n") | not)),
        (((.dependencies.vite? // null) | type == "string")
          or ((.devDependencies.vite? // null) | type == "string")),
        (((.scripts.build // null) | type) == "string" and .scripts.build != ""),
        (if ((.engines.node // null) | type) == "string" then .engines.node else "" end)
      ] | @tsv
  ' "${files[@]}" 2>/dev/null || true)
}


is_parked_dir() {
  local dir="$1"
  [[ -d "$dir" && ! -L "$dir" ]] || return 1
  [[ -f "$dir/artisan" || -f "$dir/composer.json" ]]
}


park_native_dir() {
  local dir="$1"
  [[ -d "$dir" && ! -L "$dir" ]] || return 1
  if [[ -f "$dir/Cargo.toml" && ! -L "$dir/Cargo.toml" ]]; then
    return 0
  fi
  if [[ -f "$dir/go.mod" && ! -L "$dir/go.mod" ]]; then
    return 0
  fi
  return 1
}


is_node_dir() {
  local dir="$1"
  [[ -d "$dir" && ! -L "$dir" ]] || return 1
  package_has_dev_script "$dir/package.json"
}


is_linked_dir() {
  local dir="$1"
  is_parked_dir "$dir" && return 0
  if [[ -n "$(site_public "$dir" || true)" ]]; then
    return 0
  fi
  if [[ -f "$dir/Cargo.toml" && ! -L "$dir/Cargo.toml" ]]; then
    return 0
  fi
  if [[ -f "$dir/go.mod" && ! -L "$dir/go.mod" ]]; then
    return 0
  fi
  is_node_dir "$dir"
}


read_site_lang() {
  local dir="$1"
  if [[ -f "$dir/Cargo.toml" && ! -L "$dir/Cargo.toml" ]]; then
    SITE_LANG=rust
  elif [[ -f "$dir/go.mod" && ! -L "$dir/go.mod" ]]; then
    SITE_LANG=go
  elif [[ -f "$dir/composer.json" && ! -L "$dir/composer.json" ]] || [[ -f "$dir/artisan" && ! -L "$dir/artisan" ]]; then
    SITE_LANG=php
  elif [[ -f "$dir/package.json" && ! -L "$dir/package.json" ]]; then
    SITE_LANG=node
  else
    SITE_LANG=php
  fi
  printf '%s\n' "$SITE_LANG"
}


read_rust_wants() {
  local dir="$1" file line value=""
  RUST_WANTS=""
  file="$dir/Cargo.toml"
  [[ -f "$file" && ! -L "$file" ]] || return 0
  line=$(grep -E '^[[:space:]]*rust-version[[:space:]]*=' "$file" | head -n 1 || true)
  value=$(printf '%s\n' "$line" | sed -nE 's/^[[:space:]]*rust-version[[:space:]]*=[[:space:]]*"([^"]*)".*/\1/p')
  [[ -n "$value" ]] || value=$(printf '%s\n' "$line" | sed -nE "s/^[[:space:]]*rust-version[[:space:]]*=[[:space:]]*'([^']*)'.*/\1/p")
  version_ok "$value" || value=""
  RUST_WANTS=$value
  printf '%s' "$value"
}


stack_interesting_def() {
  cat <<'EOF'
def interesting:
  (. | type) == "string"
  and length <= 80
  and (contains("..") | not)
  and (
    . == "statamic/cms"
    or . == "filament/filament"
    or . == "livewire/livewire"
    or . == "livewire/flux"
    or . == "livewire/volt"
    or . == "laravel/fortify"
    or . == "laravel/sanctum"
    or . == "laravel/horizon"
    or . == "laravel/reverb"
    or . == "inertiajs/inertia-laravel"
    or . == "@inertiajs/react"
    or . == "@inertiajs/vue3"
    or . == "@inertiajs/svelte"
    or . == "@inertiajs/vite"
    or . == "react"
    or . == "react-dom"
    or . == "@vitejs/plugin-react"
    or . == "vue"
    or . == "@vitejs/plugin-vue"
    or . == "svelte"
    or . == "alpinejs"
    or . == "tailwindcss"
    or . == "vite"
    or . == "vite-plus"
    or . == "laravel-vite-plugin"
    or startswith("@tailwindcss/")
    or startswith("@vitejs/")
  );
EOF
}


stack_name_ok() {
  [[ "$1" =~ ^(@[A-Za-z0-9][A-Za-z0-9._-]*/)?[A-Za-z0-9][A-Za-z0-9._/-]*$ && "$1" != *..* && ${#1} -le 80 ]]
}


stack_have_name() {
  [[ -n "${STACK_HAVE[$1]+x}" ]]
}


stack_have_prefix() {
  local name prefix="$1"
  for name in "${!STACK_HAVE[@]}"; do
    [[ "$name" == "$prefix"* ]] && return 0
  done
  return 1
}


stack_installed_ok() {
  local v="$1"
  [[ "$v" == v* ]] && v="${v#v}"
  [[ "$v" =~ ^[0-9]+(\.[0-9]+){0,3}$ && ${#v} -le 32 ]]
}


stack_normalize_installed() {
  local v="$1"
  [[ "$v" == v* ]] && v="${v#v}"
  NORM_LOCK=$v
  printf '%s' "$v"
}


stack_asked_ok() {
  local v="$1" re='^[\^~=]?v?[0-9]+(\.[0-9]+){0,3}(@(alpha|beta|RC|dev|stable))?$'
  [[ ${#v} -le 40 && "$v" != *"<"* && "$v" != *">"* && "$v" != *"&"* && "$v" != *" "* && "$v" != *"|"* && "$v" != *":"* && "$v" != *"/"* ]] || return 1
  [[ "$v" =~ $re ]]
}


stack_normalize_ask() {
  local v="$1" lead=""
  case "$v" in
    ^*|~*|=*) lead="${v:0:1}"; v="${v:1}" ;;
  esac
  [[ "$v" == v* ]] && v="${v#v}"
  NORM_ASK="${lead}${v}"
  printf '%s' "$NORM_ASK"
}


stack_product_packages() {
  case "$1" in
    statamic) printf '%s\n' statamic/cms ;;
    filament) printf '%s\n' filament/filament ;;
    livewire) printf '%s\n' livewire/livewire ;;
    flux) printf '%s\n' livewire/flux ;;
    volt) printf '%s\n' livewire/volt ;;
    fortify) printf '%s\n' laravel/fortify ;;
    sanctum) printf '%s\n' laravel/sanctum ;;
    horizon) printf '%s\n' laravel/horizon ;;
    reverb) printf '%s\n' laravel/reverb ;;
    inertia)
      printf '%s\n' @inertiajs/react @inertiajs/vue3 @inertiajs/svelte inertiajs/inertia-laravel @inertiajs/vite
      ;;
    react) printf '%s\n' react ;;
    vue) printf '%s\n' vue ;;
    svelte) printf '%s\n' svelte ;;
    alpine) printf '%s\n' alpinejs ;;
    tailwind) printf '%s\n' tailwindcss ;;
    vite) printf '%s\n' vite-plus vite ;;
  esac
}


stack_products_into() {
  STACK_PRODUCTS=()
  case "$1" in
    statamic) STACK_PRODUCTS=(statamic/cms) ;;
    filament) STACK_PRODUCTS=(filament/filament) ;;
    livewire) STACK_PRODUCTS=(livewire/livewire) ;;
    flux) STACK_PRODUCTS=(livewire/flux) ;;
    volt) STACK_PRODUCTS=(livewire/volt) ;;
    fortify) STACK_PRODUCTS=(laravel/fortify) ;;
    sanctum) STACK_PRODUCTS=(laravel/sanctum) ;;
    horizon) STACK_PRODUCTS=(laravel/horizon) ;;
    reverb) STACK_PRODUCTS=(laravel/reverb) ;;
    inertia) STACK_PRODUCTS=(@inertiajs/react @inertiajs/vue3 @inertiajs/svelte inertiajs/inertia-laravel @inertiajs/vite) ;;
    react) STACK_PRODUCTS=(react) ;;
    vue) STACK_PRODUCTS=(vue) ;;
    svelte) STACK_PRODUCTS=(svelte) ;;
    alpine) STACK_PRODUCTS=(alpinejs) ;;
    tailwind) STACK_PRODUCTS=(tailwindcss) ;;
    vite) STACK_PRODUCTS=(vite-plus vite) ;;
  esac
}


stack_fill_version() {
  local id="$1" pkg spec
  STACK_LINE_FROM=""
  STACK_LINE_VER=""
  stack_products_into "$id"
  for pkg in "${STACK_PRODUCTS[@]}"; do
    [[ -n "$pkg" && -n "${STACK_LOCK[$pkg]+x}" ]] || continue
    STACK_LINE_FROM=lock
    STACK_LINE_VER=${STACK_LOCK[$pkg]}
    return 0
  done
  for pkg in "${STACK_PRODUCTS[@]}"; do
    [[ -n "$pkg" && -n "${STACK_ASK[$pkg]+x}" ]] || continue
    spec="${STACK_ASK[$pkg]}"
    stack_asked_ok "$spec" || continue
    stack_normalize_ask "$spec" >/dev/null
    STACK_LINE_FROM=ask
    STACK_LINE_VER=$NORM_ASK
    return 0
  done
  return 0
}


stack_cat_or_null() {
  if [[ -f "$1" && ! -L "$1" ]]; then
    cat "$1"
  else
    printf 'null\n'
  fi
}


stack_take_row() {
  local kind="$1" name="$2" spec="$3"
  [[ -n "$name" ]] || return 0
  stack_name_ok "$name" || return 0
  if [[ "$kind" == have ]]; then
    STACK_HAVE["$name"]=1
    [[ -n "$spec" && ${#spec} -le 80 ]] || return 0
    STACK_ASK["$name"]="$spec"
  elif [[ "$kind" == lock ]]; then
    stack_installed_ok "$spec" || return 0
    stack_normalize_installed "$spec" >/dev/null
    STACK_LOCK["$name"]=$NORM_LOCK
  fi
}


# One jq reads every project manifest. A file that is not JSON marks that
# project bad and drops its stack rows, matching the old per-project jq.
cache_project_stacks() {
  local rows="${1-}"
  [[ "$YARD_STACK_READY" == 1 ]] && return 0
  YARD_STACK_ROWS=()
  YARD_STACK_BAD=()
  YARD_STACK_SEEN=()
  YARD_PHP_WANTS=()
  YARD_PHP_SEEN=()
  local name dir linked missing hidden holds holder count=0
  local -a dirs=()
  local -A seen_dir=()
  local payload out line d kind c3 c4 role path body size
  while IFS=$'\t' read -r name dir linked missing hidden holds holder || [[ -n "${name:-}" ]]; do
    (( count >= 40 )) && break
    name_ok "$name" || continue
    [[ "$missing" == "0" && -n "$dir" ]] || continue
    path_ok "$dir" || continue
    [[ -z "${seen_dir[$dir]+x}" ]] || continue
    seen_dir["$dir"]=1
    dirs+=("$dir")
    count=$((count + 1))
  done <<< "$rows"
  if ((${#dirs[@]} == 0)); then
    YARD_STACK_READY=1
    return 0
  fi
  payload=$(mktemp)
  out=$(mktemp)
  {
    for dir in "${dirs[@]}"; do
      for role in composer package clock plock; do
        case "$role" in
          composer) path="$dir/composer.json" ;;
          package) path="$dir/package.json" ;;
          clock) path="$dir/composer.lock" ;;
          plock) path="$dir/package-lock.json" ;;
        esac
        printf '%s\0%s\0' "$dir" "$role"
        if [[ -f "$path" && ! -L "$path" ]]; then
          size=$(stat -c '%s' "$path" 2>/dev/null || echo 0)
          # Keep discovery bounded. A huge lockfile must not block the entire
          # Applications pane; setup details can still be inspected in Logs.
          if [[ "$size" =~ ^[0-9]+$ && "$size" -le 65536 ]]; then
            body=$(<"$path") || body=""
            printf '%s' "$body"
          else
            printf 'null'
          fi
        else
          printf 'null'
        fi
        printf '\0'
      done
    done
  } > "$payload"
  if ! jq -Rrs "$(stack_interesting_def)"'
def bag: if type == "object" then . else {} end;
def parsed:
  if . == "null" or ((gsub("[[:space:]]+"; "") | length) == 0) then {ok:true, doc:null}
  else try {ok:true, doc:fromjson} catch {ok:false, doc:null} end;
def specs($doc):
  if $doc == null then empty
  else
    [ ($doc.require | bag), ($doc["require-dev"] | bag), ($doc.dependencies | bag), ($doc.devDependencies | bag) ]
    | add
    | to_entries[]
    | select((.key | interesting) and (.value | type) == "string")
    | select((.key | test("[\t\n\r\\\\\"]") | not) and (.value | test("[\t\n\r\\\\\"]") | not))
    | ["have", .key, .value]
  end;
def locks_composer($doc):
  if $doc == null then empty
  else
    [ $doc.packages[]?, $doc["packages-dev"][]? ]
    | .[]
    | select((.name | interesting) and (.version | type) == "string")
    | select((.name | test("[\t\n\r\\\\\"]") | not) and (.version | test("[\t\n\r\\\\\"]") | not))
    | ["lock", .name, .version]
  end;
def locks_npm($doc):
  if $doc == null then empty
  elif (($doc.packages | type) == "object") and (($doc.packages | length) > 0) then
    $doc.packages
    | to_entries[]
    | select(.key | startswith("node_modules/"))
    | .key[13:] as $name
    | select($name | contains("node_modules/") | not)
    | select($name | interesting)
    | select((.value.version | type) == "string")
    | select(($name | test("[\t\n\r\\\\\"]") | not) and (.value.version | test("[\t\n\r\\\\\"]") | not))
    | ["lock", $name, .value.version]
  else
    ($doc.dependencies // {})
    | to_entries[]
    | select((.key | interesting) and (.value.version | type) == "string")
    | select((.key | test("[\t\n\r\\\\\"]") | not) and (.value.version | test("[\t\n\r\\\\\"]") | not))
    | ["lock", .key, .value.version]
  end;
def rows_for($role; $doc):
  if $role == "composer" or $role == "package" then specs($doc)
  elif $role == "clock" then locks_composer($doc)
  elif $role == "plock" then locks_npm($doc)
  else empty end;
split("\u0000")
| if (length > 0 and .[-1] == "") then .[:-1] else . end
| [ range(0; length; 3) as $i | {dir:.[$i], role:.[$i+1], body:(.[$i+2] | parsed)} ]
| group_by(.dir)[]
| . as $files
| ($files[0].dir) as $dir
| select($dir != null and $dir != "")
| (first($files[] | select(.role == "composer")) // {body:{ok:false, doc:null}}) as $composer
| if ($composer.body.ok and (($composer.body.doc.require.php // null) | type) == "string"
      and (($composer.body.doc.require.php | test("[\t\n\r]")) | not))
    then "\($dir)\tphp\t\($composer.body.doc.require.php)"
    else empty end,
  (if any($files[]; .body.ok | not) then "\($dir)\tbad"
   else
     $files[]
     | .role as $role
     | .body.doc as $doc
     | rows_for($role; $doc)
     | "\($dir)\t\(.[0])\t\(.[1])\t\(.[2])"
   end)
' "$payload" > "$out"; then
    rm -f "$payload" "$out"
    return 0
  fi
  rm -f "$payload"
  while IFS=$'\t' read -r d kind c3 c4 || [[ -n "${d:-}" ]]; do
    [[ -n "$d" ]] || continue
    path_ok "$d" || continue
    case "$kind" in
      bad) YARD_STACK_BAD["$d"]=1 ;;
      php)
        YARD_PHP_SEEN["$d"]=1
        YARD_PHP_WANTS["$d"]=$c3
        ;;
      have|lock)
        [[ -n "$c3" ]] || continue
        YARD_STACK_ROWS["$d"]+="${kind}"$'\t'"${c3}"$'\t'"${c4}"$'\n'
        ;;
    esac
  done < "$out"
  rm -f "$out"
  for dir in "${dirs[@]}"; do
    YARD_STACK_SEEN["$dir"]=1
    if [[ -z "${YARD_PHP_SEEN[$dir]+x}" ]]; then
      YARD_PHP_SEEN["$dir"]=1
      YARD_PHP_WANTS["$dir"]=""
    fi
  done
  YARD_STACK_READY=1
}


read_stack() {
  local dir="$1" id line from ver kind name spec
  local stack_json='[' stack_first=1 stack_feed="" use_feed=0
  local -A STACK_HAVE=()
  local -A STACK_ASK=()
  local -A STACK_LOCK=()
  local -a found=()
  SITE_STACK_JSON='[]'
  if [[ "${YARD_STACK_SEEN[$dir]:-}" == 1 ]]; then
    if [[ "${YARD_STACK_BAD[$dir]:-}" == 1 ]]; then
      return 0
    fi
    stack_feed=${YARD_STACK_ROWS[$dir]:-}
    use_feed=1
  fi
  if [[ "$use_feed" == 1 ]]; then
    while IFS=$'\t' read -r kind name spec; do
      stack_take_row "$kind" "$name" "$spec"
    done <<< "$stack_feed"
  else
  while IFS=$'\t' read -r kind name spec; do
    stack_take_row "$kind" "$name" "$spec"
  done < <(jq -nr \
    --slurpfile composer <(stack_cat_or_null "$dir/composer.json") \
    --slurpfile package <(stack_cat_or_null "$dir/package.json") \
    --slurpfile clock <(stack_cat_or_null "$dir/composer.lock") \
    --slurpfile plock <(stack_cat_or_null "$dir/package-lock.json") \
    "$(stack_interesting_def)"'
    def bag: if type == "object" then . else {} end;
    def specs($doc):
      if $doc == null then empty
      else
        [ ($doc.require | bag), ($doc["require-dev"] | bag), ($doc.dependencies | bag), ($doc.devDependencies | bag) ]
        | add
        | to_entries[]
        | select((.key | interesting) and (.value | type) == "string")
        | ["have", .key, .value]
        | @tsv
      end;
    def locks_composer($doc):
      if $doc == null then empty
      else
        [ $doc.packages[]?, $doc["packages-dev"][]? ]
        | .[]
        | select((.name | interesting) and (.version | type) == "string")
        | ["lock", .name, .version]
        | @tsv
      end;
    def locks_npm($doc):
      if $doc == null then empty
      elif (($doc.packages | type) == "object") and (($doc.packages | length) > 0) then
        $doc.packages
        | to_entries[]
        | select(.key | startswith("node_modules/"))
        | .key[13:] as $name
        | select($name | contains("node_modules/") | not)
        | select($name | interesting)
        | select((.value.version | type) == "string")
        | ["lock", $name, .value.version]
        | @tsv
      else
        ($doc.dependencies // {})
        | to_entries[]
        | select((.key | interesting) and (.value.version | type) == "string")
        | ["lock", .key, .value.version]
        | @tsv
      end;
    specs($composer[0]), specs($package[0]), locks_composer($clock[0]), locks_npm($plock[0])
  ' || true)
  fi
  stack_have_name statamic/cms && found+=(statamic)
  stack_have_name filament/filament && found+=(filament)
  stack_have_name livewire/livewire && found+=(livewire)
  stack_have_name livewire/flux && found+=(flux)
  stack_have_name livewire/volt && found+=(volt)
  stack_have_name laravel/fortify && found+=(fortify)
  stack_have_name laravel/sanctum && found+=(sanctum)
  stack_have_name laravel/horizon && found+=(horizon)
  stack_have_name laravel/reverb && found+=(reverb)
  if stack_have_name inertiajs/inertia-laravel || stack_have_name @inertiajs/react \
    || stack_have_name @inertiajs/vue3 || stack_have_name @inertiajs/svelte \
    || stack_have_name @inertiajs/vite; then
    found+=(inertia)
  fi
  if stack_have_name react || stack_have_name react-dom || stack_have_name @vitejs/plugin-react; then
    found+=(react)
  fi
  if stack_have_name vue || stack_have_name @vitejs/plugin-vue || stack_have_name @inertiajs/vue3; then
    found+=(vue)
  fi
  if stack_have_name svelte || stack_have_name @inertiajs/svelte; then
    found+=(svelte)
  fi
  stack_have_name alpinejs && found+=(alpine)
  if stack_have_name tailwindcss || stack_have_prefix @tailwindcss/; then
    found+=(tailwind)
  fi
  if stack_have_name vite || stack_have_name vite-plus || stack_have_name laravel-vite-plugin || stack_have_prefix @vitejs/; then
    found+=(vite)
  fi
  if ((${#found[@]} > 12)); then
    found=("${found[@]:0:12}")
  fi
  if ((${#found[@]} == 0)); then
    return 0
  fi
  stack_json='['
  stack_first=1
  for id in "${found[@]}"; do
    from=""
    ver=""
    stack_fill_version "$id" || true
    from=$STACK_LINE_FROM
    ver=$STACK_LINE_VER
    if [[ "$from" != lock && "$from" != ask ]]; then
      from=""
      ver=""
    fi
    [[ "$id" != *$'\t'* && "$ver" != *$'\t'* && "$ver" != *$'\n'* && "$ver" != *\"* && "$ver" != *\\* ]] || continue
    [[ "$stack_first" == 1 ]] || stack_json+=','
    stack_first=0
    if [[ -n "$ver" && ( "$from" == lock || "$from" == ask ) ]]; then
      stack_json+="{\"id\":\"${id}\",\"version\":\"${ver}\",\"from\":\"${from}\"}"
    else
      stack_json+="{\"id\":\"${id}\"}"
    fi
  done
  stack_json+=']'
  if [[ "$stack_first" == 1 ]]; then
    SITE_STACK_JSON='[]'
  else
    SITE_STACK_JSON=$stack_json
  fi
}


# Columns: name, dir, linked, missing, hidden, holds, holder.
# holds is 1 when this row owns the .test name. A later folder with the same
# name is still listed, with holds 0 and the holding folder in the last column.
# The holder keeps the name. The other row is not a second DNS name.
scan_site_rows() {
  local -A hidden=() seen=() holder_of=()
  local state name path dir count=0 root root_real hide_flag holder missing
  state=$(state_path || true)
  if [[ -n "$state" && -f "$state/hidden" ]]; then
    while IFS= read -r name || [[ -n "$name" ]]; do
      name_ok "$name" || continue
      hidden["$name"]=1
      count=$((count + 1))
      (( count >= 40 )) && break
    done < "$state/hidden"
  fi
  count=0
  while IFS= read -r root; do
    [[ -n "$root" && -d "$root" ]] || continue
    root_real=$(realpath -e "$root" 2>/dev/null || true)
    [[ -n "$root_real" ]] || continue
    while IFS= read -r dir; do
      (( count >= 40 )) && break
      name=${dir##*/}
      name_ok "$name" || continue
      [[ -d "$dir" && ! -L "$dir" ]] || continue
      is_parked_dir "$dir" || park_native_dir "$dir" || is_node_dir "$dir" || continue
      hide_flag=0
      [[ -n "${hidden[$name]+x}" ]] && hide_flag=1
      if [[ -n "${seen[$name]+x}" ]]; then
        holder=${holder_of[$name]:-}
        path_ok "$holder" || holder=""
        printf '%s\t%s\t0\t0\t%s\t0\t%s\n' "$name" "$dir" "$hide_flag" "$holder" 2>/dev/null || break
      else
        seen["$name"]=1
        holder_of["$name"]=$dir
        printf '%s\t%s\t0\t0\t%s\t1\t\n' "$name" "$dir" "$hide_flag" 2>/dev/null || break
      fi
      count=$((count + 1))
    done < <(find "$root_real" -mindepth 1 -maxdepth 1 -type d ! -name '.*' | sort)
    (( count >= 40 )) && break
  done < <(park_roots)
  [[ -n "$state" && -f "$state/links" ]] || return 0
  while IFS=$'\t' read -r name path || [[ -n "${name:-}" ]]; do
    (( count >= 40 )) && break
    name_ok "$name" || continue
    path_ok "$path" || continue
    hide_flag=0
    [[ -n "${hidden[$name]+x}" ]] && hide_flag=1
    if [[ -d "$path" && ! -L "$path" ]] && real=$(realpath -e "$path" 2>/dev/null) && [[ "$real" == "$path" ]] && is_linked_dir "$path"; then
      missing=0
      dir=$path
    else
      missing=1
      dir=$path
    fi
    if [[ -n "${seen[$name]+x}" ]]; then
      holder=${holder_of[$name]:-}
      path_ok "$holder" || holder=""
      printf '%s\t%s\t1\t%s\t%s\t0\t%s\n' "$name" "$dir" "$missing" "$hide_flag" "$holder"
    else
      seen["$name"]=1
      holder_of["$name"]=$dir
      printf '%s\t%s\t1\t%s\t%s\t1\t\n' "$name" "$dir" "$missing" "$hide_flag"
    fi
    count=$((count + 1))
  done < "$state/links"
}


each_site() {
  local name dir linked missing hidden holds holder
  while IFS=$'\t' read -r name dir linked missing hidden holds holder; do
    [[ "$holds" == "1" ]] || continue
    printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$dir" "$linked" "$missing" "$hidden" 2>/dev/null || break
  done < <(scan_site_rows)
}


find_site() {
  local want="$1" name dir linked missing hidden
  name_ok "$want" || return 1
  while IFS=$'\t' read -r name dir linked missing hidden; do
    if [[ "$name" == "$want" ]]; then
      printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$dir" "$linked" "$missing" "$hidden"
      return 0
    fi
  done < <(each_site)
  return 1
}


site_dir() {
  local want="$1" name dir linked missing hidden
  name_ok "$want" || return 1
  while IFS=$'\t' read -r name dir linked missing hidden; do
    [[ "$name" == "$want" ]] || continue
    [[ "$hidden" == "1" || "$missing" == "1" || -z "$dir" ]] && return 1
    printf '%s\n' "$dir"
    return 0
  done < <(each_site)
  return 1
}


explain_site() {
  local name="$1" row missing hidden
  name_ok "$name" || return 0
  row=$(find_site "$name" || true)
  [[ -n "$row" ]] || return 0
  IFS=$'\t' read -r _ _ _ missing hidden <<<"$row"
  if [[ "$hidden" == "1" ]]; then
    die "that application is hidden."
  fi
  if [[ "$missing" == "1" ]]; then
    die "this folder is missing."
  fi
  return 0
}


load_park_label_map() {
  local root root_real label
  [[ "$PARK_LABEL_READY" == 1 ]] && return 0
  PARK_LABEL_BY_PARENT=()
  cache_park_roots
  for root in "${YARD_PARK_ROOT_CACHE[@]}"; do
    [[ -n "$root" && -d "$root" ]] || continue
    root_real=$(realpath -e "$root" 2>/dev/null || true)
    [[ -n "$root_real" ]] || continue
    [[ -z "${PARK_LABEL_BY_PARENT[$root_real]+x}" ]] || continue
    label=${root_real##*/}
    [[ "$label" =~ ^[A-Za-z0-9._-]{1,32}$ ]] || label="park"
    PARK_LABEL_BY_PARENT["$root_real"]=$label
  done
  PARK_LABEL_READY=1
}


park_label() {
  local dir="$1" parent
  PARK_LABEL=""
  load_park_label_map
  parent=${dir%/*}
  [[ -n "$parent" && -n "${PARK_LABEL_BY_PARENT[$parent]+x}" ]] || return 1
  PARK_LABEL=${PARK_LABEL_BY_PARENT[$parent]}
  printf '%s\n' "$PARK_LABEL"
}


read_pin() {
  local dir="$1" tool="$2" file line value
  for file in "$dir/mise.toml" "$dir/.mise.toml"; do
    [[ -f "$file" ]] || continue
    line=$(grep -E "^[[:space:]]*${tool}[[:space:]]*=" "$file" | head -n 1 || true)
    value=$(printf '%s\n' "$line" | sed -nE 's/.*"([A-Za-z0-9.]+)".*/\1/p')
    [[ -n "$value" ]] || value=$(printf '%s\n' "$line" | sed -nE "s/.*'([A-Za-z0-9.]+)'.*/\1/p")
    [[ -n "$value" ]] || value=$(printf '%s\n' "$line" | sed -nE 's/.*=[[:space:]]*([A-Za-z0-9.]+).*/\1/p')
    if version_ok "$value"; then
      printf '%s' "$value"
      return 0
    fi
  done
  return 1
}


load_site_pins() {
  local dir="$1" file line tool value
  local -A seen_here=()
  declare -gA SITE_PINS=()
  for file in "$dir/mise.toml" "$dir/.mise.toml"; do
    [[ -f "$file" ]] || continue
    for tool in "${!seen_here[@]}"; do
      unset "seen_here[$tool]"
    done
    while IFS= read -r line || [[ -n "$line" ]]; do
      [[ "$line" =~ ^[[:space:]]*([A-Za-z0-9]+)[[:space:]]*= ]] || continue
      tool=${BASH_REMATCH[1]}
      [[ -z "${seen_here[$tool]+x}" ]] || continue
      seen_here["$tool"]=1
      [[ -z "${SITE_PINS[$tool]+x}" ]] || continue
      value=""
      if [[ "$line" =~ \"([A-Za-z0-9.]+)\" ]]; then
        value=${BASH_REMATCH[1]}
      elif [[ "$line" =~ \'([A-Za-z0-9.]+)\' ]]; then
        value=${BASH_REMATCH[1]}
      elif [[ "$line" =~ =[[:space:]]*([A-Za-z0-9.]+) ]]; then
        value=${BASH_REMATCH[1]}
      fi
      version_ok "$value" || continue
      SITE_PINS["$tool"]=$value
    done < "$file"
  done
}


# A concrete version such as 18.20.0 or v18.20.0. Words such as lts are ignored.
read_plain_version_file() {
  local file="$1" line
  PLAIN_VERSION=""
  [[ -f "$file" && ! -L "$file" ]] || return 0
  IFS= read -r line < "$file" || true
  line=${line//$'\r'/}
  line=${line#"${line%%[![:space:]]*}"}
  [[ -z "$line" || "$line" == \#* ]] && return 0
  line=${line#v}
  line=${line#V}
  line=${line%%[[:space:]]*}
  [[ "$line" =~ ^[0-9]+(\.[0-9]+){0,3}$ ]] || return 0
  PLAIN_VERSION=$line
  printf '%s' "$line"
}


tool_version_name() {
  local name
  name=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
  case "$name" in
    nodejs|node) printf '%s\n' node ;;
    php) printf '%s\n' php ;;
    golang|go) printf '%s\n' go ;;
    rust) printf '%s\n' rust ;;
    *) return 1 ;;
  esac
}


read_tool_versions() {
  local file="$1" want="$2" line name rest ver mapped count=0
  TOOL_VERSION=""
  [[ -f "$file" && ! -L "$file" ]] || return 0
  while IFS= read -r line || [[ -n "$line" ]]; do
    count=$((count + 1))
    (( count > 80 )) && break
    line=${line//$'\r'/}
    line=${line#"${line%%[![:space:]]*}"}
    [[ -z "$line" || "$line" == \#* ]] && continue
    name=${line%%[[:space:]]*}
    rest=${line#"$name"}
    rest=${rest#"${rest%%[![:space:]]*}"}
    ver=${rest%%[[:space:]]*}
    ver=${ver#v}
    ver=${ver#V}
    mapped=$(tool_version_name "$name" || true)
    [[ "$mapped" == "$want" ]] || continue
    [[ "$ver" =~ ^[0-9]+(\.[0-9]+){0,3}$ ]] || continue
    TOOL_VERSION=$ver
    printf '%s' "$ver"
    return 0
  done < "$file"
}


start_tool_for() {
  local dir="$1" kind=""
  START_TOOL=""
  if (($# >= 2)); then
    kind="$2"
  else
    dev_kind "$dir" >/dev/null || true
    kind=${DEV_KIND:-}
  fi
  case "$kind" in
    ts) START_TOOL=node; printf '%s\n' node; return 0 ;;
    go|gonative) START_TOOL=go; printf '%s\n' go; return 0 ;;
    rust|rustnative) START_TOOL=rust; printf '%s\n' rust; return 0 ;;
  esac
  if site_public "$dir" >/dev/null; then
    START_TOOL=php
    printf '%s\n' php
    return 0
  fi
  read_site_lang "$dir"
  START_TOOL=${SITE_LANG:-php}
}


# tool, version, file. Node reads .nvmrc, then .node-version, then .tool-versions.
read_runtime_ask() {
  local dir="$1" tool="" ver=""
  ASK_LINE=""
  if (($# >= 2)); then
    tool="$2"
  else
    start_tool_for "$dir" >/dev/null || true
    tool=${START_TOOL:-}
  fi
  token_ok "$tool" || return 0
  if [[ "$tool" == "node" ]]; then
    read_plain_version_file "$dir/.nvmrc" >/dev/null || true
    ver=${PLAIN_VERSION:-}
    if [[ -n "$ver" ]]; then
      ASK_LINE="${tool}"$'\t'"${ver}"$'\t'"nvmrc"
      printf '%s\n' "$ASK_LINE"
      return 0
    fi
    read_plain_version_file "$dir/.node-version" >/dev/null || true
    ver=${PLAIN_VERSION:-}
    if [[ -n "$ver" ]]; then
      ASK_LINE="${tool}"$'\t'"${ver}"$'\t'"node-version"
      printf '%s\n' "$ASK_LINE"
      return 0
    fi
  fi
  read_tool_versions "$dir/.tool-versions" "$tool" >/dev/null || true
  ver=${TOOL_VERSION:-}
  if [[ -n "$ver" ]]; then
    ASK_LINE="${tool}"$'\t'"${ver}"$'\t'"tool-versions"
    printf '%s\n' "$ASK_LINE"
  fi
}


load_mise_ls() {
  local mise="" raw=""
  [[ "${MISE_LS_LOADED:-0}" == 1 ]] && return 0
  MISE_LS_LOADED=1
  MISE_LS_JSON='{}'
  mise=$(mise_bin || true)
  [[ -n "$mise" ]] || return 0
  raw=$("$mise" ls --json 2>/dev/null || true)
  if jq -e 'type == "object"' >/dev/null 2>&1 <<<"$raw"; then
    MISE_LS_JSON=$raw
  fi
}


version_satisfies() {
  local want="$1" have="$2"
  [[ "$want" =~ ^[0-9]+(\.[0-9]+){0,3}$ ]] || return 1
  [[ "$have" =~ ^[0-9]+(\.[0-9]+){0,3}$ ]] || return 1
  [[ "$have" == "$want" || "$have" == "$want".* ]]
}


load_mise_version_index() {
  local tool ver
  [[ "${MISE_VERSION_INDEX_READY:-0}" == 1 ]] && return 0
  declare -gA MISE_VERSION_INDEX=()
  MISE_VERSION_INDEX_READY=1
  load_mise_ls
  local json="${MISE_LS_JSON:-}"
  [[ -n "$json" ]] || json='{}'
  while IFS=$'\t' read -r tool ver || [[ -n "${tool:-}" ]]; do
    [[ "$ver" =~ ^[0-9]+(\.[0-9]+){0,3}$ ]] || continue
    MISE_VERSION_INDEX["$tool"]+="$ver"$'\n'
  done < <(jq -r '
    to_entries[]
    | .key as $tool
    | (.value // [])[]?
    | select(.installed == true)
    | [$tool, (.version // "")]
    | @tsv
  ' <<<"$json")
}


runtime_installed() {
  local tool="$1" want="$2" have="" bin_name="$1" listed=""
  load_mise_version_index
  case "$tool" in
    php|node|go|rust) ;;
    *) return 1 ;;
  esac
  [[ "$tool" == rust ]] && bin_name=rustc
  system_version "$bin_name" >/dev/null
  have=${SYSTEM_VERSION_CACHE[$bin_name]:-}
  version_satisfies "$want" "$have" && return 0
  listed=${MISE_VERSION_INDEX[$tool]:-}
  while IFS= read -r have || [[ -n "${have:-}" ]]; do
    [[ -n "$have" ]] || continue
    version_satisfies "$want" "$have" && return 0
  done <<< "$listed"
  return 1
}


runtime_block_sentence() {
  local tool="$1" ver="$2" label=""
  [[ "$ver" =~ ^[0-9]+(\.[0-9]+){0,3}$ ]] || return 1
  case "$tool" in
    php) label="PHP" ;;
    node) label="Node.js" ;;
    go) label="Go" ;;
    rust) label="Rust" ;;
    *) return 1 ;;
  esac
  printf '%s %s is not installed.' "$label" "$ver"
}


block_missing_runtime() {
  local dir="$1" tool="" ver="" pin="" line="" sentence=""
  tool=$(start_tool_for "$dir" || true)
  token_ok "$tool" || return 0
  load_site_pins "$dir"
  pin=${SITE_PINS[$tool]:-}
  if [[ -n "$pin" ]] && ! runtime_installed "$tool" "$pin"; then
    sentence=$(runtime_block_sentence "$tool" "$pin" || true)
    if [[ -n "$sentence" ]]; then
      die "$sentence"
    fi
  fi
  line=$(read_runtime_ask "$dir" || true)
  if [[ -z "$line" ]]; then
    return 0
  fi
  IFS=$'\t' read -r tool ver _ <<<"$line"
  if runtime_installed "$tool" "$ver"; then
    return 0
  fi
  sentence=$(runtime_block_sentence "$tool" "$ver" || true)
  if [[ -n "$sentence" ]]; then
    die "$sentence"
  fi
  return 0
}


constraint_ok() {
  local re='^[0-9.^| >=<~*xX-]{1,40}$'
  [[ "$1" =~ $re ]]
}


package_ok() {
  [[ "$1" =~ ^[a-z0-9][a-z0-9._-]*/[a-z0-9][a-z0-9._-]*$ && "$1" != *..* ]]
}


setup_scan() {
  local dir="$1" pkg="" build="" build_present=""
  if (($# >= 2)); then build_present="$2"; fi
  setup_composer=""
  setup_package=""
  setup_missing=0
  setup_npm=""
  setup_build=""
  path_ok "$dir" || return 0
  if [[ -f "$dir/composer.json" && ! -L "$dir/composer.json" ]]; then
    if [[ ! -f "$dir/vendor/autoload.php" || -L "$dir/vendor/autoload.php" ]]; then
      setup_composer="composer install"
    elif [[ -f "$dir/composer.lock" && ! -L "$dir/composer.lock" ]]; then
      if ! jq -e '.packages | type == "array"' "$dir/composer.lock" >/dev/null 2>&1; then
        setup_composer="composer install"
      else
        while IFS= read -r pkg; do
          [[ -n "$pkg" ]] || continue
          if package_ok "$pkg" && [[ -d "$dir/vendor/$pkg" && ! -L "$dir/vendor/$pkg" ]]; then
            continue
          fi
          setup_missing=$((setup_missing + 1))
          if [[ -z "$setup_package" ]] && package_ok "$pkg"; then
            setup_package="$pkg"
          fi
          (( setup_missing >= 500 )) && break
        done < <(jq -r '.packages[]? | .name | strings' "$dir/composer.lock" 2>/dev/null || true)
        if (( setup_missing > 0 )); then
          setup_composer="composer install"
        fi
      fi
    fi
  fi
  if [[ -f "$dir/package.json" && ! -L "$dir/package.json" ]]; then
    if [[ ! -d "$dir/node_modules" || -L "$dir/node_modules" ]]; then
      setup_npm="npm install"
    fi
    if (($# < 2)); then
      build=$(jq -r 'if ((.scripts.build // null) | type) == "string" and .scripts.build != "" then .scripts.build else empty end' "$dir/package.json" 2>/dev/null || true)
      [[ -n "$build" ]] && build_present=true
    fi
    if [[ "$build_present" == true && -f "$dir/public/index.php" && ! -L "$dir/public/index.php" ]]; then
      if { [[ ! -f "$dir/public/build/manifest.json" ]] || [[ -L "$dir/public/build/manifest.json" ]]; } \
        && { [[ ! -f "$dir/public/hot" ]] || [[ -L "$dir/public/hot" ]]; }; then
        setup_build="npm run build"
      fi
    fi
  fi
}


env_value() {
  local file="$1" key="$2" line value size
  [[ -f "$file" && ! -L "$file" ]] || return 1
  size=$(stat -c '%s' "$file" 2>/dev/null || true)
  [[ "$size" =~ ^[0-9]+$ ]] && (( size <= 262144 )) || return 1
  while IFS= read -r line || [[ -n "$line" ]]; do
    (( ${#line} <= 4096 )) || continue
    line=${line%$'\r'}
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    [[ "$line" =~ ^[[:space:]]*${key}[[:space:]]*= ]] || continue
    value=${line#*=}
    value=${value#"${value%%[![:space:]]*}"}
    value=${value%"${value##*[![:space:]]}"}
    if [[ ${#value} -ge 2 && ( "$value" == \"*\" || "$value" == \'*\' ) ]]; then
      value=${value:1:${#value}-2}
    fi
    [[ "$value" != *$'\n'* && "$value" != *$'\r'* ]] || return 1
    printf '%s' "$value"
    return 0
  done < "$file"
  return 1
}


database_scan() {
  local dir="$1" lang="$2" file url connection host port scheme authority hostport
  setup_db_configured=false
  setup_db_driver=""
  setup_db_local=false
  setup_db_port=0
  setup_db_port_open=false
  file="$dir/.env"
  url=$(env_value "$file" DATABASE_URL || true)
  connection=$(env_value "$file" DB_CONNECTION || true)
  if [[ "$url" =~ ^([A-Za-z][A-Za-z0-9+.-]*): ]]; then
    scheme=${BASH_REMATCH[1],,}
    case "$scheme" in
      postgres|postgresql|pgsql) setup_db_driver=postgresql; setup_db_port=5432 ;;
      mysql) setup_db_driver=mysql; setup_db_port=3306 ;;
      mariadb) setup_db_driver=mariadb; setup_db_port=3306 ;;
      sqlite) setup_db_driver=sqlite ;;
      *) ;;
    esac
    if [[ -n "$setup_db_driver" ]]; then
      setup_db_configured=true
      if [[ "$setup_db_driver" == sqlite ]]; then
        setup_db_local=true
        return 0
      fi
      if [[ "$url" == *://* ]]; then
        authority=${url#*://}
        authority=${authority%%/*}
        authority=${authority##*@}
        hostport=${authority%%\?*}
        if [[ "$hostport" == \[*\]* ]]; then
          host=${hostport#\[}
          host=${host%%]*}
          if [[ "${hostport#*\]}" == :* ]]; then port=${hostport#*\]:}; else port=""; fi
        else
          host=${hostport%%:*}
          if [[ "$hostport" == *:* ]]; then port=${hostport##*:}; else port=""; fi
        fi
        case "$host" in
          127.0.0.1|localhost|::1) setup_db_local=true ;;
          *) setup_db_local=false ;;
        esac
        if [[ "$port" =~ ^[0-9]+$ ]] && (( 10#$port >= 1 && 10#$port <= 65535 )); then
          setup_db_port=$((10#$port))
        fi
      fi
    fi
  fi
  if [[ "$setup_db_configured" != true && -n "$connection" ]]; then
    connection=${connection,,}
    case "$connection" in
      postgres|postgresql|pgsql) setup_db_driver=postgresql; setup_db_port=5432 ;;
      mysql) setup_db_driver=mysql; setup_db_port=3306 ;;
      mariadb) setup_db_driver=mariadb; setup_db_port=3306 ;;
      sqlite) setup_db_driver=sqlite ;;
      *) return 0 ;;
    esac
    setup_db_configured=true
    if [[ "$setup_db_driver" == sqlite ]]; then
      setup_db_local=true
      return 0
    fi
    host=$(env_value "$file" DB_HOST || true)
    [[ -n "$host" ]] || host=127.0.0.1
    case "$host" in
      127.0.0.1|localhost|::1) setup_db_local=true ;;
      *) setup_db_local=false ;;
    esac
    port=$(env_value "$file" DB_PORT || true)
    if [[ "$port" =~ ^[0-9]+$ ]] && (( 10#$port >= 1 && 10#$port <= 65535 )); then
      setup_db_port=$((10#$port))
    fi
  fi
  if [[ "$setup_db_configured" != true && ( "$lang" == go || "$lang" == rust ) ]]; then
    # These first-party scaffolds default to local PostgreSQL. If their .env
    # file is missing or uses an unrecognized expression, ask the user to check it.
    return 0
  fi
  if [[ "$setup_db_local" == true && "$setup_db_port" -gt 0 ]]; then
    if declare -F service_port_open >/dev/null; then
      service_port_open "$setup_db_port" && setup_db_port_open=true
    elif declare -F loopback_port_open >/dev/null; then
      loopback_port_open "$setup_db_port" && setup_db_port_open=true
    fi
  fi
  return 0
}


alias_file() {
  local state
  state=$(state_path || true)
  [[ -n "$state" ]] || return 1
  printf '%s\n' "$state/aliases"
}


read_aliases() {
  local file name alias count=0
  file=$(alias_file || true)
  [[ -n "$file" && -f "$file" && ! -L "$file" ]] || return 0
  while IFS=$'\t' read -r name alias || [[ -n "${name:-}" ]]; do
    name_ok "$name" || continue
    name_ok "$alias" || continue
    [[ "$name" != "$alias" ]] || continue
    printf '%s\t%s\n' "$name" "$alias"
    count=$((count + 1))
    (( count >= 40 )) && break
  done < "$file"
}


write_alias_rows() {
  local state file
  state=$(ensure_state) || return 1
  file="$state/aliases"
  cat > "$file.tmp.$$"
  mv "$file.tmp.$$" "$file"
}


holder_dir() {
  local want="$1" name dir holds
  name_ok "$want" || return 1
  while IFS=$'\t' read -r name dir _ _ _ holds _; do
    [[ "$holds" == "1" && "$name" == "$want" ]] || continue
    path_ok "$dir" || return 1
    printf '%s\n' "$dir"
    return 0
  done < <(scan_site_rows)
  return 1
}


load_catalog_tools() {
  local row tool
  [[ "$CATALOG_TOOLS_READY" == 1 ]] && return 0
  CATALOG_TOOL_IDS=()
  while IFS= read -r row; do
    tool=${row%%|*}
    token_ok "$tool" || continue
    case "$tool" in
      vue|react) continue ;;
    esac
    CATALOG_TOOL_IDS+=("$tool")
  done < <(catalog_rows)
  CATALOG_TOOLS_READY=1
}


load_alias_index() {
  local a_site a_name held
  [[ "$ALIAS_INDEX_READY" == 1 ]] && return 0
  ALIAS_INDEX=()
  while IFS=$'\t' read -r a_site a_name || [[ -n "${a_site:-}" ]]; do
    name_ok "$a_site" || continue
    name_ok "$a_name" || continue
    held=""
    if [[ -n "${holder_dirs[$a_name]+x}" ]]; then
      held=${holder_dirs[$a_name]}
      path_ok "$held" || held=""
    fi
    ALIAS_INDEX["$a_site"]+="${a_name}"$'\t'"${held}"$'\n'
  done < <(read_aliases)
  ALIAS_INDEX_READY=1
}


alias_json_for() {
  local site="$1" lines="" a_name held first=1
  local re='^\[(\{"name":"[A-Za-z0-9._-]+","heldBy":"[A-Za-z0-9._+/-]*"\}(,\{"name":"[A-Za-z0-9._-]+","heldBy":"[A-Za-z0-9._+/-]*"\})*)?\]$'
  ALIAS_JSON='[]'
  name_ok "$site" || return 0
  lines=${ALIAS_INDEX[$site]:-}
  [[ -n "$lines" ]] || return 0
  ALIAS_JSON='['
  while IFS=$'\t' read -r a_name held || [[ -n "${a_name:-}" ]]; do
    [[ -n "$a_name" ]] || continue
    name_ok "$a_name" || continue
    [[ -z "$held" ]] || path_ok "$held" || continue
    [[ "$first" == 1 ]] || ALIAS_JSON+=','
    first=0
    ALIAS_JSON+="{\"name\":\"${a_name}\",\"heldBy\":\"${held}\"}"
  done <<< "$lines"
  ALIAS_JSON+=']'
  [[ "$ALIAS_JSON" =~ $re ]] || ALIAS_JSON='[]'
}


# The caller is cmd_sites. Bash functions see that function's locals, so this
# reads the loop variables directly. A field that is not in the safe charset
# falls back to jq, which escapes it.
append_site_object() {
  local tools_json='[' t_id t_ver t_from t_first=1 field
  local holds_json=false linked_json=false hidden_json=false missing_json=false
  local re_park='^[A-Za-z0-9._-]{1,32}$'
  local re_folder='^[A-Za-z0-9._-]{1,80}$'
  local re_alias='^\[(\{"name":"[A-Za-z0-9._-]+","heldBy":"[A-Za-z0-9._+/-]*"\}(,\{"name":"[A-Za-z0-9._-]+","heldBy":"[A-Za-z0-9._+/-]*"\})*)?\]$'
  local re_stack='^\[(\{"id":"[a-z]+"(,"version":"[0-9A-Za-z.^~=@+-]*","from":"(lock|ask)")?\}(,\{"id":"[a-z]+"(,"version":"[0-9A-Za-z.^~=@+-]*","from":"(lock|ask)")?\})*)?\]$'
  name_ok "$name" || return 1
  name_ok "$select_key" || return 1
  [[ -z "$held_by" ]] || path_ok "$held_by" || return 1
  [[ -z "$park_name" || "$park_name" =~ $re_park ]] || return 1
  [[ -z "$folder" || "$folder" =~ $re_folder ]] || return 1
  [[ -z "$show_path" ]] || path_ok "$show_path" || return 1
  [[ -z "$php_wants" ]] || constraint_ok "$php_wants" || return 1
  [[ -z "$node_wants" ]] || constraint_ok "$node_wants" || return 1
  [[ -z "$php_serving" ]] || version_ok "$php_serving" || return 1
  [[ -z "$nvmrc" || "$nvmrc" =~ ^[0-9]+(\.[0-9]+){0,3}$ ]] || return 1
  [[ -z "$ask_tool" ]] || token_ok "$ask_tool" || return 1
  [[ -z "$ask_ver" || "$ask_ver" =~ ^[0-9]+(\.[0-9]+){0,3}$ ]] || return 1
  case "$ask_file" in
    ""|nvmrc|node-version|tool-versions|pin) ;;
    *) return 1 ;;
  esac
  case "$lang" in
    php|node|go|rust) ;;
    *) return 1 ;;
  esac
  [[ -z "$rust_wants" ]] || version_ok "$rust_wants" || return 1
  case "$setup_composer" in
    ""|"composer install") ;;
    *) return 1 ;;
  esac
  [[ -z "$setup_package" ]] || package_ok "$setup_package" || return 1
  case "$setup_npm" in
    ""|"npm install") ;;
    *) return 1 ;;
  esac
  case "$setup_build" in
    ""|"npm run build") ;;
    *) return 1 ;;
  esac
  case "$setup_db_driver" in
    ""|postgresql|mysql|mariadb|sqlite) ;;
    *) return 1 ;;
  esac
  case "$dev_kind_id" in
    ""|ts|go|gonative|rust|rustnative) ;;
    *) return 1 ;;
  esac
  case "$ask_installed" in true|false) ;; *) return 1 ;; esac
  case "$setup_db_configured" in true|false) ;; *) return 1 ;; esac
  case "$setup_db_local" in true|false) ;; *) return 1 ;; esac
  case "$setup_db_port_open" in true|false) ;; *) return 1 ;; esac
  case "$favorite" in true|false) ;; *) return 1 ;; esac
  case "$has_artisan" in true|false) ;; *) return 1 ;; esac
  case "$has_front" in true|false) ;; *) return 1 ;; esac
  case "$has_dev" in true|false) ;; *) return 1 ;; esac
  case "$dev_owned" in true|false) ;; *) return 1 ;; esac
  case "$dev_wildcard" in true|false) ;; *) return 1 ;; esac
  [[ "$setup_missing" =~ ^[0-9]+$ ]] || return 1
  [[ "$setup_db_port" =~ ^[0-9]+$ ]] || return 1
  [[ "$dev_port" =~ ^[0-9]+$ ]] || return 1
  [[ "$serve_port" =~ ^[0-9]+$ ]] || return 1
  [[ "$alias_json" =~ $re_alias ]] || return 1
  [[ "$stack_json" =~ $re_stack ]] || return 1
  for field in "$name" "$select_key" "$held_by" "$park_name" "$folder" "$show_path" "$php_wants" "$node_wants" "$php_serving" "$nvmrc" "$ask_tool" "$ask_ver" "$ask_file" "$lang" "$rust_wants" "$setup_composer" "$setup_package" "$setup_npm" "$setup_build" "$setup_db_driver" "$dev_kind_id"; do
    [[ "$field" != *$'\n'* && "$field" != *\"* && "$field" != *\\* && "$field" != *$'\t'* ]] || return 1
  done
  while IFS=$'\t' read -r t_id t_ver t_from || [[ -n "${t_id:-}" ]]; do
    [[ -n "$t_id" ]] || continue
    token_ok "$t_id" || return 1
    [[ -z "$t_ver" ]] || version_ok "$t_ver" || return 1
    case "$t_from" in
      project|global|system|none) ;;
      *) return 1 ;;
    esac
    [[ "$t_first" == 1 ]] || tools_json+=','
    t_first=0
    tools_json+="{\"id\":\"${t_id}\",\"version\":\"${t_ver}\",\"from\":\"${t_from}\"}"
  done <<< "$tool_lines"
  if [[ "$t_first" == 1 ]]; then
    tools_json='[]'
  else
    tools_json+=']'
  fi
  [[ "$holds" == "1" ]] && holds_json=true
  [[ "$linked" == "1" ]] && linked_json=true
  [[ "$hidden" == "1" ]] && hidden_json=true
  [[ "$missing" == "1" ]] && missing_json=true
  obj="{\"name\":\"${name}\",\"select\":\"${select_key}\",\"holds\":${holds_json},\"heldBy\":\"${held_by}\",\"aliases\":${alias_json},\"park\":\"${park_name}\",\"phpWants\":\"${php_wants}\",\"nodeWants\":\"${node_wants}\",\"phpServing\":\"${php_serving}\",\"nvmrc\":\"${nvmrc}\",\"askTool\":\"${ask_tool}\",\"askVersion\":\"${ask_ver}\",\"askFile\":\"${ask_file}\",\"askInstalled\":${ask_installed},\"lang\":\"${lang}\",\"rustWants\":\"${rust_wants}\",\"stack\":${stack_json},\"setupComposer\":\"${setup_composer}\",\"setupPackage\":\"${setup_package}\",\"setupMissing\":${setup_missing},\"setupNpm\":\"${setup_npm}\",\"setupBuild\":\"${setup_build}\",\"dbDriver\":\"${setup_db_driver}\",\"dbConfigured\":${setup_db_configured},\"dbLocal\":${setup_db_local},\"dbPort\":${setup_db_port},\"dbPortOpen\":${setup_db_port_open},\"tools\":${tools_json},\"favorite\":${favorite},\"hasArtisan\":${has_artisan},\"hasFront\":${has_front},\"hasDev\":${has_dev},\"devPort\":${dev_port},\"devOwned\":${dev_owned},\"devKind\":\"${dev_kind_id}\",\"devWildcard\":${dev_wildcard},\"port\":${serve_port},\"path\":\"${show_path}\",\"folder\":\"${folder}\",\"linked\":${linked_json},\"hidden\":${hidden_json},\"missing\":${missing_json}}"
}


json_aliases_for() {
  local site="$1" lines="" a_site a_name held
  name_ok "$site" || { printf '%s' '[]'; return 0; }
  while IFS=$'\t' read -r a_site a_name || [[ -n "${a_site:-}" ]]; do
    [[ "$a_site" == "$site" ]] || continue
    held=""
    if [[ -n "${holder_dirs[$a_name]+x}" ]]; then
      held=${holder_dirs[$a_name]}
    fi
    lines+="${a_name}"$'\t'"${held}"$'\n'
  done < <(read_aliases)
  if [[ -z "$lines" ]]; then
    printf '%s' '[]'
    return 0
  fi
  printf '%s' "$lines" | jq -Rsc '
    split("\n")
    | map(select(length > 0) | split("\t") | {name: .[0], heldBy: (.[1] // "")})
  '
}


cmd_sites() {
  [[ $# -eq 0 ]] || die "sites takes no arguments"
  local root root_real dir name mise="" current_out line tool version pin from site_rows=""
  local php_wants="" node_wants="" php_serving="" nvmrc="" obj count=0 package_file=""
  local setup_composer="" setup_package="" setup_missing=0 setup_npm="" setup_build="" package_build="false"
  local setup_db_driver="" setup_db_configured=false setup_db_local=false setup_db_port=0 setup_db_port_open=false
  local state fav_name park_name serve_port favorite has_artisan has_front has_dev dev_port dev_owned fav_count=0
  local dev_kind_id="" dev_wildcard=false
  local dir linked missing hidden holds holder folder="" show_path="" lang="php" rust_wants="" stack_json="[]" heard=""
  local sys_php="" sys_node="" sys_go="" sys_rust="" global_current="" tool_lines="" ckey="" ctool="" cver=""
  local select_key="" held_by="" alias_json="[]" select_n=2 row_name row_dir row_holds
  local ask_tool="" ask_ver="" ask_file="" ask_line="" start_tool="" ask_pin=""
  local ask_installed=true
  local -a objects=()
  local -A favs=()
  local -A current_ver=()
  local -A holder_names=()
  local -A holder_dirs=()
  local -A used_select=()
  mise=$(mise_bin)
  cache_park_roots
  state_path >/dev/null || true
  state=${STATE_PATH_VALUE:-}
  site_rows=$(scan_site_rows)
  cache_package_metadata_for_projects "$site_rows"
  cache_project_stacks "$site_rows"
  load_park_label_map
  load_catalog_tools
  if [[ -n "$state" && -f "$state/favorites" ]]; then
    while IFS= read -r fav_name || [[ -n "$fav_name" ]]; do
      name_ok "$fav_name" || continue
      favs["$fav_name"]=1
      fav_count=$((fav_count + 1))
      (( fav_count >= 40 )) && break
    done < <(head -n 40 "$state/favorites")
  fi
  # Built in this shell so $(serving_port) inherits the map instead of scanning once per app.
  build_port_map "$site_rows" || true
  system_version php >/dev/null || true
  sys_php=${SYSTEM_VERSION_CACHE[php]:-}
  system_version node >/dev/null || true
  sys_node=${SYSTEM_VERSION_CACHE[node]:-}
  system_version go >/dev/null || true
  sys_go=${SYSTEM_VERSION_CACHE[go]:-}
  system_version rustc >/dev/null || true
  sys_rust=${SYSTEM_VERSION_CACHE[rustc]:-}
  if [[ -n "$mise" ]]; then
    global_current=$("$mise" current 2>/dev/null || true)
  fi
  while IFS=$'\t' read -r row_name row_dir _ _ _ row_holds _; do
    [[ "$row_holds" == "1" ]] || continue
    name_ok "$row_name" || continue
    holder_names["$row_name"]=1
    if path_ok "$row_dir"; then
      holder_dirs["$row_name"]=$row_dir
    fi
  done <<< "$site_rows"
  load_alias_index
  while IFS=$'\t' read -r name dir linked missing hidden holds holder; do
    (( count >= 40 )) && break
    name_ok "$name" || continue
    select_key=$name
    held_by=""
    if [[ "$holds" != "1" ]]; then
      select_n=2
      select_key=""
      while (( select_n <= 40 )); do
        select_key="${name}--held-${select_n}"
        if name_ok "$select_key" && [[ -z "${holder_names[$select_key]+x}" && -z "${used_select[$select_key]+x}" ]]; then
          break
        fi
        select_key=""
        select_n=$((select_n + 1))
      done
      [[ -n "$select_key" ]] || continue
      held_by=$holder
      path_ok "$held_by" || held_by=""
    fi
    used_select["$select_key"]=1
    alias_json="[]"
    if [[ "$holds" == "1" ]]; then
      alias_json_for "$name"
      alias_json=${ALIAS_JSON:-[]}
      [[ "$alias_json" == \[*\] ]] || alias_json="[]"
    fi
    php_wants=""
    node_wants=""
    nvmrc=""
    ask_tool=""
    ask_ver=""
    ask_file=""
    ask_installed=true
    lang="php"
    rust_wants=""
    stack_json="[]"
    setup_composer=""
    setup_package=""
    setup_missing=0
    setup_npm=""
    setup_build=""
    setup_db_driver=""
    setup_db_configured=false
    setup_db_local=false
    setup_db_port=0
    setup_db_port_open=false
    php_wants=""
    node_wants=""
    package_build=false
    has_artisan=false
    has_front=false
    has_dev=false
    dev_port=0
    dev_owned=false
    dev_kind_id=""
    dev_wildcard=false
    park_name=""
    folder=""
    show_path=""
    if [[ "$missing" == "0" && -n "$dir" ]]; then
      package_file="$dir/package.json"
      read_stack "$dir" || true
      package_build=${YARD_PACKAGE_BUILD_CACHE[$package_file]:-false}
      node_wants=${YARD_PACKAGE_NODE_CACHE[$package_file]:-}
      constraint_ok "$node_wants" || node_wants=""
      setup_scan "$dir" "$package_build"
      php_wants=""
      if [[ "${YARD_PHP_SEEN[$dir]:-}" == 1 ]]; then
        php_wants=${YARD_PHP_WANTS[$dir]:-}
      elif [[ -f "$dir/composer.json" ]]; then
        php_wants=$(jq -r '.require.php // empty' "$dir/composer.json" 2>/dev/null || true)
      fi
      if [[ -z "$php_wants" && -L "$dir/composer.json" ]]; then
        php_wants=$(jq -r '.require.php // empty' "$dir/composer.json" 2>/dev/null || true)
      fi
      constraint_ok "$php_wants" || php_wants=""
      read_plain_version_file "$dir/.nvmrc" >/dev/null || true
      nvmrc=${PLAIN_VERSION:-}
      read_site_lang "$dir" >/dev/null || true
      lang=${SITE_LANG:-php}
      case "$lang" in
        php|node|go|rust) ;;
        *) lang="php" ;;
      esac
      dev_kind "$dir" >/dev/null || true
      dev_kind_id=${DEV_KIND:-}
      database_scan "$dir" "$lang"
      read_rust_wants "$dir" >/dev/null || true
      rust_wants=${RUST_WANTS:-}
      version_ok "$rust_wants" || rust_wants=""
      stack_json=${SITE_STACK_JSON:-[]}
      [[ "$stack_json" == \[*\] ]] || stack_json="[]"
      load_site_pins "$dir"
      current_out=""
      if [[ -n "$mise" ]]; then
        if [[ -f "$dir/mise.toml" || -f "$dir/.mise.toml" ]]; then
          current_out=$("$mise" --cd "$dir" current 2>/dev/null || true)
        else
          current_out=$global_current
        fi
      fi
      for ckey in "${!current_ver[@]}"; do
        unset "current_ver[$ckey]"
      done
      while read -r ctool cver _; do
        [[ -n "$ctool" ]] || continue
        version_ok "$cver" || continue
        current_ver["$ctool"]=$cver
      done <<< "$current_out"
      tool_lines=""
      for tool in "${CATALOG_TOOL_IDS[@]}"; do
        token_ok "$tool" || continue
        pin=""
        if [[ -n "${SITE_PINS[$tool]+x}" ]]; then
          pin=${SITE_PINS[$tool]}
        fi
        version=""
        from="none"
        if [[ -n "$pin" ]]; then
          version=$pin
          from="project"
        else
          version=${current_ver[$tool]:-}
          version_ok "$version" || version=""
          if [[ -n "$version" ]]; then
            from="global"
          else
            case "$tool" in
              php) version=$sys_php ;;
              node) version=$sys_node ;;
              go) version=$sys_go ;;
              rust) version=$sys_rust ;;
            esac
            if [[ -n "$version" ]]; then
              from="system"
            else
              version=""
              from="none"
            fi
          fi
        fi
        [[ "$version" != *$'\t'* && "$version" != *$'\n'* ]] || version=""
        tool_lines+="${tool}"$'\t'"${version}"$'\t'"${from}"$'\n'
      done
      start_tool_for "$dir" "$dev_kind_id" >/dev/null || true
      start_tool=${START_TOOL:-}
      if token_ok "$start_tool"; then
        ask_pin=${SITE_PINS[$start_tool]:-}
        if [[ -n "$ask_pin" ]] && ! runtime_installed "$start_tool" "$ask_pin"; then
          if runtime_block_sentence "$start_tool" "$ask_pin" >/dev/null; then
            ask_tool=$start_tool
            ask_ver=$ask_pin
            ask_file="pin"
            ask_installed=false
          fi
        fi
      fi
      if [[ -z "$ask_file" ]]; then
        read_runtime_ask "$dir" "$start_tool" >/dev/null || true
        ask_line=${ASK_LINE:-}
        if [[ -n "$ask_line" ]]; then
          IFS=$'\t' read -r ask_tool ask_ver ask_file <<<"$ask_line"
          if runtime_installed "$ask_tool" "$ask_ver"; then
            ask_installed=true
          else
            ask_installed=false
          fi
        fi
      fi
      case "$ask_file" in
        nvmrc|node-version|tool-versions|pin) ;;
        *) ask_file="" ;;
      esac
      if [[ ! "$ask_ver" =~ ^[0-9]+(\.[0-9]+){0,3}$ ]] || ! token_ok "$ask_tool" || [[ -z "$ask_file" ]]; then
        ask_tool=""
        ask_ver=""
        ask_file=""
        ask_installed=true
      fi
      park_label "$dir" >/dev/null || true
      park_name=${PARK_LABEL:-}
      if [[ "$linked" == "1" ]]; then
        if [[ -n "$park_name" ]]; then
          folder=${dir##*/}
          [[ "$folder" =~ ^[A-Za-z0-9._-]{1,80}$ ]] || folder=""
        else
          show_path="$dir"
        fi
      else
        [[ -n "$park_name" ]] || park_name="park"
      fi
    fi
    favorite=false
    [[ -n "${favs[$name]+x}" ]] && favorite=true
    if [[ "$missing" == "0" && -n "$dir" ]]; then
      [[ -f "$dir/artisan" ]] && has_artisan=true
      if [[ -d "$dir/public" && ! -L "$dir/public" && -f "$dir/public/index.php" && ! -L "$dir/public/index.php" ]]; then
        site_public "$dir" >/dev/null && has_front=true
      fi
      if [[ -n "$dev_kind_id" ]]; then
        has_dev=true
        rust_listen_port "$dir" >/dev/null || true
        heard=${RUST_PORT:-}
        if port_number_ok "$heard"; then
          dev_port=$heard
        fi
        if dev_owned "$name" "$dir" "$dev_kind_id"; then
          dev_owned=true
        fi
        if rust_listen_wildcard "$dir"; then
          dev_wildcard=true
        fi
      fi
    fi
    serve_port=0
    php_serving=""
    if [[ "$holds" == "1" ]]; then
      if [[ "${PORT_MAP_READY:-0}" != 1 || "${PORT_ASSIGNED[$name]:-}" =~ ^81[0-9][0-9]$ ]]; then
        serving_port "$name" >/dev/null || true
        serve_port=${SERVING_PORT:-0}
        [[ "$serve_port" =~ ^[0-9]+$ ]] || serve_port=0
        serving_php "$name" >/dev/null || true
        php_serving=${SERVING_PHP:-}
        version_ok "$php_serving" || php_serving=""
      fi
    else
      dev_owned=false
    fi
    if ! append_site_object; then
      obj=$(jq -cn \
        --arg name "$name" \
        --arg park "$park_name" \
        --arg phpWants "$php_wants" \
        --arg nodeWants "$node_wants" \
        --arg phpServing "$php_serving" \
        --arg nvmrc "$nvmrc" \
        --arg askTool "$ask_tool" \
        --arg askVersion "$ask_ver" \
        --arg askFile "$ask_file" \
        --argjson askInstalled "$([[ $ask_installed == true ]] && echo true || echo false)" \
        --arg lang "$lang" \
        --arg rustWants "$rust_wants" \
        --argjson stack "$stack_json" \
        --arg setupComposer "$setup_composer" \
        --arg setupPackage "$setup_package" \
        --argjson setupMissing "$setup_missing" \
        --arg setupNpm "$setup_npm" \
         --arg setupBuild "$setup_build" \
         --arg dbDriver "$setup_db_driver" \
         --argjson dbConfigured "$([[ $setup_db_configured == true ]] && echo true || echo false)" \
         --argjson dbLocal "$([[ $setup_db_local == true ]] && echo true || echo false)" \
         --argjson dbPort "$setup_db_port" \
         --argjson dbPortOpen "$([[ $setup_db_port_open == true ]] && echo true || echo false)" \
        --arg toolsRaw "$tool_lines" \
        --argjson favorite "$([[ $favorite == true ]] && echo true || echo false)" \
        --argjson hasArtisan "$([[ $has_artisan == true ]] && echo true || echo false)" \
        --argjson hasFront "$([[ $has_front == true ]] && echo true || echo false)" \
        --argjson hasDev "$([[ $has_dev == true ]] && echo true || echo false)" \
        --argjson devPort "$dev_port" \
        --argjson devOwned "$([[ $dev_owned == true ]] && echo true || echo false)" \
        --arg devKind "$dev_kind_id" \
        --argjson devWildcard "$([[ $dev_wildcard == true ]] && echo true || echo false)" \
        --argjson port "$serve_port" \
        --arg path "$show_path" \
        --arg folder "$folder" \
        --argjson linked "$([[ $linked == "1" ]] && echo true || echo false)" \
        --argjson hidden "$([[ $hidden == "1" ]] && echo true || echo false)" \
        --argjson missing "$([[ $missing == "1" ]] && echo true || echo false)" \
        --arg select "$select_key" \
        --argjson holds "$([[ $holds == "1" ]] && echo true || echo false)" \
        --arg heldBy "$held_by" \
        --argjson aliases "$alias_json" \
         '{name:$name, select:$select, holds:$holds, heldBy:$heldBy, aliases:$aliases, park:$park, phpWants:$phpWants, nodeWants:$nodeWants, phpServing:$phpServing, nvmrc:$nvmrc, askTool:$askTool, askVersion:$askVersion, askFile:$askFile, askInstalled:$askInstalled, lang:$lang, rustWants:$rustWants, stack:$stack, setupComposer:$setupComposer, setupPackage:$setupPackage, setupMissing:$setupMissing, setupNpm:$setupNpm, setupBuild:$setupBuild, dbDriver:$dbDriver, dbConfigured:$dbConfigured, dbLocal:$dbLocal, dbPort:$dbPort, dbPortOpen:$dbPortOpen, tools:($toolsRaw | split("\n") | map(select(length > 0) | split("\t") | {id:.[0], version:(.[1] // ""), from:(.[2] // "none")})), favorite:$favorite, hasArtisan:$hasArtisan, hasFront:$hasFront, hasDev:$hasDev, devPort:$devPort, devOwned:$devOwned, devKind:$devKind, devWildcard:$devWildcard, port:$port, path:$path, folder:$folder, linked:$linked, hidden:$hidden, missing:$missing}')
    fi
    objects+=("$obj")
    count=$((count + 1))
  done <<< "$site_rows"

  if [[ -f /etc/yard/nginx.conf && ! -L /etc/yard/nginx.conf ]]; then
    write_front_configs "$site_rows" >/dev/null || true
  fi

  local root_count=${#YARD_PARK_ROOT_CACHE[@]}

  if (( ${#objects[@]} )); then
    printf '%s\n' "${objects[@]}" | jq -sc --argjson roots "$root_count" '{ok:true, sites:., roots:$roots}'
  else
    jq -cn --argjson roots "$root_count" '{ok:true, sites:[], roots:$roots}'
  fi
}


cmd_isolate() {
  [[ $# -eq 3 ]] || die "usage: yard isolate <project> <tool> <version>"
  local name="$1" tool="$2" version="$3" dir mise
  name_ok "$name" || die "unknown project"
  mise_tool "$tool" || die "unknown tool"
  version_ok "$version" || die "invalid version"
  explain_site "$name"
  dir=$(site_dir "$name" || true)
  [[ -n "$dir" ]] || die "unknown project"
  mise=$(mise_bin)
  [[ -n "$mise" ]] || die "mise is not installed"
  run_mise "$mise" --cd "$dir" --yes --quiet use --path "$dir" --pin "$(mise_id "$tool")@${version}"
  if [[ "$tool" == "node" ]]; then
    printf '%s\n' "$version" > "$dir/.nvmrc"
  fi
  if [[ "$tool" == "php" ]]; then
    restart_site_php "$name" "$dir"
  fi
  jq -cn --arg id "$tool" --arg version "$version" --arg site "$name" \
    '{ok:true, action:"isolate", id:$id, version:$version, site:$site}'
}


cmd_unisolate() {
  [[ $# -eq 2 ]] || die "usage: yard unisolate <project> <tool>"
  local name="$1" tool="$2" dir mise
  name_ok "$name" || die "unknown project"
  mise_tool "$tool" || die "unknown tool"
  explain_site "$name"
  dir=$(site_dir "$name" || true)
  [[ -n "$dir" ]] || die "unknown project"
  mise=$(mise_bin)
  [[ -n "$mise" ]] || die "mise is not installed"
  run_mise "$mise" --cd "$dir" --yes --quiet unuse --path "$dir" --no-prune "$(mise_id "$tool")"
  if [[ "$tool" == "php" ]]; then
    restart_site_php "$name" "$dir"
  fi
  jq -cn --arg id "$tool" --arg site "$name" '{ok:true, action:"unisolate", id:$id, site:$site}'
}


cmd_star() {
  [[ $# -eq 1 ]] || die "usage: yard star <project>"
  local name="$1" state file line tmp now="false" had=false kept_count=0 row dir missing
  local -a kept=()
  name_ok "$name" || die "unknown project"
  row=$(find_site "$name" || true)
  [[ -n "$row" ]] || die "unknown project"
  IFS=$'\t' read -r _ dir _ missing _ <<<"$row"
  [[ "$missing" == "0" && -n "$dir" ]] || die "this folder is missing."
  state=$(ensure_state) || die "could not store favorites"
  file="$state/favorites"
  if [[ -f "$file" ]] && grep -qxF -- "$name" "$file"; then
    had=true
  fi
  if [[ -f "$file" ]]; then
    while IFS= read -r line || [[ -n "$line" ]]; do
      name_ok "$line" || continue
      [[ "$line" == "$name" ]] && continue
      kept+=("$line")
      kept_count=$((kept_count + 1))
      (( kept_count >= 40 )) && break
    done < "$file"
  fi
  if [[ "$had" == false ]]; then
    kept+=("$name")
    now=true
  fi
  tmp=$(mktemp "$state/favorites.XXXXXX")
  if (( ${#kept[@]} )); then
    printf '%s\n' "${kept[@]}" > "$tmp"
  else
    : > "$tmp"
  fi
  mv "$tmp" "$file"
  jq -cn --arg site "$name" --argjson favorite "$([[ $now == true ]] && echo true || echo false)" \
    '{ok:true, action:"star", site:$site, favorite:$favorite}'
}


stop_named_site() {
  local name="$1" port state pid
  port=$(port_for "$name" || true)
  [[ "$port" =~ ^81[0-9][0-9]$ ]] || return 0
  site_running "$name" "$port" || return 0
  state=$(state_path || true)
  [[ -n "$state" && -f "$state/serve/$name.pid" ]] || return 0
  IFS= read -r pid < "$state/serve/$name.pid" || true
  pid=${pid//$'\r'/}
  stop_ours "$pid" "$port" || die "that address is already in use"
}


read_hidden_names() {
  local state name count=0
  state=$(state_path || true)
  [[ -n "$state" && -f "$state/hidden" ]] || return 0
  while IFS= read -r name || [[ -n "$name" ]]; do
    name_ok "$name" || continue
    printf '%s\n' "$name"
    count=$((count + 1))
    (( count >= 40 )) && break
  done < "$state/hidden"
}


put_hidden() {
  local name="$1" line count=0 found=0 state file
  local -a kept=()
  name_ok "$name" || die "invalid name"
  state=$(ensure_state) || die "could not store the site"
  file="$state/hidden"
  while IFS= read -r line; do
    [[ "$line" == "$name" ]] && found=1
    kept+=("$line")
    count=$((count + 1))
  done < <(read_hidden_names)
  if [[ "$found" == 0 ]]; then
    (( count >= 40 )) && die "the hidden list is full."
    kept+=("$name")
  fi
  if (( ${#kept[@]} )); then
    printf '%s\n' "${kept[@]}" > "$file.tmp.$$"
  else
    : > "$file.tmp.$$"
  fi
  mv "$file.tmp.$$" "$file"
}


drop_hidden() {
  local name="$1" line state file
  local -a kept=()
  state=$(ensure_state) || die "could not store the site"
  file="$state/hidden"
  while IFS= read -r line; do
    [[ "$line" == "$name" ]] && continue
    kept+=("$line")
  done < <(read_hidden_names)
  if (( ${#kept[@]} )); then
    printf '%s\n' "${kept[@]}" > "$file.tmp.$$"
  else
    : > "$file.tmp.$$"
  fi
  mv "$file.tmp.$$" "$file"
}


read_link_rows() {
  local state name path
  state=$(state_path || true)
  [[ -n "$state" && -f "$state/links" ]] || return 0
  while IFS=$'\t' read -r name path || [[ -n "${name:-}" ]]; do
    name_ok "$name" || continue
    path_ok "$path" || continue
    printf '%s\t%s\n' "$name" "$path"
  done < "$state/links"
}


write_link_rows() {
  local state file
  state=$(ensure_state) || return 1
  file="$state/links"
  cat > "$file.tmp.$$"
  mv "$file.tmp.$$" "$file"
}


cmd_link() {
  [[ $# -eq 2 ]] || die "usage: yard link <name> <path>"
  local name="$1" path="$2" real count=0 row
  name_ok "$name" || die "invalid name"
  path_ok "$path" || die "invalid path"
  [[ -d "$path" && ! -L "$path" ]] || die "that folder is not a project."
  real=$(realpath -e "$path" 2>/dev/null || true)
  [[ "$real" == "$path" ]] || die "invalid path"
  is_linked_dir "$path" || die "that folder is not a project."
  row=$(find_site "$name" || true)
  if [[ -n "$row" ]]; then
    IFS=$'\t' read -r _ dir _ _ _ <<<"$row"
    if path_ok "$dir"; then
      die "${name}.test is held by ${dir}"
    fi
    die "that name is already in use."
  fi
  while IFS=$'\t' read -r _ _; do
    count=$((count + 1))
  done < <(read_link_rows)
  (( count >= 40 )) && die "the list is full."
  {
    read_link_rows
    printf '%s\t%s\n' "$name" "$path"
  } | write_link_rows || die "could not store the site"
  write_front_configs || die "could not store the site"
  jq -cn --arg site "$name" '{ok:true, action:"link", site:$site, linked:true}'
}


cmd_unlink() {
  [[ $# -eq 1 ]] || die "usage: yard unlink <name>"
  local name="$1" row linked other path state file
  local -a kept=()
  name_ok "$name" || die "invalid name"
  row=$(find_site "$name" || true)
  [[ -n "$row" ]] || die "unknown project"
  IFS=$'\t' read -r _ _ linked _ _ <<<"$row"
  [[ "$linked" == "1" ]] || die "unknown project"
  stop_named_site "$name"
  while IFS=$'\t' read -r other path; do
    [[ "$other" == "$name" ]] && continue
    kept+=("${other}"$'\t'"${path}")
  done < <(read_link_rows)
  state=$(ensure_state) || die "could not store the site"
  file="$state/links"
  if (( ${#kept[@]} )); then
    printf '%s\n' "${kept[@]}" > "$file.tmp.$$"
  else
    : > "$file.tmp.$$"
  fi
  mv "$file.tmp.$$" "$file"
  drop_hidden "$name"
  write_front_configs || die "could not store the site"
  jq -cn --arg site "$name" '{ok:true, action:"unlink", site:$site}'
}


cmd_hide() {
  [[ $# -eq 1 ]] || die "usage: yard hide <name>"
  local name="$1" row
  name_ok "$name" || die "invalid name"
  row=$(find_site "$name" || true)
  [[ -n "$row" ]] || die "unknown project"
  stop_named_site "$name"
  put_hidden "$name"
  write_front_configs || die "could not store the site"
  jq -cn --arg site "$name" '{ok:true, action:"hide", site:$site}'
}


cmd_show() {
  [[ $# -eq 1 ]] || die "usage: yard show <name>"
  local name="$1" row
  name_ok "$name" || die "invalid name"
  row=$(find_site "$name" || true)
  [[ -n "$row" ]] || die "unknown project"
  drop_hidden "$name"
  write_front_configs || die "could not store the site"
  jq -cn --arg site "$name" '{ok:true, action:"show", site:$site}'
}


alias_owner_dir() {
  local want="$1" site alias dir
  name_ok "$want" || return 1
  while IFS=$'\t' read -r site alias; do
    [[ "$alias" == "$want" ]] || continue
    dir=$(holder_dir "$site" || true)
    path_ok "$dir" || dir=""
    [[ -n "$dir" ]] || continue
    printf '%s\n' "$dir"
    return 0
  done < <(read_aliases)
  return 1
}


cmd_alias() {
  [[ $# -eq 3 ]] || die "usage: yard alias <add|remove> <project> <name>"
  local action="$1" site="$2" alias="$3" row dir missing hidden holder owner count=0 site_count=0 other_site other_alias
  local -a kept=()
  [[ "$action" == "add" || "$action" == "remove" ]] || die "usage: yard alias <add|remove> <project> <name>"
  name_ok "$site" || die "unknown project"
  name_ok "$alias" || die "invalid name"
  [[ "$alias" != "$site" ]] || die "invalid name"
  explain_site "$site"
  row=$(find_site "$site" || true)
  [[ -n "$row" ]] || die "unknown project"
  IFS=$'\t' read -r _ dir _ missing hidden <<<"$row"
  [[ "$missing" == "0" && "$hidden" == "0" && -n "$dir" ]] || die "unknown project"
  [[ -n "$(site_public "$dir" || true)" ]] || die "this project has no public/index.php."
  if [[ "$action" == "add" ]]; then
    holder=$(holder_dir "$alias" || true)
    if [[ -n "$holder" ]]; then
      die "${alias}.test is held by ${holder}"
    fi
    owner=$(alias_owner_dir "$alias" || true)
    if [[ -n "$owner" ]]; then
      die "${alias}.test is held by ${owner}"
    fi
    while IFS=$'\t' read -r other_site other_alias; do
      count=$((count + 1))
      [[ "$other_site" == "$site" ]] && site_count=$((site_count + 1))
    done < <(read_aliases)
    (( count >= 40 || site_count >= 8 )) && die "the list is full."
    {
      read_aliases
      printf '%s\t%s\n' "$site" "$alias"
    } | write_alias_rows || die "could not store the site"
  else
    local found=0
    while IFS=$'\t' read -r other_site other_alias; do
      if [[ "$other_site" == "$site" && "$other_alias" == "$alias" ]]; then
        found=1
        continue
      fi
      kept+=("${other_site}"$'\t'"${other_alias}")
    done < <(read_aliases)
    [[ "$found" == 1 ]] || die "invalid name"
    if (( ${#kept[@]} )); then
      printf '%s\n' "${kept[@]}" | write_alias_rows || die "could not store the site"
    else
      : | write_alias_rows || die "could not store the site"
    fi
  fi
  write_front_configs || die "could not store the site"
  jq -cn --arg site "$site" --arg alias "$alias" --arg action "$action" \
    '{ok:true, action:("alias-" + $action), site:$site, alias:$alias}'
}

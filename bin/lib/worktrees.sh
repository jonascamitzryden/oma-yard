# Sourced by bin/yard. Git worktrees for a project Yard already lists.
# Create and remove pass an empty hooks directory so project hooks do not run.
# A setup command is stored and is not executed unless worktree-setup --yes
# is used, and then only as one program from /usr/bin or /bin.

worktree_git() {
  [[ -x /usr/bin/git ]] || return 1
  printf '%s\n' /usr/bin/git
}


worktree_branch_ok() {
  local branch="$1" part
  local -a parts=()
  [[ "$branch" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]{0,80}$ ]] || return 1
  [[ "$branch" != *..* && "$branch" != */ && "$branch" != /* && "$branch" != *//* ]] || return 1
  IFS='/' read -r -a parts <<<"$branch"
  for part in "${parts[@]}"; do
    [[ -n "$part" && "$part" != "." && "$part" != ".." ]] || return 1
  done
  return 0
}


worktree_slug() {
  local branch="$1" slug
  slug=$(printf '%s' "$branch" | tr '/' '-')
  slug=$(printf '%s' "$slug" | tr -cd 'A-Za-z0-9._-')
  slug=$(printf '%s' "$slug" | sed -E 's/^[^A-Za-z0-9]+//; s/[^A-Za-z0-9]+$//')
  [[ -n "$slug" && "$slug" != *..* ]] || return 1
  printf '%s\n' "$slug"
}


worktree_local_name() {
  local parent="$1" branch="$2" slug name room
  name_ok "$parent" || return 1
  worktree_branch_ok "$branch" || return 1
  slug=$(worktree_slug "$branch") || return 1
  name="${parent}--${slug}"
  if ((${#name} > 81)); then
    room=$((81 - ${#parent} - 2))
    (( room >= 1 )) || return 1
    slug=${slug:0:room}
    slug=$(printf '%s' "$slug" | sed -E 's/[^A-Za-z0-9]+$//')
    [[ -n "$slug" ]] || return 1
    name="${parent}--${slug}"
  fi
  name_ok "$name" || return 1
  [[ "$name" != "$parent" ]] || return 1
  printf '%s\n' "$name"
}


worktree_setup_ok() {
  local cmd="$1" word
  [[ -n "$cmd" ]] || return 1
  ((${#cmd} <= 160)) || return 1
  [[ "$cmd" != *$'\n'* && "$cmd" != *$'\t'* && "$cmd" != *..* ]] || return 1
  [[ "$cmd" =~ ^[A-Za-z0-9][A-Za-z0-9._+-]{0,40}([[:space:]][A-Za-z0-9._+/-][A-Za-z0-9._+/=:@,-]*)*$ ]] || return 1
  word=${cmd%% *}
  [[ "$word" != */* ]] || return 1
  return 0
}


worktree_is_repo() {
  local dir="$1" answer git
  path_ok "$dir" || return 1
  [[ -d "$dir" && ! -L "$dir" ]] || return 1
  git=$(worktree_git) || return 1
  answer=$(env -u GIT_DIR -u GIT_WORK_TREE GIT_TERMINAL_PROMPT=0 \
    "$git" -C "$dir" rev-parse --is-inside-work-tree 2>/dev/null || true)
  [[ "$answer" == "true" ]]
}


worktree_hooks_dir() {
  local state dir
  state=$(ensure_state) || return 1
  dir="$state/no-hooks"
  path_ok "$dir" || return 1
  mkdir -p "$dir" || return 1
  chmod 755 "$dir" || return 1
  printf '%s\n' "$dir"
}


worktree_in_park() {
  local dest="$1" parent root root_real
  parent=$(dirname "$dest")
  path_ok "$parent" || return 1
  while IFS= read -r root; do
    [[ -n "$root" && -d "$root" ]] || continue
    root_real=$(realpath -e "$root" 2>/dev/null || true)
    [[ "$parent" == "$root_real" ]] && return 0
  done < <(park_roots)
  return 1
}


worktree_sqlite() {
  local dir="$1" file real
  path_ok "$dir" || return 1
  file="$dir/database/database.sqlite"
  [[ -f "$file" && ! -L "$file" ]] || return 1
  real=$(realpath -e "$file" 2>/dev/null || true)
  [[ "$real" == "$file" ]] || return 1
  path_ok "$real" || return 1
  printf '%s\n' "$real"
}


worktree_recipe() {
  local db="$1" applied="$2"
  case "$db" in
    shared)
      if [[ "$applied" == "yes" ]]; then
        printf '%s\n' "Shared. This worktree uses the parent's database file. Yard does not change .env."
      else
        printf '%s\n' "Shared. This project has no database/database.sqlite, so Yard did not change a database."
      fi
      ;;
    fresh)
      if [[ "$applied" == "yes" ]]; then
        printf '%s\n' "Fresh. An empty database file is in this worktree. Yard does not run migrations."
      else
        printf '%s\n' "Fresh. This project has no database/database.sqlite, so Yard did not create one."
      fi
      ;;
    copy)
      if [[ "$applied" == "yes" ]]; then
        printf '%s\n' "Copy. The parent's database file was copied into this worktree. Yard does not change .env."
      else
        printf '%s\n' "Copy. This project has no database/database.sqlite, so Yard did not copy one."
      fi
      ;;
    *)
      printf '%s\n' "Yard did not set up this worktree."
      ;;
  esac
}


# Bash read collapses repeated tabs, so an empty setup field has to be split by hand.
worktree_fields() {
  local rest="$1"
  WT_NAME=${rest%%$'\t'*}
  rest=${rest#*$'\t'}
  WT_PARENT=${rest%%$'\t'*}
  rest=${rest#*$'\t'}
  WT_BRANCH=${rest%%$'\t'*}
  rest=${rest#*$'\t'}
  WT_DB=${rest%%$'\t'*}
  rest=${rest#*$'\t'}
  WT_SETUP=${rest%%$'\t'*}
  rest=${rest#*$'\t'}
  WT_PATH=${rest%%$'\t'*}
  rest=${rest#*$'\t'}
  WT_APPLIED=$rest
}


read_worktree_rows() {
  local state line
  state=$(state_path || true)
  [[ -n "$state" && -f "$state/worktrees" && ! -L "$state/worktrees" ]] || return 0
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ -n "$line" ]] || continue
    worktree_fields "$line"
    name_ok "$WT_NAME" || continue
    name_ok "$WT_PARENT" || continue
    worktree_branch_ok "$WT_BRANCH" || continue
    [[ "$WT_DB" == "shared" || "$WT_DB" == "fresh" || "$WT_DB" == "copy" ]] || continue
    [[ -z "$WT_SETUP" ]] || worktree_setup_ok "$WT_SETUP" || continue
    path_ok "$WT_PATH" || continue
    [[ "$WT_APPLIED" == "yes" || "$WT_APPLIED" == "no" ]] || continue
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
      "$WT_NAME" "$WT_PARENT" "$WT_BRANCH" "$WT_DB" "$WT_SETUP" "$WT_PATH" "$WT_APPLIED"
  done < "$state/worktrees"
}


write_worktree_rows() {
  local state file
  state=$(ensure_state) || return 1
  file="$state/worktrees"
  cat > "$file.tmp.$$"
  mv "$file.tmp.$$" "$file"
}


worktree_lines() {
  local line row_name
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    row_name=${line%%$'\t'*}
    name_ok "$row_name" || continue
    printf '%s\n' "$line"
  done < <(read_worktree_rows)
}


worktree_store() {
  local name="$1" parent="$2" branch="$3" db="$4" setup="$5" path="$6" applied="$7"
  local line row_name count=0
  while IFS= read -r line; do
    row_name=${line%%$'\t'*}
    [[ "$row_name" == "$name" ]] && continue
    count=$((count + 1))
  done < <(worktree_lines)
  (( count >= 40 )) && return 1
  {
    while IFS= read -r line; do
      row_name=${line%%$'\t'*}
      [[ "$row_name" == "$name" ]] && continue
      printf '%s\n' "$line"
    done < <(worktree_lines)
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "$parent" "$branch" "$db" "$setup" "$path" "$applied"
  } | write_worktree_rows
}


worktree_drop() {
  local name="$1" line row_name
  local -a kept=()
  while IFS= read -r line; do
    row_name=${line%%$'\t'*}
    [[ "$row_name" == "$name" ]] && continue
    kept+=("$line")
  done < <(worktree_lines)
  if ((${#kept[@]})); then
    printf '%s\n' "${kept[@]}" | write_worktree_rows
  else
    : | write_worktree_rows
  fi
}


worktree_find() {
  local want="$1" line
  name_ok "$want" || return 1
  while IFS= read -r line; do
    worktree_fields "$line"
    [[ "$WT_NAME" == "$want" ]] || continue
    printf '%s\n' "$line"
    return 0
  done < <(read_worktree_rows)
  return 1
}


worktree_site_for_path() {
  local want="$1" name dir linked missing hidden
  path_ok "$want" || return 1
  while IFS=$'\t' read -r name dir linked missing hidden; do
    [[ "$dir" == "$want" ]] || continue
    [[ "$missing" == "1" || "$hidden" == "1" ]] && continue
    printf '%s\n' "$name"
    return 0
  done < <(each_site)
  return 1
}


worktree_git_cmd() {
  local git
  git=$(worktree_git) || return 1
  env -u GIT_DIR -u GIT_WORK_TREE GIT_TERMINAL_PROMPT=0 "$git" "$@"
}


worktree_paths() {
  local dir="$1" path
  worktree_is_repo "$dir" || return 1
  while IFS= read -r path; do
    path_ok "$path" || continue
    [[ -d "$path" && ! -L "$path" ]] || continue
    printf '%s\n' "$path"
  done < <(worktree_git_cmd -C "$dir" worktree list --porcelain | sed -n 's/^worktree //p')
}


worktree_is_main() {
  local path="$1" git_dir common
  path_ok "$path" || return 1
  git_dir=$(worktree_git_cmd -C "$path" rev-parse --absolute-git-dir 2>/dev/null || true)
  common=$(worktree_git_cmd -C "$path" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)
  [[ -n "$git_dir" && "$git_dir" == "$common" ]]
}


worktree_main_path() {
  local dir="$1" path
  while IFS= read -r path; do
    if worktree_is_main "$path"; then
      printf '%s\n' "$path"
      return 0
    fi
  done < <(worktree_paths "$dir")
  return 1
}


worktree_known_path() {
  local repo="$1" want="$2" path
  path_ok "$want" || return 1
  while IFS= read -r path; do
    [[ "$path" == "$want" ]] && return 0
  done < <(worktree_paths "$repo")
  return 1
}


worktree_branch_at() {
  local path="$1" line
  line=$(worktree_git_cmd -C "$path" rev-parse --abbrev-ref HEAD 2>/dev/null || true)
  [[ "$line" == "HEAD" ]] && line=""
  worktree_branch_ok "$line" || line=""
  printf '%s\n' "$line"
}


worktree_detached_at() {
  local path="$1" line
  line=$(worktree_git_cmd -C "$path" rev-parse --abbrev-ref HEAD 2>/dev/null || true)
  [[ "$line" == "HEAD" ]]
}


worktree_record_for_path() {
  local want="$1" line
  path_ok "$want" || return 1
  while IFS= read -r line; do
    worktree_fields "$line"
    [[ "$WT_PATH" == "$want" ]] || continue
    printf '%s\n' "$line"
    return 0
  done < <(read_worktree_rows)
  return 1
}


worktree_apply_db() {
  local parent="$1" dest="$2" db="$3" src file
  path_ok "$parent" || return 2
  path_ok "$dest" || return 2
  [[ "$db" == "shared" || "$db" == "fresh" || "$db" == "copy" ]] || return 2
  src=$(worktree_sqlite "$parent" || true)
  [[ -n "$src" ]] || return 1
  if [[ -L "$dest/database" ]]; then
    return 2
  fi
  if [[ ! -d "$dest/database" ]]; then
    mkdir "$dest/database" || return 2
  fi
  file="$dest/database/database.sqlite"
  path_ok "$file" || return 2
  [[ ! -e "$file" && ! -L "$file" ]] || return 2
  case "$db" in
    shared)
      ln -s "$src" "$file" || return 2
      [[ -L "$file" ]] || return 2
      ;;
    fresh)
      : > "$file" || return 2
      [[ -f "$file" && ! -L "$file" ]] || return 2
      ;;
    copy)
      cp -- "$src" "$file" || return 2
      [[ -f "$file" && ! -L "$file" ]] || return 2
      cmp -s "$src" "$file" || return 2
      ;;
  esac
  return 0
}


worktree_rollback() {
  local parent="$1" dest="$2" hooks
  path_ok "$parent" || return 0
  path_ok "$dest" || return 0
  [[ "$dest" != "$parent" && "$dest" != "$parent"/* ]] || return 0
  hooks=$(worktree_hooks_dir || true)
  path_ok "$hooks" || return 0
  worktree_git_cmd -C "$parent" -c "core.hooksPath=$hooks" worktree remove --force "$dest" >/dev/null 2>&1 || true
}


worktree_stop_site() {
  local name="$1" dir="$2" kind
  name_ok "$name" || return 0
  path_ok "$dir" || return 0
  kind=$(dev_kind "$dir" || true)
  if [[ -n "$kind" ]]; then
    dev_owned "$name" "$dir" "$kind" || return 0
    dev_stop_kind "$name" "$dir" "$kind" >/dev/null
    return 0
  fi
  if [[ -n "$(site_public "$dir" || true)" ]]; then
    stop_named_site "$name"
  fi
}


worktree_parent_name() {
  local selected="$1" dir main main_site
  dir=$(site_dir "$selected" || true)
  [[ -n "$dir" ]] || return 1
  worktree_is_repo "$dir" || return 1
  main=$(worktree_main_path "$dir" || true)
  path_ok "$main" || return 1
  main_site=$(worktree_site_for_path "$main" || true)
  name_ok "$main_site" || main_site=$selected
  printf '%s\n' "$main_site"
}


cmd_worktrees() {
  local site="$1" dir main_site path branch detached name row db setup applied recipe item site_name
  local -a items=()
  [[ $# -eq 1 ]] || die "usage: yard worktrees <project>"
  name_ok "$site" || die "unknown project"
  explain_site "$site"
  dir=$(site_dir "$site" || true)
  [[ -n "$dir" ]] || die "unknown project"
  if ! worktree_is_repo "$dir"; then
    jq -cn --arg site "$site" '{ok:true, action:"worktrees", site:$site, git:false, worktrees:[]}'
    return 0
  fi
  worktree_git >/dev/null || die "Git is not installed."
  main_site=$(worktree_parent_name "$site" || true)
  name_ok "$main_site" || main_site=$site
  while IFS= read -r path; do
    branch=$(worktree_branch_at "$path")
    if worktree_detached_at "$path"; then
      detached=true
      branch=""
    else
      detached=false
    fi
    if worktree_is_main "$path"; then
      name=$main_site
    elif [[ -n "$branch" ]]; then
      name=$(worktree_local_name "$main_site" "$branch" || true)
    else
      name=""
    fi
    name_ok "$name" || name=""
    db=""
    setup=""
    applied="no"
    row=$(worktree_record_for_path "$path" || true)
    if [[ -n "$row" ]]; then
      worktree_fields "$row"
      db=$WT_DB
      setup=$WT_SETUP
      applied=$WT_APPLIED
    fi
    [[ "$db" == "shared" || "$db" == "fresh" || "$db" == "copy" ]] || db=""
    [[ -z "$setup" ]] || worktree_setup_ok "$setup" || setup=""
    [[ "$applied" == "yes" || "$applied" == "no" ]] || applied="no"
    if [[ -n "$db" ]]; then
      recipe=$(worktree_recipe "$db" "$applied")
    elif worktree_is_main "$path"; then
      recipe=""
    else
      recipe="Yard did not set up this worktree."
    fi
    site_name=$(worktree_site_for_path "$path" || true)
    name_ok "$site_name" || site_name=""
    item=$(jq -cn \
      --arg path "$path" \
      --arg branch "$branch" \
      --arg name "$name" \
      --argjson main "$(worktree_is_main "$path" && echo true || echo false)" \
      --argjson detached "$detached" \
      --arg site "$site_name" \
      --arg database "$db" \
      --arg setup "$setup" \
      --arg recipe "$recipe" \
      '{path:$path, branch:$branch, name:$name, main:$main, detached:$detached, site:$site, database:$database, setup:$setup, recipe:$recipe}')
    items+=("$item")
  done < <(worktree_paths "$dir")
  if ((${#items[@]})); then
    jq -cn --arg site "$site" --argjson worktrees "$(printf '%s\n' "${items[@]}" | jq -s '.')" \
      '{ok:true, action:"worktrees", site:$site, git:true, worktrees:$worktrees}'
  else
    jq -cn --arg site "$site" '{ok:true, action:"worktrees", site:$site, git:true, worktrees:[]}'
  fi
}


cmd_worktree_create() {
  local parent="$1" branch="$2" db="$3" setup="${4:-}"
  local dir main main_site name dest hooks src status applied err count=0 linked_name
  [[ $# -eq 3 || $# -eq 4 ]] || die "usage: yard worktree-create <project> <branch> <shared|fresh|copy> [command]"
  name_ok "$parent" || die "unknown project"
  explain_site "$parent"
  worktree_branch_ok "$branch" || die "Use a branch name with letters, numbers, dots, dashes, or slashes."
  [[ "$db" == "shared" || "$db" == "fresh" || "$db" == "copy" ]] || die "Choose shared, fresh, or copy."
  if [[ -n "$setup" ]] && ! worktree_setup_ok "$setup"; then
    die "That setup command is not one program. Yard will not run it."
  fi
  dir=$(site_dir "$parent" || true)
  [[ -n "$dir" ]] || die "unknown project"
  worktree_is_repo "$dir" || die "This project is not a Git repository."
  worktree_git >/dev/null || die "Git is not installed."
  main=$(worktree_main_path "$dir" || true)
  path_ok "$main" || die "This project is not a Git repository."
  main_site=$(worktree_parent_name "$parent" || true)
  name_ok "$main_site" || main_site=$parent
  name=$(worktree_local_name "$main_site" "$branch" || true)
  name_ok "$name" || die "Use a branch name with letters, numbers, dots, dashes, or slashes."
  if [[ -n "$(find_site "$name" || true)" || -n "$(worktree_find "$name" || true)" ]]; then
    die "That name is already in use."
  fi
  dest="$(dirname "$main")/$name"
  path_ok "$dest" || die "invalid path"
  [[ "$dest" != "$main" && "$dest" != "$main"/* ]] || die "invalid path"
  [[ ! -e "$dest" && ! -L "$dest" ]] || die "That folder already exists."
  hooks=$(worktree_hooks_dir) || die "could not store the site"
  if worktree_git_cmd -C "$main" show-ref --verify --quiet "refs/heads/$branch"; then
    err=$(worktree_git_cmd -C "$main" -c "core.hooksPath=$hooks" worktree add "$dest" "$branch" 2>&1) || {
      worktree_rollback "$main" "$dest"
      if [[ "$err" == *"already checked out"* || "$err" == *"already used by worktree"* ]]; then
        die "That branch is already checked out."
      fi
      die "Could not create the worktree."
    }
  else
    err=$(worktree_git_cmd -C "$main" -c "core.hooksPath=$hooks" worktree add -b "$branch" "$dest" HEAD 2>&1) || {
      worktree_rollback "$main" "$dest"
      die "Could not create the worktree."
    }
  fi
  worktree_known_path "$main" "$dest" || {
    worktree_rollback "$main" "$dest"
    die "Could not create the worktree."
  }
  set +e
  worktree_apply_db "$main" "$dest" "$db"
  status=$?
  set -e
  if (( status == 2 )); then
    worktree_rollback "$main" "$dest"
    die "Could not prepare the database."
  fi
  applied=no
  (( status == 0 )) && applied=yes
  worktree_store "$name" "$main_site" "$branch" "$db" "$setup" "$dest" "$applied" || {
    worktree_rollback "$main" "$dest"
    die "could not store the site"
  }
  if worktree_in_park "$dest"; then
    write_front_configs || {
      worktree_drop "$name" || true
      worktree_rollback "$main" "$dest"
      die "could not store the site"
    }
  else
    while IFS=$'\t' read -r _ _; do
      count=$((count + 1))
    done < <(read_link_rows)
    if (( count >= 40 )); then
      worktree_drop "$name" || true
      worktree_rollback "$main" "$dest"
      die "the list is full."
    fi
    {
      read_link_rows
      printf '%s\t%s\n' "$name" "$dest"
    } | write_link_rows || {
      worktree_drop "$name" || true
      worktree_rollback "$main" "$dest"
      die "could not store the site"
    }
    write_front_configs || {
      linked_name=$name
      {
        local other link_path
        local -a kept_links=()
        while IFS=$'\t' read -r other link_path; do
          [[ "$other" == "$linked_name" ]] && continue
          kept_links+=("${other}"$'\t'"${link_path}")
        done < <(read_link_rows)
        if ((${#kept_links[@]})); then
          printf '%s\n' "${kept_links[@]}" | write_link_rows || true
        else
          : | write_link_rows || true
        fi
      }
      worktree_drop "$linked_name" || true
      worktree_rollback "$main" "$dest"
      die "could not store the site"
    }
  fi
  jq -cn \
    --arg site "$name" \
    --arg parent "$main_site" \
    --arg branch "$branch" \
    --arg database "$db" \
    --arg setup "$setup" \
    --arg path "$dest" \
    --argjson applied "$([[ $applied == yes ]] && echo true || echo false)" \
    '{ok:true, action:"worktree-create", site:$site, parent:$parent, branch:$branch, database:$database, setup:$setup, path:$path, applied:$applied, ran:false}'
}


worktree_locate() {
  local want="$1" row parent_site parent_dir path branch site_name site_dir
  name_ok "$want" || return 1
  row=$(worktree_find "$want" || true)
  if [[ -n "$row" ]]; then
    printf '%s\n' "$row"
    return 0
  fi
  while IFS=$'\t' read -r site_name site_dir _ _ _; do
    worktree_is_repo "$site_dir" || continue
    parent_site=$(worktree_parent_name "$site_name" || true)
    name_ok "$parent_site" || continue
    parent_dir=$(worktree_main_path "$site_dir" || true)
    path_ok "$parent_dir" || continue
    while IFS= read -r path; do
      worktree_is_main "$path" && continue
      branch=$(worktree_branch_at "$path")
      [[ -n "$branch" ]] || continue
      [[ "$(worktree_local_name "$parent_site" "$branch" || true)" == "$want" ]] || continue
      printf '%s\t%s\t%s\t\t\t%s\tno\n' "$want" "$parent_site" "$branch" "$path"
      return 0
    done < <(worktree_paths "$site_dir")
  done < <(each_site)
  return 1
}


cmd_worktree_remove() {
  local name="" yes=0 row parent branch path parent_dir site_name linked hooks
  [[ $# -eq 1 || $# -eq 2 ]] || die "usage: yard worktree-remove <name> [--yes]"
  name="$1"
  name_ok "$name" || die "unknown project"
  if [[ $# -eq 2 ]]; then
    [[ "$2" == "--yes" ]] || die "unknown flag"
    yes=1
  fi
  row=$(worktree_locate "$name" || true)
  [[ -n "$row" ]] || die "unknown project"
  worktree_fields "$row"
  parent=$WT_PARENT
  branch=$WT_BRANCH
  path=$WT_PATH
  name_ok "$parent" || die "unknown project"
  path_ok "$path" || die "unknown project"
  parent_dir=$(site_dir "$parent" || true)
  path_ok "$parent_dir" || die "unknown project"
  worktree_known_path "$parent_dir" "$path" || die "That worktree is not available."
  if worktree_is_main "$path" || [[ "$path" == "$parent_dir" ]]; then
    die "Yard does not delete the main project folder."
  fi
  if (( yes != 1 )); then
    die "Remove asks first. The main project stays."
  fi
  site_name=$(worktree_site_for_path "$path" || true)
  if name_ok "$site_name"; then
    worktree_stop_site "$site_name" "$path"
  fi
  hooks=$(worktree_hooks_dir) || die "could not store the site"
  worktree_git_cmd -C "$parent_dir" -c "core.hooksPath=$hooks" worktree remove --force "$path" \
    || die "Could not remove the worktree."
  [[ ! -e "$path" && ! -L "$path" ]] || die "Could not remove the worktree."
  [[ -d "$parent_dir" && ! -L "$parent_dir" ]] || die "Could not remove the worktree."
  worktree_drop "$name" || die "could not store the site"
  if name_ok "$site_name"; then
    row=$(find_site "$site_name" || true)
    if [[ -n "$row" ]]; then
      IFS=$'\t' read -r _ _ linked _ _ <<<"$row"
      if [[ "$linked" == "1" ]]; then
        cmd_unlink "$site_name" >/dev/null
      else
        write_front_configs || die "could not store the site"
      fi
    else
      write_front_configs || die "could not store the site"
    fi
  else
    write_front_configs || die "could not store the site"
  fi
  jq -cn --arg site "$name" --arg parent "$parent" \
    '{ok:true, action:"worktree-remove", site:$site, parent:$parent}'
}


worktree_setup_bin() {
  local name="$1" dir real
  [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._+-]{0,40}$ ]] || return 1
  for dir in /usr/bin /bin; do
    [[ -x "$dir/$name" && ! -d "$dir/$name" ]] || continue
    real=$(realpath -e "$dir/$name" 2>/dev/null || true)
    [[ "$real" == /usr/bin/* || "$real" == /bin/* ]] || continue
    path_ok "$real" || continue
    printf '%s\n' "$real"
    return 0
  done
  return 1
}


cmd_worktree_setup() {
  local name="" yes=0 row path parent parent_dir setup bin status
  local -a words=()
  [[ $# -eq 1 || $# -eq 2 ]] || die "usage: yard worktree-setup <name> [--yes]"
  name="$1"
  name_ok "$name" || die "unknown project"
  if [[ $# -eq 2 ]]; then
    [[ "$2" == "--yes" ]] || die "unknown flag"
    yes=1
  fi
  row=$(worktree_find "$name" || true)
  [[ -n "$row" ]] || die "unknown project"
  worktree_fields "$row"
  parent=$WT_PARENT
  setup=$WT_SETUP
  path=$WT_PATH
  path_ok "$path" || die "unknown project"
  worktree_setup_ok "$setup" || die "This worktree has no setup command."
  parent_dir=$(site_dir "$parent" || true)
  path_ok "$parent_dir" || die "unknown project"
  worktree_known_path "$parent_dir" "$path" || die "That worktree is not available."
  worktree_is_main "$path" && die "Yard does not run that command in the main project."
  if (( yes != 1 )); then
    jq -cn --arg site "$name" --arg command "$setup" \
      '{ok:true, action:"worktree-setup", site:$site, ran:false, command:$command}'
    return 0
  fi
  set -f
  read -r -a words <<<"$setup"
  set +f
  ((${#words[@]} >= 1)) || die "That setup command is not one program. Yard will not run it."
  bin=$(worktree_setup_bin "${words[0]}") || die "That program is not available."
  set +e
  if ((${#words[@]} == 1)); then
    ( cd "$path" && env -i PATH=/usr/bin:/bin HOME="${HOME:-/tmp}" timeout 20 "$bin" )
  else
    ( cd "$path" && env -i PATH=/usr/bin:/bin HOME="${HOME:-/tmp}" timeout 20 "$bin" "${words[@]:1}" )
  fi
  status=$?
  set -e
  if (( status == 124 )); then
    die "The command took too long."
  fi
  (( status == 0 )) || die "The command failed."
  jq -cn --arg site "$name" --arg command "$setup" \
    '{ok:true, action:"worktree-setup", site:$site, ran:true, command:$command}'
}

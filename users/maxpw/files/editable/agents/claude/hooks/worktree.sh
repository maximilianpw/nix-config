#!/usr/bin/env bash
# Claude's default worktree has no .jj of its own, so jj run inside it edits the parent
# checkout. Hooks replace that default everywhere, so this also covers Git-only repositories.
set -euo pipefail

# Claude reads stdout as the worktree path. Everything else goes to stderr.
exec 3>&1 1>&2

export JJ_AGENT=1
input=$(cat)

field() { jq -er --arg key "$1" '.[$key]' <<<"$input"; }

main_checkout() {
  local common
  common=$(git -C "$1" rev-parse --path-format=absolute --git-common-dir)
  if [[ ${common##*/} == .git ]]; then
    dirname "$common"
  else
    git -C "$1" rev-parse --show-toplevel
  fi
}

ignore_worktrees() {
  local root=$1 exclude
  git -C "$root" check-ignore -q .claude/worktrees/any && return
  exclude=$(git -C "$root" rev-parse --path-format=absolute --git-path info/exclude)
  mkdir -p "${exclude%/*}"
  echo '.claude/worktrees/' >>"$exclude"
}

add_git_worktree() {
  local root=$1 dir=$2 branch=$3 base
  if git -C "$root" show-ref --verify --quiet "refs/heads/$branch"; then
    git -C "$root" worktree add "$dir" "$branch"
  else
    base=$(git -C "$root" rev-parse --verify --quiet origin/HEAD || git -C "$root" rev-parse HEAD)
    git -C "$root" worktree add -b "$branch" "$dir" "$base"
  fi
}

copy_included_files() {
  local root=$1 dir=$2 file
  [[ -f $root/.worktreeinclude ]] || return 0
  while IFS= read -r -d '' file; do
    mkdir -p "$(dirname "$dir/$file")"
    cp -p "$root/$file" "$dir/$file"
  done < <(
    git -C "$root" ls-files -z --others --ignored --exclude-from=.worktreeinclude |
      git -C "$root" check-ignore -z --stdin
  )
}

create() {
  local name root dir
  name=$(field name)
  name=${name//\//+}
  root=$(main_checkout "$(field cwd)")
  dir=$root/.claude/worktrees/$name
  if [[ ! -e $dir/.git ]]; then
    ignore_worktrees "$root"
    mkdir -p "${dir%/*}"
    if [[ -d $root/.jj ]]; then
      # Without a remote, trunk() is the root commit and the workspace would start empty.
      jj -R "$root" workspace add --colocate --name "$name" \
        -r 'coalesce(trunk() ~ root(), heads(::@ & immutable()) ~ root(), @-)' "$dir"
    else
      add_git_worktree "$root" "$dir" "worktree-$name"
    fi
    copy_included_files "$root" "$dir"
  fi
  echo "$dir" >&3
}

remove() {
  local dir root name branch
  dir=$(field worktree_path)
  [[ -d $dir ]] || return 0
  root=$(main_checkout "$dir")
  if [[ -d $dir/.jj ]]; then
    name=$(jj -R "$dir" --ignore-working-copy workspace list -T 'if(current_workspace, name)')
    jj -R "$root" workspace remove "$name"
    return
  fi
  branch=worktree-${dir##*/}
  git -C "$root" worktree remove --force "$dir"
  if [[ -n $(git -C "$root" rev-list --max-count=1 "$branch" --not HEAD --remotes) ]]; then
    echo "Kept branch $branch because it has commits found nowhere else."
  else
    git -C "$root" branch -D "$branch"
  fi
}

case $(field hook_event_name) in
  WorktreeCreate) create ;;
  WorktreeRemove) remove ;;
  *)
    echo "worktree.sh handles only WorktreeCreate and WorktreeRemove."
    exit 1
    ;;
esac

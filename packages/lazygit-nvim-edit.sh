#!/bin/sh
set -eu

line=
if [ "${1:-}" = "--line" ]; then
  line=${2:?"missing line number"}
  shift 2
fi

if [ "${1:-}" = "--" ]; then
  shift
fi

if [ "$#" -eq 0 ]; then
  printf '%s\n' "usage: lazygit-nvim-edit [--line LINE] -- PATH" >&2
  exit 64
fi

path=$1
shift
for part do
  path="$path $part"
done

if [ -n "${NVIM:-}" ]; then
  # A Vim string literal: only the single quote needs escaping, by doubling.
  quoted=$(printf '%s' "$path" | sed "s/'/''/g")
  exec nvim --server "$NVIM" --remote-expr \
    "v:lua.require'util.lazygit'.edit('$quoted', ${line:-0})"
elif [ -n "$line" ]; then
  exec nvim +"$line" -- "$path"
else
  exec nvim -- "$path"
fi

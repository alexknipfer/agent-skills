#!/usr/bin/env bash
# Symlink every skill in ./skills into ~/.agents/skills so edits go live immediately.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
target="${AGENT_SKILLS_DIR:-$HOME/.agents/skills}"

mkdir -p "$target"

for skill in "$repo"/skills/*/; do
  name="$(basename "$skill")"
  dest="$target/$name"
  src="${skill%/}"

  if [ -L "$dest" ]; then
    if [ "$(readlink "$dest")" = "$src" ]; then
      echo "ok       $name"
      continue
    fi
    rm "$dest"
  elif [ -e "$dest" ]; then
    echo "skipped  $name (exists and is not a symlink: $dest)" >&2
    continue
  fi

  ln -s "$src" "$dest"
  echo "linked   $name"
done

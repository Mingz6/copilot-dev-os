#!/usr/bin/env bash
# Wire this checkout into VS Code Copilot, or take it out again.
#
#   ./install.sh copilot    symlink instructions, agents, skills and hooks into ~/.copilot/
#   ./install.sh uninstall  remove every link it added
#   --dry-run               print what would change, change nothing
#
# Nothing of yours is overwritten: a file that's already there and isn't from this repo is skipped
# and reported, and the script exits 1 so you notice. Re-run after adding files.

set -euo pipefail
shopt -s nullglob

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
COPILOT_DIR=$HOME/.copilot
DRY=0 CONFLICTS=0 CHANGED=0

usage() { sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }
die() { echo "install.sh: $*" >&2; exit 1; }
say() { if ((DRY)); then echo "would $*"; else echo "$*"; fi; }

# Refuse to write into a directory that is itself a symlink: it belongs to some other setup.
ensure_dir() {
  [[ -L "$1" ]] && die "$1 is a symlink to $(readlink "$1"); not writing into it"
  ((DRY)) || mkdir -p "$1"
}

link() {
  local src=$1 dest=$2
  if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then return; fi
  if [[ -e "$dest" || -L "$dest" ]]; then
    echo "skip $dest: already exists and isn't from this repo" >&2
    CONFLICTS=$((CONFLICTS + 1))
    return
  fi
  say "link $dest -> $src"
  ((DRY)) || ln -s "$src" "$dest"
  CHANGED=$((CHANGED + 1))
}

install_copilot() {
  local f d
  ensure_dir "$COPILOT_DIR/instructions"
  for f in "$REPO"/instructions/*.instructions.md; do link "$f" "$COPILOT_DIR/instructions/${f##*/}"; done
  ensure_dir "$COPILOT_DIR/agents"
  for f in "$REPO"/agents/*.agent.md; do link "$f" "$COPILOT_DIR/agents/${f##*/}"; done
  ensure_dir "$COPILOT_DIR/skills"
  for d in "$REPO"/skills/*/; do d=${d%/}; link "$d" "$COPILOT_DIR/skills/${d##*/}"; done
  ensure_dir "$COPILOT_DIR/hooks"
  ensure_dir "$COPILOT_DIR/hooks/scripts"
  for f in "$REPO"/hooks/*.json; do link "$f" "$COPILOT_DIR/hooks/${f##*/}"; done
  for f in "$REPO"/hooks/scripts/*.sh; do link "$f" "$COPILOT_DIR/hooks/scripts/${f##*/}"; done
  cat <<EOF

VS Code reads ~/.copilot/instructions, ~/.copilot/agents and ~/.copilot/skills by default.
Hooks in the Local agent harness load only from folders you list, so add this to your
VS Code user settings.json (the hooks need jq on PATH):

  "chat.hookFilesLocations": { "~/.copilot/hooks": true }
EOF
}

uninstall() {
  local l
  for l in "$COPILOT_DIR"/{instructions,agents,skills,hooks,hooks/scripts}/*; do
    [[ -L "$l" && "$(readlink "$l")" == "$REPO"/* ]] || continue
    say "remove $l"
    ((DRY)) || rm "$l"
  done
}

TARGET=""
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY=1 ;;
    copilot|uninstall) [[ -z "$TARGET" ]] || usage; TARGET=$arg ;;
    *) usage ;;
  esac
done
[[ -n "$TARGET" ]] || usage

case "$TARGET" in
  copilot) install_copilot ;;
  uninstall) uninstall ;;
esac

if ((CONFLICTS)); then
  echo "install.sh: done, but $CONFLICTS item(s) were skipped; see the messages above" >&2
  exit 1
fi
[[ "$TARGET" == uninstall ]] || echo "install.sh: $TARGET ready ($CHANGED change(s))"

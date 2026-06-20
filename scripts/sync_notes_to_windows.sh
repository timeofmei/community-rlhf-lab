#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="${NOTE_SRC:-$REPO_ROOT/note}"
DEST="${NOTE_WINDOWS_DEST:-/mnt/c/Users/Emily/Documents/Obsidian/Intern/项目/后训练RL}"
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage:
  scripts/sync_notes_to_windows.sh [--dry-run]

Mirrors WSL note/ into the Windows Obsidian note directory.

Environment overrides:
  NOTE_SRC=/path/to/source
  NOTE_WINDOWS_DEST=/mnt/c/path/to/windows/obsidian/folder
EOF
}

for arg in "$@"; do
  case "$arg" in
    --dry-run)
      DRY_RUN=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $arg" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ ! -d "$SRC" ]]; then
  echo "Source note directory does not exist: $SRC" >&2
  exit 1
fi

if [[ -L "$SRC" ]]; then
  echo "Source note directory must be a real WSL directory, not a symlink: $SRC" >&2
  exit 1
fi

mkdir -p "$DEST"

SRC_REAL="$(realpath "$SRC")"
DEST_REAL="$(realpath "$DEST")"

if [[ "$SRC_REAL" == "$DEST_REAL" ]]; then
  echo "Source and destination resolve to the same directory; refusing to sync." >&2
  exit 1
fi

RSYNC_ARGS=(
  -av
  --delete
  --exclude ".DS_Store"
  --exclude "Thumbs.db"
)

if [[ "$DRY_RUN" -eq 1 ]]; then
  RSYNC_ARGS+=(--dry-run)
  echo "Dry run: no files will be changed."
fi

echo "Syncing notes:"
echo "  from: $SRC_REAL/"
echo "  to:   $DEST_REAL/"

rsync "${RSYNC_ARGS[@]}" "$SRC_REAL/" "$DEST_REAL/"

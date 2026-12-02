#!/usr/bin/env bash
set -Eeuo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_DIR="$REPO_DIR/dotfiles"
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: ./apply-dotfiles.sh [--dry-run]

Applies only checked-in shell, Herdr, and tmux dotfiles.
It performs no software installation, network access, Git clones, or shell change.
Existing managed paths are moved to timestamped backups first.
EOF
}

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$arg" >&2; exit 2 ;;
  esac
done

run() {
  printf '+ '
  printf '%q ' "$@"
  printf '\n'
  (( DRY_RUN )) || "$@"
}

managed_items=(
  .zshrc
  .zprofile
  .tmux.conf
  .tmux
  .config/zsh
  .config/starship.toml
  .config/herdr
)

stamp="$(date +%Y%m%d-%H%M%S)"
for item in "${managed_items[@]}"; do
  src="$DOTFILES_DIR/$item"
  dst="$HOME/$item"
  [[ -e "$src" ]] || { printf 'Missing repository payload: %s\n' "$src" >&2; exit 1; }
  run mkdir -p "$(dirname "$dst")"
  if [[ -e "$dst" || -L "$dst" ]]; then
    run mv "$dst" "${dst}.p3ta-shell-${stamp}.bak"
  fi
  run cp -a "$src" "$dst"
done

printf '\nDotfiles applied for %s.\n' "$HOME"
if command -v zsh >/dev/null 2>&1; then
  printf 'Load it now with: exec zsh -l\n'
else
  printf 'Zsh is not installed; tmux and Herdr configs were still installed.\n'
fi
printf 'Inside tmux, reload with: tmux source-file ~/.tmux.conf\n'

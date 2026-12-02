#!/usr/bin/env bash
set -Eeuo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
CLI="$REPO_DIR/bin/p3ta-shell"

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$*"; }

[[ -x "$CLI" ]] || fail 'bin/p3ta-shell must exist and be executable'

if grep -Eq '^[[:space:]]*install_dotfile ' "$REPO_DIR/install.sh"; then
  fail 'install.sh must not activate dotfiles'
fi
if grep -Eq '^[[:space:]]*run chsh ' "$REPO_DIR/install.sh"; then
  fail 'install.sh must not change the login shell'
fi
pass 'installer leaves configuration inactive'

sandbox="$(mktemp -d)"
trap 'rm -rf "$sandbox"' EXIT
mkdir -p "$sandbox/home" "$sandbox/payload"
cp -a "$REPO_DIR/dotfiles" "$sandbox/payload/dotfiles"

HOME="$sandbox/home" P3TA_SHELL_PAYLOAD="$sandbox/payload" "$CLI" enable --no-chsh --no-sync

for item in \
  .zshrc \
  .zprofile \
  .tmux.conf \
  .tmux \
  .config/starship.toml \
  .config/zsh \
  .config/herdr \
  .config/nvim \
  .config/zellij \
  .config/alacritty; do
  [[ -e "$sandbox/home/$item" ]] || fail "enable did not install $item"
done
pass 'enable activates every managed dotfile'

printf 'original\n' > "$sandbox/home/.zshrc"
HOME="$sandbox/home" P3TA_SHELL_PAYLOAD="$sandbox/payload" "$CLI" enable --no-chsh --no-sync
compgen -G "$sandbox/home/.zshrc.p3ta-shell-*.bak" >/dev/null || fail 'enable did not back up existing dotfile'
pass 'enable backs up existing configuration'

status_output="$(HOME="$sandbox/home" P3TA_SHELL_PAYLOAD="$sandbox/payload" "$CLI" status)"
grep -q 'enabled' <<<"$status_output" || fail 'status did not report enabled'
pass 'status reports enabled configuration'

# The work-machine path must remain genuinely offline and preserve prefix
# history navigation without relying on the substring-search plugin.
grep -q '_hist_up=up-line-or-beginning-search' "$REPO_DIR/dotfiles/.config/zsh/shell.zsh" || fail 'Up must use prefix-history search'
grep -q '_hist_down=down-line-or-beginning-search' "$REPO_DIR/dotfiles/.config/zsh/shell.zsh" || fail 'Down must use prefix-history search'
grep -q '^set -g prefix C-a' "$REPO_DIR/dotfiles/.tmux.conf" || fail 'tmux prefix must match Herdr Ctrl+A'
grep -q '^bind N split-window -h' "$REPO_DIR/dotfiles/.tmux.conf" || fail 'tmux vertical split must match Herdr Prefix+N'
grep -q '^bind M split-window -v' "$REPO_DIR/dotfiles/.tmux.conf" || fail 'tmux horizontal split must match Herdr Prefix+M'
if grep -Eq 'apt-get|apt |dnf |yum |pacman |pip |cargo |npm |curl|wget|git clone|sudo|chsh' "$REPO_DIR/apply-dotfiles.sh"; then
  fail 'dotfile applier must not install, download, elevate, clone, or change shell'
fi
pass 'dotfile applier has no network/package/elevation operations and prefix history is enabled'

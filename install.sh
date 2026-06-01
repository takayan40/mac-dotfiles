#!/usr/bin/env bash
#
# install.sh - dotfiles を GNU Stow で $HOME に展開する
#
# 使い方:
#   ~/dotfiles/install.sh                  # Stow パッケージを symlink
#   SETUP_ITERM2=1 ~/dotfiles/install.sh   # iTerm2 も custom folder 方式で取り込む
#
# - 既存の実体ファイルは .bak.<timestamp> に退避してから stow する
# - 既存の dotfiles 由来 symlink は張り直す（--restow）
# - 機密/マシン固有設定は ~/.gitconfig.local / ~/.zshrc.local に分離（git 管理外）
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DOTFILES_DIR"

STOW_PACKAGES=(zsh git gh claude)

# --- GNU Stow の確認 ---
if ! command -v stow >/dev/null 2>&1; then
  echo "GNU Stow が見つかりません。先に導入してください:" >&2
  echo "  brew install stow" >&2
  exit 1
fi

# --- ローカル分離ファイルをテンプレートから初期化 ---
for name in .gitconfig.local .zshrc.local; do
  dst="$HOME/$name"
  tmpl="$DOTFILES_DIR/$name.example"
  if [ ! -e "$dst" ] && [ -e "$tmpl" ]; then
    cp "$tmpl" "$dst"
    printf 'INIT %s をテンプレートから作成（内容を編集してください）\n' "$dst"
  fi
done

# --- パッケージ単位で衝突を解消してから stow ---
stow_package() {
  local pkg="$1"
  [ -d "$pkg" ] || { printf 'SKIP %s (存在しない)\n' "$pkg"; return; }

  # 旧構成のディレクトリ symlink（dotfiles 由来）を先に除去（restow で貼り直す）
  while IFS= read -r d; do
    local reld="${d#"$pkg"/}"
    local targetd="$HOME/$reld"
    if [ -L "$targetd" ]; then
      case "$(readlink "$targetd")" in
        "$DOTFILES_DIR"/*) rm "$targetd"; printf 'UNLINK %s (旧リンク除去)\n' "$reld" ;;
      esac
    fi
  done < <(find "$pkg" -mindepth 1 -type d)

  # パッケージ内の各ファイルに対応する $HOME のパスを点検
  while IFS= read -r f; do
    local rel="${f#"$pkg"/}"
    local target="$HOME/$rel"
    if [ -L "$target" ]; then
      # 既存 symlink が dotfiles 由来なら削除（restow で貼り直す）
      case "$(readlink "$target")" in
        "$DOTFILES_DIR"/*) rm "$target" ;;
      esac
    elif [ -e "$target" ]; then
      # stow 管理外の実体は退避
      mv "$target" "$target.bak.$(date +%Y%m%d%H%M%S)"
      printf 'BAK  %s を退避\n' "$rel"
    fi
  done < <(find "$pkg" -type f)

  stow --target="$HOME" --restow "$pkg"
  printf 'STOW %s\n' "$pkg"
}

for pkg in "${STOW_PACKAGES[@]}"; do
  stow_package "$pkg"
done
echo "完了: Stow パッケージを $HOME に展開しました"

# --- iTerm2（任意・custom folder 方式） ---
# 現マシンを誤って切り替えないよう、SETUP_ITERM2=1 のときだけ適用する。
if [ "${SETUP_ITERM2:-0}" = "1" ]; then
  ITERM2_SRC="$DOTFILES_DIR/iterm2"
  if [ -d "$ITERM2_SRC" ]; then
    defaults write com.googlecode.iterm2 PrefsCustomFolder -string "$ITERM2_SRC"
    defaults write com.googlecode.iterm2 LoadPrefsFromCustomFolder -bool true
    printf 'ITERM2 custom folder を %s に設定（次回 iTerm2 起動時に反映）\n' "$ITERM2_SRC"
  else
    printf 'SKIP iTerm2 (%s が存在しない)\n' "$ITERM2_SRC"
  fi
fi

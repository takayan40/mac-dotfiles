# dotfiles / Mac セットアップ

新しい Mac をセットアップするための dotfiles。Homebrew でパッケージを入れ、**GNU Stow** で各設定を `$HOME` に symlink する。

## 構成

```
dotfiles/
├── Brewfile                   # Homebrew formulae + cask
├── install.sh                 # GNU Stow で $HOME に展開するインストーラ
├── zsh/.zshrc                 # → ~/.zshrc
├── git/
│   ├── .gitconfig             # → ~/.gitconfig（個人情報は include 分離）
│   └── .config/git/ignore     # → ~/.config/git/ignore
├── gh/.config/gh/config.yml   # → ~/.config/gh/config.yml
├── claude/.claude/...         # → ~/.claude/...（Claude Code 設定一式）
├── iterm2/...                 # iTerm2 設定（Stow 外・custom folder 方式）
├── .gitconfig.local.example   # 個人情報テンプレート
└── .zshrc.local.example       # マシン固有/機密設定テンプレート
```

各 Stow パッケージ（`zsh` `git` `gh` `claude`）は、ディレクトリ内の構造をそのまま `$HOME` に symlink する。例: `git/.config/git/ignore` → `~/.config/git/ignore`。

## 前提

- macOS (Apple Silicon) / インターネット接続

## セットアップ手順

### 1. Homebrew のインストール

未導入の場合のみ実行する。

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zprofile
eval "$(/opt/homebrew/bin/brew shellenv)"
```

### 2. Brewfile から一括インストール

```bash
brew bundle install --file=~/dotfiles/Brewfile
```

`stow` もここで入る。

### 3. oh-my-zsh のインストール

`.zshrc` は oh-my-zsh 前提。未導入なら入れる（プラグイン `zsh-autosuggestions` / `zsh-syntax-highlighting` は別途 clone が必要）。

```bash
sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
```

### 4. dotfiles を展開

```bash
~/dotfiles/install.sh
```

- GNU Stow で `zsh` `git` `gh` `claude` を `$HOME` に symlink する。
- 既存の実体ファイルは `.bak.<timestamp>` に退避してからリンクする。
- 既存の dotfiles 由来 symlink は張り直す（`--restow`）。
- 初回は `~/.gitconfig.local` / `~/.zshrc.local` をテンプレートから生成する。**氏名・メール・認証情報などを各自編集すること**（後述）。

### 5. Claude Code のインストール（任意）

```bash
curl -fsSL https://claude.ai/install.sh | bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zprofile
exec $SHELL -l
```

設定一式は手順 4 の `claude` パッケージで `~/.claude/` に展開済み。認証は初回 `claude` 実行時にブラウザでログインする。

### 6. iTerm2 設定の引き継ぎ（任意・新マシンのみ）

iTerm2 の設定は `iterm2/com.googlecode.iterm2.plist` にスナップショットを保管し、公式の「Load preferences from a custom folder」機能で読み込む。新マシンでのみ `SETUP_ITERM2=1` を付けて実行する。

```bash
SETUP_ITERM2=1 ~/dotfiles/install.sh
```

`PrefsCustomFolder` を `~/dotfiles/iterm2` に設定し、次回 iTerm2 起動時に反映される。フラグなしの `install.sh` では iTerm2 には触れない（現マシンを誤って切り替えない安全策）。

## 機密・個人情報の扱い（ローカル分離）

公開しても安全なよう、機密・個人情報はリポジトリに含めず**ローカルファイルに分離**している。

| 設定 | リポジトリ | ローカル（git 管理外） |
|---|---|---|
| 氏名・メール・署名鍵 | `git/.gitconfig` に `[include] ~/.gitconfig.local` | `~/.gitconfig.local` |
| マシン固有 PATH・認証ヘルパー | `zsh/.zshrc` 末尾で `source ~/.zshrc.local` | `~/.zshrc.local` |

- テンプレート（`.gitconfig.local.example` / `.zshrc.local.example`）をコピーして編集する。
- `.gitignore` で `*.local`・`hosts.yml`（gh 認証トークン）・`allowed_signers` 等を除外している。
- **GitHub 認証トークン（`~/.config/gh/hosts.yml`）・gcloud 認証は取り込まない**。各環境で再ログインする。

## 運用

### インストール済みとの差分チェック

```bash
brew bundle check --file=~/dotfiles/Brewfile
```

### このマシンの現状で Brewfile を再生成

```bash
brew bundle dump --force --file=~/dotfiles/Brewfile
```

> 注: `brew bundle dump` は npm グローバル（`npm "..."`）も出力する。
> この Brewfile は **formulae + cask のみ** の方針のため、再生成時は不要な行を削除すること。

### iTerm2 設定スナップショットの再生成

現マシンの iTerm2 設定を取り込み直すとき（XML 化して差分を見やすく）。

```bash
defaults export com.googlecode.iterm2 ~/dotfiles/iterm2/com.googlecode.iterm2.plist
plutil -convert xml1 ~/dotfiles/iterm2/com.googlecode.iterm2.plist
```

### Stow の操作

```bash
cd ~/dotfiles
stow --target="$HOME" --restow zsh    # 張り直し
stow --target="$HOME" --delete zsh    # 解除
stow --target="$HOME" --simulate -v zsh  # 衝突の事前確認
```

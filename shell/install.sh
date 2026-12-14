#!/usr/bin/env bash
# ==============================================================================
# starter/shell — macOS / Linux 终端与 Shell 环境一键安装脚本
#
# 用法:
#   ./install.sh              # 交互式安装（检查依赖 + 备份 + symlink + 更新 ~/.zshrc）
#   ./install.sh --force      # 跳过交互确认
#   ./install.sh --no-brew    # 跳过依赖安装，仅部署配置与 ~/.zshrc
#   ./install.sh --uninstall  # 移除 symlink 与 ~/.zshrc 标记块，并可恢复最近一次备份
#   ./install.sh --help       # 显示帮助
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"
BACKUP_DIR="$HOME/.config-backup/$(date +%Y%m%d_%H%M%S)"
ZSHRC_MARKER_BEGIN="# >>> starter-shell >>>"
ZSHRC_MARKER_END="# <<< starter-shell <<<"
OS_NAME="$(uname -s)"
ARCH_NAME="$(uname -m)"

if [ -t 1 ]; then
  c_reset=$'\033[0m'
  c_red=$'\033[31m'
  c_green=$'\033[32m'
  c_yellow=$'\033[33m'
  c_blue=$'\033[34m'
  c_magenta=$'\033[35m'
  c_cyan=$'\033[36m'
  c_bold=$'\033[1m'
else
  c_reset=""; c_red=""; c_green=""; c_yellow=""; c_blue=""; c_magenta=""; c_cyan=""; c_bold=""
fi

FORCE=false
NO_BREW=false
UNINSTALL=false

info()   { printf "${c_blue}[i]${c_reset} %s\n" "$*"; }
ok()     { printf "${c_green}✓${c_reset} %s\n" "$*"; }
warn()   { printf "${c_yellow}!${c_reset} %s\n" "$*"; }
err()    { printf "${c_red}✗${c_reset} %s\n" "$*" >&2; }
die()    { err "$@"; exit 1; }
header() { printf "\n${c_bold}${c_magenta}== %s ==${c_reset}\n" "$*"; }
has_cmd(){ command -v "$1" &> /dev/null; }

# 映射表：仓库相对路径 -> $HOME 下相对路径
DEPLOY_ITEMS=(
  "starship/starship.toml:.config/starship.toml"
  "tmux/tmux.conf:.config/tmux/tmux.conf"
  "tmux/akari.tmux:.config/tmux/akari.tmux"
  "tmux/akari-night.conf:.config/tmux/akari-night.conf"
  "tmux/akari-dawn.conf:.config/tmux/akari-dawn.conf"
  "atuin/config.toml:.config/atuin/config.toml"
  "yazi/init.toml:.config/yazi/init.toml"
  "yazi/keymap.toml:.config/yazi/keymap.toml"
  "yazi/theme.toml:.config/yazi/theme.toml"
  "btop/btop.conf:.config/btop/btop.conf"
  "lazygit/config.yml:.config/lazygit/config.yml"
  "lazygit/themes/akari-night.yml:.config/lazygit/themes/akari-night.yml"
  "lazygit/themes/akari-dawn.yml:.config/lazygit/themes/akari-dawn.yml"
)
if [ "$OS_NAME" = "Darwin" ]; then
  DEPLOY_ITEMS=(
    "ghostty/config:.config/ghostty/config"
    "ghostty/themes/akari-night:.config/ghostty/themes/akari-night"
    "ghostty/themes/akari-dawn:.config/ghostty/themes/akari-dawn"
    "${DEPLOY_ITEMS[@]}"
  )
else
  # Linux (如 Rocky 8 自带 tmux 2.7) 默认仅读取 ~/.tmux.conf，补一条软链兼容 2.x/3.x
  DEPLOY_ITEMS=(
    "tmux/tmux.conf:.tmux.conf"
    "${DEPLOY_ITEMS[@]}"
  )
fi

parse_args() {
  for arg in "$@"; do
    case "$arg" in
      --force|-f)   FORCE=true ;;
      --no-brew|--no-deps) NO_BREW=true ;;
      --uninstall)  UNINSTALL=true ;;
      --help|-h)
        cat <<EOF
用法: $0 [--force] [--no-brew] [--uninstall] [--help]
  --force, -f          跳过所有交互确认
  --no-brew, --no-deps 跳过依赖安装，仅部署配置
  --uninstall          移除软链接与 ~/.zshrc 加载块，并恢复最近一次备份
  --help, -h           显示帮助
EOF
        exit 0 ;;
      *) die "未知参数: $arg" ;;
    esac
  done
}

# 按相对路径备份现有文件/非本仓库软链接，避免重名冲突及重复运行覆盖原始备份
backup_relpath() {
  local rel="$1"
  local src="$HOME/$rel"
  local dst="$BACKUP_DIR/$rel"
  if [ -L "$src" ]; then
    local target
    target="$(readlink "$src" 2>/dev/null || true)"
    case "$target" in
      "$SCRIPT_DIR"/*) return 0 ;;
    esac
  fi
  if [ -e "$src" ] || [ -L "$src" ]; then
    mkdir -p "$(dirname "$dst")"
    cp -RP "$src" "$dst"
    info "备份 ~/$rel → $dst"
  fi
}

deploy_symlink() {
  local src="$1"
  local dest="$2"
  mkdir -p "$(dirname "$dest")"
  if [ -L "$dest" ]; then
    rm "$dest"
  elif [ -e "$dest" ]; then
    rm -rf "$dest"
  fi
  ln -s "$src" "$dest"
  ok "symlink: $dest → $src"
}

remove_zshrc_block() {
  local zshrc="$HOME/.zshrc"
  [ -f "$zshrc" ] || return 0
  if grep -qF "$ZSHRC_MARKER_BEGIN" "$zshrc"; then
    local tmp
    tmp="$(mktemp)"
    awk -v b="$ZSHRC_MARKER_BEGIN" -v e="$ZSHRC_MARKER_END" '
      $0 == b { skip=1; next }
      $0 == e { skip=0; next }
      !skip { print }
    ' "$zshrc" > "$tmp"
    mv "$tmp" "$zshrc"
    ok "已从 ~/.zshrc 移除 starter-shell 加载块"
  fi
}

do_uninstall() {
  header "卸载 starter/shell"

  remove_zshrc_block

  local item rel dest
  for item in "${DEPLOY_ITEMS[@]}"; do
    rel="${item#*:}"
    dest="$HOME/$rel"
    if [ -L "$dest" ]; then
      rm "$dest"
      ok "移除 symlink: ~/$rel"
    fi
  done

  local latest_backup=""
  if [ -d "$HOME/.config-backup" ]; then
    latest_backup="$(find "$HOME/.config-backup" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | sort | tail -1)"
  fi

  if [ -n "$latest_backup" ]; then
    info "发现最近备份: $latest_backup"
    local ans="n"
    if $FORCE; then
      ans="y"
    else
      read -rp "是否恢复此备份到原位置? (y/N) " ans < /dev/tty
    fi
    if [[ "$ans" =~ ^[Yy]$ ]]; then
      (
        cd "$latest_backup"
        while IFS= read -r -d '' f; do
          local f_rel="${f#./}"
          mkdir -p "$(dirname "$HOME/$f_rel")"
          rm -rf "${HOME:?}/$f_rel"
          cp -RP "$latest_backup/$f_rel" "$HOME/$f_rel"
          ok "恢复 ~/$f_rel"
        done < <(find . -mindepth 1 \( -type f -o -type l \) -print0)
      )
    fi
  else
    warn "未找到历史备份目录"
  fi

  ok "卸载完成，请新开终端或运行 exec zsh 生效。"
}

preflight_checks() {
  header "前置检查"

  if [ "$OS_NAME" != "Darwin" ] && [ "$OS_NAME" != "Linux" ]; then
    die "本脚本仅支持 macOS 或 Linux（当前系统: $OS_NAME）"
  fi

  if ! $NO_BREW; then
    if [ "$OS_NAME" = "Darwin" ]; then
      has_cmd brew || die "未检测到 Homebrew，请先安装: https://brew.sh（或传入 --no-brew 跳过）"
      ok "Homebrew: $(brew --version | head -1)"
    else
      has_cmd curl || die "Linux 安装依赖需要 curl"
      has_cmd git || die "Linux 安装插件需要 git"
      ok "Linux ($ARCH_NAME): curl / git 就绪"
    fi
  fi

  [ -f "$SCRIPT_DIR/zsh/.zshrc" ] || die "未找到 $SCRIPT_DIR/zsh/.zshrc，请在 shell 目录完整结构下运行。"
}

install_brew_deps() {
  header "安装 Homebrew 依赖"

  local casks=("font-maple-mono-nf")
  if [ ! -d "/Applications/Ghostty.app" ]; then
    casks+=("ghostty")
  else
    ok "Ghostty 已安装，跳过"
  fi

  local cask
  for cask in "${casks[@]}"; do
    if brew list --cask "$cask" &> /dev/null; then
      ok "$cask 已安装"
    else
      info "安装 cask: $cask"
      brew install --cask "$cask"
    fi
  done

  local formulae=(
    starship
    fzf
    zoxide
    eza
    bat
    yazi
    zsh-autosuggestions
    zsh-syntax-highlighting
    zsh-completions
    tmux
    atuin
    btop
    lazygit
    git-delta
    fd
    neovim
    ripgrep
    uv
    jq
  )

  local f
  for f in "${formulae[@]}"; do
    if brew list "$f" &> /dev/null; then
      ok "$f 已安装"
    elif [ "$f" = "uv" ] && has_cmd uv; then
      ok "uv 已存在（$(command -v uv)），跳过 brew 安装"
    else
      info "安装 formula: $f"
      brew install "$f"
    fi
  done

  # 避免 /opt/homebrew/share 存在 g+w 触发 zsh compinit insecure directories 警告
  local hb_share
  hb_share="$(brew --prefix)/share"
  if [ -d "$hb_share" ] && [ -w "$hb_share" ]; then
    chmod g-w,o-w "$hb_share" 2>/dev/null || true
  fi
}

gh_latest_tag() {
  local repo="$1"
  local url
  url="$(curl -fsSL -o /dev/null -w '%{url_effective}' "https://github.com/${repo}/releases/latest")"
  basename "$url"
}

install_linux_tar_bin() {
  local cmd_name="$1" url="$2" bin_name="${3:-$1}"
  local target_dir="$HOME/.local/bin"
  if has_cmd "$cmd_name" || [ -x "$target_dir/$cmd_name" ]; then
    ok "$cmd_name 已安装"
    return 0
  fi
  info "安装 $cmd_name → $target_dir"
  local tmp
  tmp="$(mktemp -d)"
  if curl -fsSL "$url" -o "$tmp/pkg.tar.gz" && tar -xzf "$tmp/pkg.tar.gz" -C "$tmp"; then
    local found
    found="$(find "$tmp" -type f -name "$bin_name" | head -n 1 || true)"
    if [ -n "$found" ]; then
      mkdir -p "$target_dir"
      cp "$found" "$target_dir/$cmd_name"
      chmod +x "$target_dir/$cmd_name"
      ok "$cmd_name 安装成功"
    else
      warn "$cmd_name 压缩包中未找到 $bin_name，跳过"
    fi
  else
    warn "$cmd_name 下载或解压失败: $url"
  fi
  rm -rf "$tmp"
}

install_linux_zip_bin() {
  local cmd_name="$1" url="$2" bin_name="${3:-$1}"
  local target_dir="$HOME/.local/bin"
  if has_cmd "$cmd_name" || [ -x "$target_dir/$cmd_name" ]; then
    ok "$cmd_name 已安装"
    return 0
  fi
  if ! has_cmd unzip; then
    warn "缺少 unzip，跳过 $cmd_name"
    return 0
  fi
  info "安装 $cmd_name → $target_dir"
  local tmp
  tmp="$(mktemp -d)"
  if curl -fsSL "$url" -o "$tmp/pkg.zip" && unzip -q "$tmp/pkg.zip" -d "$tmp"; then
    local found
    found="$(find "$tmp" -type f -name "$bin_name" | head -n 1 || true)"
    if [ -n "$found" ]; then
      mkdir -p "$target_dir"
      cp "$found" "$target_dir/$cmd_name"
      chmod +x "$target_dir/$cmd_name"
      ok "$cmd_name 安装成功"
    else
      warn "$cmd_name 压缩包中未找到 $bin_name，跳过"
    fi
  else
    warn "$cmd_name 下载或解压失败: $url"
  fi
  rm -rf "$tmp"
}

clone_zsh_plugin() {
  local name="$1" repo="$2"
  local dest="$HOME/.zsh/plugins/$name"
  if [ -d "$dest" ]; then
    ok "zsh 插件 $name 已存在"
  else
    mkdir -p "$HOME/.zsh/plugins"
    info "克隆 zsh 插件 $name"
    git clone --depth=1 "https://github.com/${repo}.git" "$dest" >/dev/null 2>&1 \
      && ok "zsh 插件 $name 安装成功" \
      || warn "克隆 $name 失败"
  fi
}

install_linux_deps() {
  header "安装 Linux 依赖（无需 sudo，安装至 ~/.local/bin 与 ~/.zsh/plugins）"

  if [ "$ARCH_NAME" != "x86_64" ]; then
    warn "当前架构 $ARCH_NAME 暂未配置自动二进制下载，将仅安装 Zsh 插件"
  else
    mkdir -p "$HOME/.local/bin"
    export PATH="$HOME/.local/bin:$PATH"

    install_linux_tar_bin starship "https://github.com/starship/starship/releases/latest/download/starship-x86_64-unknown-linux-musl.tar.gz"
    install_linux_tar_bin eza      "https://github.com/eza-community/eza/releases/latest/download/eza_x86_64-unknown-linux-musl.tar.gz"
    install_linux_tar_bin atuin    "https://github.com/atuinsh/atuin/releases/latest/download/atuin-x86_64-unknown-linux-musl.tar.gz"
    install_linux_zip_bin yazi     "https://github.com/sxyazi/yazi/releases/latest/download/yazi-x86_64-unknown-linux-musl.zip"

    local tag
    if ! has_cmd zoxide; then
      tag="$(gh_latest_tag ajeetdsouza/zoxide || true)"
      [ -n "$tag" ] && install_linux_tar_bin zoxide "https://github.com/ajeetdsouza/zoxide/releases/download/${tag}/zoxide-${tag#v}-x86_64-unknown-linux-musl.tar.gz"
    else ok "zoxide 已安装"; fi

    if ! has_cmd fzf; then
      tag="$(gh_latest_tag junegunn/fzf || true)"
      [ -n "$tag" ] && install_linux_tar_bin fzf "https://github.com/junegunn/fzf/releases/download/${tag}/fzf-${tag#v}-linux_amd64.tar.gz"
    else ok "fzf 已安装"; fi

    if ! has_cmd bat; then
      tag="$(gh_latest_tag sharkdp/bat || true)"
      [ -n "$tag" ] && install_linux_tar_bin bat "https://github.com/sharkdp/bat/releases/download/${tag}/bat-${tag}-x86_64-unknown-linux-musl.tar.gz"
    else ok "bat 已安装"; fi

    if ! has_cmd fd; then
      tag="$(gh_latest_tag sharkdp/fd || true)"
      [ -n "$tag" ] && install_linux_tar_bin fd "https://github.com/sharkdp/fd/releases/download/${tag}/fd-${tag}-x86_64-unknown-linux-musl.tar.gz"
    else ok "fd 已安装"; fi

    if ! has_cmd rg; then
      tag="$(gh_latest_tag BurntSushi/ripgrep || true)"
      [ -n "$tag" ] && install_linux_tar_bin rg "https://github.com/BurntSushi/ripgrep/releases/download/${tag}/ripgrep-${tag}-x86_64-unknown-linux-musl.tar.gz"
    else ok "rg 已安装"; fi

    if ! has_cmd delta; then
      tag="$(gh_latest_tag dandavison/delta || true)"
      [ -n "$tag" ] && install_linux_tar_bin delta "https://github.com/dandavison/delta/releases/download/${tag}/delta-${tag}-x86_64-unknown-linux-musl.tar.gz"
    else ok "delta 已安装"; fi

    if ! has_cmd lazygit; then
      tag="$(gh_latest_tag jesseduffield/lazygit || true)"
      [ -n "$tag" ] && install_linux_tar_bin lazygit "https://github.com/jesseduffield/lazygit/releases/download/${tag}/lazygit_${tag#v}_linux_x86_64.tar.gz"
    else ok "lazygit 已安装"; fi
  fi

  clone_zsh_plugin zsh-completions zsh-users/zsh-completions
  clone_zsh_plugin zsh-autosuggestions zsh-users/zsh-autosuggestions
  clone_zsh_plugin zsh-syntax-highlighting zsh-users/zsh-syntax-highlighting
}

backup_existing() {
  header "备份现有配置 → $BACKUP_DIR"

  local item rel
  for item in "${DEPLOY_ITEMS[@]}"; do
    rel="${item#*:}"
    backup_relpath "$rel"
  done
  backup_relpath ".zshrc"
}

deploy_configs() {
  header "部署配置（symlink）"

  local item src_rel dst_rel
  for item in "${DEPLOY_ITEMS[@]}"; do
    src_rel="${item%%:*}"
    dst_rel="${item#*:}"
    deploy_symlink "$SCRIPT_DIR/$src_rel" "$HOME/$dst_rel"
  done
}

patch_zshrc() {
  header "更新 ~/.zshrc"

  local zshrc="$HOME/.zshrc"
  [ -f "$zshrc" ] || touch "$zshrc"

  if grep -qF "# >>> steve-dotfiles >>>" "$zshrc"; then
    warn "检测到旧的 # >>> steve-dotfiles >>> 加载块，建议确认或清理以避免重复加载"
  fi

  if grep -qF "$ZSHRC_MARKER_BEGIN" "$zshrc"; then
    warn "$zshrc 中已存在 starter-shell 块，刷新指向当前仓库路径"
    remove_zshrc_block
  fi

  cat >> "$zshrc" <<EOF

$ZSHRC_MARKER_BEGIN
# 由 starter/shell/install.sh 自动维护；仓库更新后无需重新部署
[ -f "$SCRIPT_DIR/zsh/.zshrc" ] && source "$SCRIPT_DIR/zsh/.zshrc"
$ZSHRC_MARKER_END
EOF
  ok "已写入加载块到 $zshrc"
}

finale() {
  header "安装完成"
  printf '\n%s%s✓ starter/shell 配置就绪%s\n\n' "$c_green" "$c_bold" "$c_reset"
  printf '  1. 运行 %sexec zsh%s 或重连终端立即生效\n' "$c_cyan" "$c_reset"
  printf '  2. 本机私有配置（如内网别名、nvm、~/bin 等）建议放入 %s~/.zshrc.local%s\n' "$c_cyan" "$c_reset"
  printf '  3. 如需回滚还原: %s%s --uninstall%s\n\n' "$c_bold" "$0" "$c_reset"
}

main() {
  parse_args "$@"

  if $UNINSTALL; then
    do_uninstall
    exit 0
  fi

  preflight_checks

  if ! $FORCE; then
    printf "\n${c_bold}即将执行:${c_reset}\n"
    if ! $NO_BREW; then
      printf "  • 安装/校验 Shell 与常用 CLI 依赖\n"
    fi
    printf "  • 备份现有配置到 %s\n" "$BACKUP_DIR"
    printf "  • 通过 symlink 部署 Shell / Starship / Yazi / Lazygit 等配置\n"
    printf "  • 在 ~/.zshrc 追加 starter-shell 加载块\n\n"
    read -rp "继续? (y/N) " ans < /dev/tty
    [[ "$ans" =~ ^[Yy]$ ]] || die "已取消"
  fi

  if ! $NO_BREW; then
    if [ "$OS_NAME" = "Darwin" ]; then
      install_brew_deps
    else
      install_linux_deps
    fi
  fi
  backup_existing
  deploy_configs
  patch_zshrc
  finale
}

main "$@"

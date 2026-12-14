# ==============================================================================
# starter/shell Zsh 配置（由 shell/install.sh 通过 ~/.zshrc 加载）
# 个人或机器私有配置请放到 ~/.zshrc.local（会在文末自动加载）
# ==============================================================================

# ------------------------------------------------------------------------------
# Homebrew & 基础 PATH（兼容 Apple Silicon 与 Intel）
# ------------------------------------------------------------------------------
if [ -x /opt/homebrew/bin/brew ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /usr/local/bin/brew ]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

if [ -z "${HOMEBREW_PREFIX:-}" ]; then
  if [ -d /opt/homebrew ]; then
    HOMEBREW_PREFIX="/opt/homebrew"
  else
    HOMEBREW_PREFIX="/usr/local"
  fi
fi

typeset -U path PATH
[ -d "$HOME/bin" ] && path=("$HOME/bin" $path)
[ -d "$HOME/.local/bin" ] && path=("$HOME/.local/bin" $path)
export PATH

# ------------------------------------------------------------------------------
# 历史记录
# ------------------------------------------------------------------------------
HISTSIZE=100000
SAVEHIST=100000
HISTFILE="${HOME}/.zsh_history"
setopt share_history
setopt hist_ignore_all_dups
setopt hist_ignore_space
setopt hist_reduce_blanks
setopt inc_append_history

# ------------------------------------------------------------------------------
# 补全增强（zsh-completions + Docker CLI 等，必须在 compinit 之前加入 fpath）
# ------------------------------------------------------------------------------
[ -d "$HOMEBREW_PREFIX/share/zsh-completions" ] && fpath=("$HOMEBREW_PREFIX/share/zsh-completions" $fpath)
[ -d "$HOMEBREW_PREFIX/share/zsh/site-functions" ] && fpath=("$HOMEBREW_PREFIX/share/zsh/site-functions" $fpath)
[ -d "$HOME/.zsh/plugins/zsh-completions/src" ] && fpath=("$HOME/.zsh/plugins/zsh-completions/src" $fpath)
[ -d "$HOME/.docker/completions" ] && fpath=("$HOME/.docker/completions" $fpath)

autoload -Uz compinit && compinit -u
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}

# ------------------------------------------------------------------------------
# 工具初始化（均做 command -v 保护，缺失时不报错）
# ------------------------------------------------------------------------------
if command -v starship >/dev/null 2>&1; then
  eval "$(starship init zsh)"
fi

if command -v atuin >/dev/null 2>&1; then
  eval "$(atuin init zsh)"
  export ATUIN_SESSION_ID="$(atuin uuid 2>/dev/null || echo '')"
fi

if command -v fzf >/dev/null 2>&1; then
  fzf --zsh >/dev/null 2>&1 && source <(fzf --zsh)
  export FZF_DEFAULT_OPTS="--height 40% --layout=reverse --border \
--color=fg:#cdd6f4,bg:#1e1e2e,hl:#f38ba8 \
--color=fg+:#cdd6f4,bg+:#313244,hl+:#f38ba8 \
--color=info:#cba6f7,prompt:#cba6f7,pointer:#f5e0dc \
--color=marker:#a6e3a1,spinner:#a6e3a1,header:#a6e3a1"
  if command -v fd >/dev/null 2>&1; then
    export FZF_DEFAULT_COMMAND="fd --type f --hidden --follow --exclude .git"
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
  fi
  if command -v bat >/dev/null 2>&1; then
    export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:200 {}'"
  fi
fi

if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init zsh)"
fi

if command -v yazi >/dev/null 2>&1; then
  function y() {
    local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
    yazi "$@" --cwd-file="$tmp"
    if cwd="$(command cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
      builtin cd -- "$cwd"
    fi
    rm -f -- "$tmp"
  }
fi

if command -v tmux >/dev/null 2>&1; then
  function ta() {
    local session="${1:-main}"
    tmux new-session -A -s "$session"
  }
  alias tx="tmux"
  alias txl="tmux ls"
  alias txa="tmux attach"
fi

# ------------------------------------------------------------------------------
# Zsh 插件（优先 Homebrew，其次 ~/.zsh/plugins；syntax-highlighting 必须放在最后）
# ------------------------------------------------------------------------------
if [ -r "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]; then
  source "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
  bindkey '^F' autosuggest-accept
elif [ -r "$HOME/.zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh" ]; then
  source "$HOME/.zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh"
  bindkey '^F' autosuggest-accept
fi

# 单词间跳转（Option/Ctrl + 左右箭头）
bindkey '^[[1;5C' forward-word
bindkey '^[[1;5D' backward-word

# ------------------------------------------------------------------------------
# 别名与环境变量
# ------------------------------------------------------------------------------
if command -v eza >/dev/null 2>&1; then
  alias ls="eza --icons --group-directories-first"
  alias ll="eza -l --icons --sort=name --group-directories-first"
  alias la="eza -la --icons --sort=name --group-directories-first"
  alias lt="eza --tree --icons --level=2"
elif [[ "$OSTYPE" == darwin* ]]; then
  alias ls="ls -G"
  alias ll="ls -alFh"
  alias la="ls -A"
else
  alias ls="ls --color=auto"
  alias ll="ls -alFh --color=auto"
  alias la="ls -A --color=auto"
fi

if command -v bat >/dev/null 2>&1; then
  alias cat="bat --paging=never --style=plain"
  export BAT_THEME="Catppuccin Mocha"
fi

command -v batman >/dev/null 2>&1 && alias man="batman"
command -v btop >/dev/null 2>&1 && alias top="btop"
command -v lazygit >/dev/null 2>&1 && alias lg="lazygit"

if command -v nvim >/dev/null 2>&1; then
  alias vim="nvim"
  export EDITOR="nvim"
fi

alias ..="cd .."
alias ...="cd ../.."
alias ....="cd ../../.."
alias grep="grep --color=auto"
alias df="df -h"
alias du="du -h"
alias cls="clear"

# macOS 常用工具
if [[ "$OSTYPE" == darwin* ]]; then
  alias showfiles="defaults write com.apple.finder AppleShowAllFiles -bool true && killall Finder"
  alias hidefiles="defaults write com.apple.finder AppleShowAllFiles -bool false && killall Finder"
  alias flushdns="sudo dscacheutil -flushcache && sudo killall -HUP mDNSResponder"
fi

# Git 快捷别名
alias gs="git status -sb"
alias gl="git log --oneline --graph --decorate -20"
alias gd="git diff"
alias gp="git pull --rebase"

alias reload="source ~/.zshrc && echo 'zsh reloaded'"

# ------------------------------------------------------------------------------
# 本机私有配置（如 nvm / bun / 公司内网别名 / SSH 隧道等，不入仓库）
# ------------------------------------------------------------------------------
[ -f "$HOME/.zshrc.local" ] && source "$HOME/.zshrc.local"

# 官方建议 zsh-syntax-highlighting 作为最后一个加载的插件
if [ -r "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]; then
  source "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
elif [ -r "$HOME/.zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]; then
  source "$HOME/.zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
fi

# Akari zsh-syntax-highlighting 主题（必须在 zsh-syntax-highlighting 之后加载；可通过 AKARI_VARIANT=dawn 切换浅色）
_starter_zsh_dir="${${(%):-%x}:A:h}"
[ -r "$_starter_zsh_dir/themes/akari-zsh.plugin.zsh" ] && source "$_starter_zsh_dir/themes/akari-zsh.plugin.zsh"
unset _starter_zsh_dir

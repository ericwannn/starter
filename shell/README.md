# starter/shell

macOS / Linux 一套开箱即用的现代化终端与 Shell 环境配置（Ghostty + Zsh + Starship HyDE + Akari Theme + 常用 CLI 工具箱），采用 **symlink 部署 + 自动备份 + 一键卸载回滚**，可在多台机器间快速同步复现。

---

## 包含组件

| 工具 | 作用 | 配置文件 |
| :--- | :--- | :--- |
| **Ghostty** | GPU 加速终端，Tabs 融合标题栏、下拉 Quick Terminal（`Ctrl+\``）、`Cmd+Ctrl+3` 显隐、`Cmd+Shift+S` 调用 `sshpick` | [ghostty/config](./ghostty/config) |
| **Zsh + 插件** | 轻量无 Oh My Zsh 冗余：`zsh-completions`、`zsh-autosuggestions`、`zsh-syntax-highlighting`（Akari 配色），末尾自动加载 `~/.zshrc.local` | [zsh/.zshrc](./zsh/.zshrc) |
| **Starship** | 基于 `HyDE` 提示符定制：接入 Akari 调色板、自动识别系统图标与 SSH 主机名、显示完整路径、仅在激活虚拟环境（含 `uv`）时显示 Python | [starship/starship.toml](./starship/starship.toml) |
| **zoxide** | 智能目录跳转（`z foo` / `zi`） | 在 `zsh/.zshrc` 中初始化 |
| **Yazi** | Rust TUI 文件管理器（输入 `y` 退出后自动 `cd` 到浏览目录） | [yazi/](./yazi) |
| **Lazygit** | Git TUI 客户端（Akari Night 配色，附带 Dawn 备用主题，已适配 `screenMode` / `diffRenderers` + `delta`） | [lazygit/config.yml](./lazygit/config.yml) |
| **Atuin** | SQLite 历史命令全文搜索（`Ctrl+R`） | [atuin/config.toml](./atuin/config.toml) |
| **btop** | 系统资源监控（`top` 别名） | [btop/btop.conf](./btop/btop.conf) |
| **tmux** | 终端复用器（`C-a` 前缀、vim 风格切屏、`ta [name]` 快捷会话） | [tmux/tmux.conf](./tmux/tmux.conf) |
| **现代 CLI** | `eza`、`bat`、`fd`、`git-delta`、`fzf`、`neovim`、`ripgrep`、`uv`、`jq` | 由 `install.sh` 自动安装 |

---

## 目录结构

```text
shell/
├── install.sh              # 一键安装 / 卸载脚本
├── README.md               # 本说明
├── zsh/
│   ├── .zshrc              # 通用 Zsh 配置（支持 macOS & Linux）
│   └── themes/             # Akari zsh-syntax-highlighting 主题 (night / dawn)
├── starship/
│   └── starship.toml       # HyDE 提示符 + Akari 调色板
├── ghostty/
│   ├── config              # Ghostty 终端配置
│   └── themes/             # Akari Ghostty 主题 (akari-night / akari-dawn)
├── tmux/
│   ├── tmux.conf           # tmux 配置
│   ├── akari.tmux          # Akari tmux 主题入口
│   ├── akari-night.conf
│   └── akari-dawn.conf
├── atuin/
│   └── config.toml         # Atuin 历史搜索配置
├── yazi/
│   ├── init.toml
│   ├── keymap.toml
│   └── theme.toml
├── btop/
│   └── btop.conf
└── lazygit/
    └── config.yml
```

---

## 快速安装

```bash
cd ~/Projects/starter/shell
./install.sh
```

常用参数：
- `./install.sh --force`：跳过交互确认，适合自动化部署。
- `./install.sh --no-brew`：跳过 Homebrew 安装，只备份并部署配置文件与 `~/.zshrc` 软链接。
- `./install.sh --uninstall`：移除所有 symlink 与 `~/.zshrc` 中的 `# >>> starter-shell >>>` 块，并可恢复最近一次备份。

---

## 本机私有配置扩展（`~/.zshrc.local`）

仓库内的 [zsh/.zshrc](./zsh/.zshrc) 只保留通用可公开的配置；如果某台机器需要额外的环境配置（例如 `nvm`、`bun`、公司内网 SSH 别名或私人代理变量），直接写到 **`~/.zshrc.local`** 即可，Shell 启动时会自动加载，不会污染 Git 仓库。

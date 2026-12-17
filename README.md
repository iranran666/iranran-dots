# iranran-dots

个人多系统 / 多桌面环境 dotfiles 与声明式系统配置仓库。

> **核心软件源原则**：所有已被 NixOS 官方仓库收录的软件**一律优先使用官方 `nixpkgs` 原生包 / 模块**；仅对暂未收录进 `nixpkgs` 的极少数工具（当前仅 **Magpie** 与 **Orca**，以及 **dsh-tui** 社区插件）采用作者官方 Release Flake 或官方 AppImage。

---

## 一行命令免下载直装（推荐）

无需提前 `git clone` 或手动下载任何配置文件，在已装好基础 NixOS 的机器上直接执行以下任意一条命令即可启动交互式安装（退出后自动清理临时目录，本机零残留）：

### 方式一：`curl` 管道直装（通用，不依赖 `git`）

```bash
# 标准交互式安装
curl -fsSL https://raw.githubusercontent.com/iranran666/iranran-dots/master/install.sh | bash

# 启用国内镜像源加速（USTC/TUNA Nix 缓存 + SJTU Flathub）
curl -fsSL https://raw.githubusercontent.com/iranran666/iranran-dots/master/install.sh | bash -s -- --mirror

# 非交互一键采用全部默认配置 + 国内镜像源
curl -fsSL https://raw.githubusercontent.com/iranran666/iranran-dots/master/install.sh | bash -s -- --mirror --yes
```

### 方式二：NixOS 零依赖原生 `nix run`（即使未装 `curl` / `git` 也可用）

```bash
# 标准交互式安装
nix --extra-experimental-features 'nix-command flakes' run --no-write-lock-file 'https://github.com/iranran666/iranran-dots/archive/master.tar.gz'

# 附加参数示例（启用国内镜像源 / 非交互默认全选 / 预演模式）
nix --extra-experimental-features 'nix-command flakes' run --no-write-lock-file 'https://github.com/iranran666/iranran-dots/archive/master.tar.gz' -- --mirror --yes
nix --extra-experimental-features 'nix-command flakes' run --no-write-lock-file 'https://github.com/iranran666/iranran-dots/archive/master.tar.gz' -- --dry-run --yes
```

> **提示**：两种方式及内部 Flake 均采用归档直链 + `--no-write-lock-file`，免预生成 `flake.lock` 且不会触发 GitHub API 403 频率限制。

---

## 按用途分类的可选软件与来源清单

运行 `install.sh` 时，可选软件统一按**用途**分为 4 大类，支持交互式勾选、回车采用默认值，或通过命令行开关覆写：

### 1. 🌐 浏览器（Browsers）— 直接回车默认仅选 `firefox`

| 编号 / 名称 | 说明 | 软件来源 |
| --- | --- | --- |
| `[1] firefox` | Firefox（默认，原生 Wayland） | **官方 `nixpkgs`** (`programs.firefox`) |
| `[2] microsoft-edge` | Microsoft Edge（已注入 Wayland + Fcitx5 IME） | **官方 `nixpkgs`** (`pkgs.microsoft-edge`) |
| `[3] google-chrome` | Google Chrome（已注入 Wayland + Fcitx5 IME） | **官方 `nixpkgs`** (`pkgs.google-chrome`) |
| `[4] chromium` | Chromium（已注入 Wayland + Fcitx5 IME） | **官方 `nixpkgs`** (`pkgs.chromium`) |

### 2. 🤖 AI 编程与效率工具（AI & Agent Tools）— 直接回车默认全选

| 编号 / 名称 | 说明 | 软件来源 |
| --- | --- | --- |
| `[1] orca` | Orca AI Agent IDE（`orca-ide` / `orca-setup`，支持应用内自更新） | 上游官方 AppImage + **官方 `programs.appimage`**（`nixpkgs` 暂无） |
| `[2] claude-code` | Claude Code 终端 Agent（提供 `claude` 命令） | **官方 `nixpkgs`** (`pkgs.claude-code`) |
| `[3] codex` | OpenAI Codex 终端 Agent（提供 `codex` 命令） | **官方 `nixpkgs`** (`pkgs.codex`) |
| `[4] agy` | Google Antigravity CLI（提供 `agy` 命令） | **官方 `nixpkgs`** (`pkgs.antigravity-cli`) |
| `[5] dsh` | DeepSeek Harness 核心 + `dsh-tui` 终端插件 | 核心 **官方 `nixpkgs`** (`pkgs.deepseek-harness`) + 社区 TUI 插件 |
| `[6] magpie` | Magpie 多 AI 模型订阅与路由网关（桌面 GUI 版，免编译） | 作者官方 Flake `github:yetone/magpie-releases`（`nixpkgs` 暂无） |

### 3. 💻 开发工具与应用商店（Dev & App Store）— 直接回车默认全选

| 编号 / 名称 | 说明 | 软件来源 |
| --- | --- | --- |
| `[1] vscode` | Visual Studio Code（Wayland + Fcitx5 IME，自动初始化 `code-flags.conf`） | **官方 `nixpkgs`** (`pkgs.vscode`) |
| `[2] flatpak` | Flatpak 沙盒支持与 Flathub 仓库（启用镜像时切换 SJTU） | **官方 NixOS 模块** (`services.flatpak`) |
| `[3] bazaar` | Bazaar 现代 GTK4/Libadwaita 图形应用商店（勾选时自动启用 `flatpak`） | **官方 `nixpkgs`** (`pkgs.bazaar`) |

### 4. 💬 社交与游戏娱乐（Social & Gaming）— 直接回车默认全选

| 编号 / 名称 | 说明 | 软件来源 |
| --- | --- | --- |
| `[1] qq` | Linux QQ（Wayland + Fcitx5 IME） | **官方 `nixpkgs`** (`pkgs.qq`) |
| `[2] wechat` | Linux 微信（通过 `xwayland-satellite` 运行） | **官方 `nixpkgs`** (`pkgs.wechat`) |
| `[3] steam` | Steam 游戏平台（自动开启 32 位图形驱动与局域网传输端口） | **官方 NixOS 模块** (`programs.steam`) |

---

## 仓库目录规范

采用 `<系统>/<桌面环境方案>` 两级结构，根目录 `install.sh` 会自动识别系统并扫描可选桌面方案：

```text
iranran-dots/
├── .gitattributes                # 强制统一 LF 换行符
├── flake.nix                     # 根目录零依赖 Flake（支持归档直链 nix run --no-write-lock-file）
├── install.sh                    # 自动检测系统 & 支持远程管道自引导、4 大类软件菜单的一键部署脚本
├── README.md
└── nixos/
    └── dux-niri/                 # NixOS (nixos-unstable) + Niri + Dux 全家桶方案
        ├── DESCRIPTION           # install.sh 菜单简介
        ├── flake.nix             # Flake 入口（官方 nixpkgs + yetone/magpie-releases）
        ├── host.nix              # 主机参数（基础参数 + 4 大用途分类开关）
        ├── hardware-configuration.nix
        ├── configuration.nix     # 基础系统、PipeWire、中文字体、镜像源、核心 CLI 工具
        ├── modules/
        │   ├── dux-niri.nix      # Niri + Dux Shell/Files/Calendar/Search/Greeter/GOP + Polkit + kitty/fish
        │   ├── fcitx5-rime.nix   # Fcitx5 + 雾凇拼音 (rime-ice)，参考 shorin-dux-niri
        │   ├── ai.nix            # Claude Code、Codex、Agy、DeepSeek Harness (+dsh-tui)、Magpie、Orca
        │   └── apps.nix          # 可选浏览器、VS Code、Flatpak、Bazaar、QQ、WeChat、Steam
        └── config/
            ├── niri/config.kdl
            ├── kitty/kitty.conf  # kitty 默认启动 fish 交互式 Shell
            └── fcitx5/
                ├── rime/default.custom.yaml
                └── themes/Matugen/theme.conf
```

未来如需新增其他系统（如 `arch/`、`cachyos/`）或桌面方案（如 `nixos/hyprland/`），只需按 `<os>/<profile>/` 添加目录与 `DESCRIPTION` 文件即可被 `install.sh` 自动发现。

---

## 本地克隆运行与常用参数

如果你希望将仓库持久保存在本地再运行或自行定制修改：

```bash
git clone https://github.com/iranran666/iranran-dots.git ~/iranran-dots
cd ~/iranran-dots
chmod +x ./install.sh
./install.sh --dry-run --yes   # 预演检测与配置生成（不改写文件）
./install.sh                   # 交互式部署
```

常用命令行参数示例：

```bash
./install.sh --help
./install.sh --os nixos --de dux-niri --dry-run --yes
./install.sh --os nixos --de dux-niri --mirror --dry-run --yes
./install.sh --yes --browsers "firefox,chromium" --no-steam --no-wechat
./install.sh --repo iranran666/iranran-dots --branch master --dry-run --yes
```

脚本部署流程概览：
1. **系统与方案选择**：读取 `/etc/os-release` 识别 `nixos`，列出 `nixos/` 下的桌面方案（当前为 `dux-niri`）。
2. **硬件配置衔接**：检查并复制 `/etc/nixos/hardware-configuration.nix`（不存在时可协助运行 `sudo nixos-generate-config`）。
3. **主机参数与镜像源确认**：自动检测用户名、主机名、架构、时区、UEFI/BIOS 与 `stateVersion`；可选启用 USTC/TUNA Nix Binary Cache 与 SJTU Flathub 镜像。
4. **4 大用途分类软件选择**：依次选择浏览器、AI 编程工具、开发工具与应用商店、社交与游戏娱乐软件并写入 `host.nix`。
5. **Flake 安全重建**：在 Git 仓库中自动执行 `git add --intent-to-add` 防止 Flake 忽略新文件；在无 `.git` 的临时解压/只读拷贝环境中自动使用 `path:` 前缀确保 Nix Flakes 完整读取新生成的配置。
6. **非破坏性初始化**：保留已有用户配置与个人 Rime 词库，仅在缺失时初始化 `niri`、`kitty`、`fcitx5`、`code-flags.conf`，配置 Flathub 源，并按勾选情况引导运行 `dsh-setup` 与 `orca-setup`。

---

## 内置与可选核心组件说明

- **桌面与组件（全部来自官方 `nixpkgs`）**：`programs.niri`、`programs.dux-shell`（DMS）、`programs.dux-files`（`dfiles`，已接管 XDG FileChooser Portal）、`programs.dux-calendar`（`dcal`）、`programs.dux-search`（`dsearch`）、`services.displayManager.dux-greeter`、`pkgs.dux-gop`（`dgop`）、`kitty`（默认启动 `fish`，系统登录 Shell 保留 POSIX `bash`）、`xwayland-satellite`。
- **会话开机自启**：
  - `config/niri/config.kdl` 中通过 `spawn-at-startup` 启动 `fcitx5 -d --replace` 与 `wl-paste --watch cliphist store`。
  - `dms.service`、`dfiles.service`、`dcal.service`、`dsearch.service` 与图形 Polkit 提权代理（`polkit-gnome-authentication-agent-1`）由 NixOS `systemd.user.services` 绑定至 `graphical-session.target` 自动启动。
  - `xwayland-satellite` 在 `PATH` 中就绪，Niri 25.08+ 按需自动拉起，确保 Steam / WeChat 等 XWayland 窗口开箱即用。
- **中文输入法（官方 `nixpkgs`）**：`fcitx5`（`waylandFrontend = true`）+ `fcitx5-rime`（注入 `pkgs.rime-ice` 雾凇拼音），配置参考 `SHORiN-KiWATA/shorin-dux-niri`（竖排候选、滚轮翻页、`Super+空格` 与左右 `Shift` 切换、预置 Material 3 深色 `Matugen` 主题）。
- **AI 工具细节（`modules/ai.nix`）**：
  - **Claude Code / Codex / Antigravity CLI**：直接安装官方 `nixpkgs` 原生包 `pkgs.claude-code`、`pkgs.codex`、`pkgs.antigravity-cli`，开箱提供 `claude`、`codex`、`agy` 命令。
  - **DeepSeek Harness (`dsh` & `dsh-tui`)**：核心 `dsh` 直接使用官方 `nixpkgs` 原生包 `pkgs.deepseek-harness`（内置 NixOS 补丁、`nodejs_24`、`pnpm_11` 与 `bubblewrap`，不再需要 `npm install -g` 或全局 npm 前缀）；社区 `dsh-tui` 插件由轻量辅助脚本 `dsh-setup` / `dsh-tui` 通过官方 `dsh plugin --profile tui add` 按需注册到 `~/.dsh/profiles/tui`：
    ```bash
    export DEEPSEEK_API_KEY="sk-your-api-key"
    dsh                 # 直接运行官方原生 DeepSeek Harness CLI
    dsh-tui             # 首次自动运行 dsh-setup 注册 TUI 插件并启动
    dsh-setup --update  # 手动刷新/升级 tui profile 插件
    ```
  - **Magpie**：通过作者官方 Release Flake `github:yetone/magpie-releases` 仅安装桌面 GUI 版 `pkgs.magpie`（严禁与同名二进制的 `magpie-cli` 并存以免冲突），预签名二进制经 `autoPatchelfHook` 与 `webkitgtk_4_1` 包装，免源码编译。
  - **Orca AI Agent IDE**：通过 `programs.appimage` (`binfmt = true`) 在 `~/Applications/orca-linux.AppImage` 原生直跑，保留应用内自动更新；提供 `orca-setup`（下载并生成 `orca.desktop`）与 `orca-ide`（以 Wayland + Fcitx5 参数启动，按 `Super+Z` 搜索 `Orca` 亦可启动）。
- **代码编辑器、应用商店与社交/游戏（`modules/apps.nix`，全部来自官方 `nixpkgs`）**：
  - **VS Code**：`pkgs.vscode` 注入 Wayland + Fcitx5 IME 启动参数，并首次非破坏性写入 `~/.config/code-flags.conf`。
  - **Flatpak & Bazaar**：启用 `services.flatpak`、`xdg.portal`、`fonts.fontDir` 并安装 `pkgs.bazaar`（勾选 `bazaar` 时自动启用 `flatpak`）。
  - **QQ / WeChat / Steam**：QQ 注入 Wayland + Fcitx5 IME 参数；WeChat 通过 `xwayland-satellite` 运行；Steam 自动启用 `programs.steam` 与 32 位图形驱动。

---

## Niri 快捷键速查表

> **`Super + 空格` 专留给 Fcitx5 切换输入法**，Niri 中刻意不绑定 `Mod+Space`；也不引入会覆盖快捷键的 `dms/binds.kdl`。

| 快捷键 | 功能说明 | 对应动作 / 命令 |
| --- | --- | --- |
| `Super + 空格` | 切换输入法（Fcitx5 雾凇拼音） | Fcitx5 `TriggerKeys=Super+space`（另支持轻按左右 `Shift`） |
| `Super + Shift + /` | 打开按键教程 | `show-hotkey-overlay` |
| `Super + T` / `Super + Enter` | 打开终端 | `spawn "kitty"` |
| `Super + E` | 打开文件管理器 | `spawn "dfiles"` |
| `Super + Z` | 开始菜单 / 应用启动器 | `spawn "dms" "ipc" "call" "spotlight" "toggle"` |
| `Super + Q` | 关闭当前窗口 | `close-window` |
| `Super + R` / `Super + Shift + R` | 按预设正/反向切换列宽 | `switch-preset-column-width` / `-back` |
| `Super + F` | 最大化列 | `maximize-column` |
| `Super + Alt + F` | 全屏窗口 | `fullscreen-window` |
| `Super + G` / `Super + O` | 切换总览（Overview） | `toggle-overview`（总览中左键拖移窗口，滚轮上下切工作区） |
| `Super + Alt + A` / `Print` | 区域截图（`Ctrl+Print` 全屏 / `Alt+Print` 窗口） | `screenshot` |
| `Super + Alt + V` | 开关剪贴板历史 | `spawn "dms" "ipc" "call" "clipboard" "toggle"` |
| `Super + V` | 切换浮动窗口 | `toggle-window-floating` |
| `Super + N` | 切换浮动/平铺窗口聚焦 | `switch-focus-between-floating-and-tiling` |
| `Super + H` / `Super + L` | 左右切换聚焦（亦支持方向键） | `focus-column-left` / `focus-column-right` |
| `Super + U` / `Super + I` | 上下切换工作区（`U` 向下 / `I` 向上） | `focus-workspace-down` / `focus-workspace-up` |
| `Super + A` / `Super + D` | 向左/向右移动窗口或合并列 | `consume-or-expel-window-left` / `consume-or-expel-window-right` |
| `Super + 左键拖拽` | 移动窗口 | Niri 原生 `Mod` 拖拽行为 |
| `Super + 右键拖拽` | 调整窗口大小 | Niri 原生 `Mod` 拖拽行为 |
| `Super + 滚轮` | 左右切换聚焦 | `focus-column-left` / `focus-column-right`（`cooldown-ms=150`） |
| `Super + Shift + 滚轮` | 上下切换工作区 | `focus-workspace-up` / `focus-workspace-down`（`cooldown-ms=150`） |
| `Super + Alt + L` | 锁屏 | `spawn "dms" "ipc" "call" "lock" "lock"` |
| `Super + ,` | 打开 DMS 设置 | `spawn "dms" "ipc" "call" "settings" "focusOrToggle"` |
| `Super + Shift + E` | 退出 Niri 会话 | `quit` |
| 音量 / 亮度 / 媒体键 | 控制音量、麦克风、亮度与播放 | `dms ipc call audio / mic / brightness / mpris ...` |

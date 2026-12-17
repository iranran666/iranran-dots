# iranran-dots

个人多系统 / 多桌面环境 dotfiles 与声明式系统配置仓库。

## 仓库目录规范

采用 `<系统>/<桌面环境方案>` 两级结构，根目录 `install.sh` 会自动识别系统并扫描可选桌面方案：

```text
iranran-dots/
├── .gitattributes                # 强制统一 LF 换行符
├── install.sh                    # 自动检测系统 & 交互选择桌面方案/镜像/浏览器/常用软件的一键部署脚本
├── README.md
└── nixos/
    └── dux-niri/                 # NixOS (nixos-unstable) + Niri + Dux 全家桶方案
        ├── DESCRIPTION           # install.sh 菜单简介
        ├── flake.nix             # Flake 入口
        ├── host.nix              # 主机参数（用户、主机名、镜像源、浏览器、可选软件开关）
        ├── hardware-configuration.nix
        ├── configuration.nix     # 基础系统、PipeWire、中文字体、镜像源、VS Code (Wayland IME)
        ├── modules/
        │   ├── dux-niri.nix      # Niri + Dux Shell/Files/Calendar/Search/Greeter/GOP + Polkit + kitty/fish
        │   ├── fcitx5-rime.nix   # Fcitx5 + 雾凇拼音 (rime-ice)，参考 shorin-dux-niri
        │   ├── dsh.nix           # DeepSeek Harness (dsh) + dsh-tui 用户态可写前缀包装
        │   └── apps.nix          # 可选浏览器、Flatpak、Bazaar、Steam、QQ、WeChat、Orca (AppImage)
        └── config/
            ├── niri/config.kdl
            ├── kitty/kitty.conf  # kitty 默认启动 fish 交互式 Shell
            └── fcitx5/
                ├── rime/default.custom.yaml
                └── themes/Matugen/theme.conf
```

未来如需新增其他系统（如 `arch/`、`cachyos/`）或桌面方案（如 `nixos/hyprland/`），只需按 `<os>/<profile>/` 添加目录与 `DESCRIPTION` 文件即可被 `install.sh` 自动发现。

---

## 快速开始（NixOS）

适用场景：**已安装好基础 NixOS 系统**（具备网络与基础分区配置），在其上一键部署 Niri + Dux 桌面环境。

1. 克隆本仓库并进入根目录：
   ```bash
   git clone <your-repo-url> ~/iranran-dots
   cd ~/iranran-dots
   ```
2. 执行安装脚本（可先加 `--dry-run` 预演）：
   ```bash
   chmod +x ./install.sh
   ./install.sh --dry-run   # 可选：先预览检测与生成结果
   ./install.sh
   ```
3. 脚本会依次交互引导完成：
   - **系统与方案选择**：读取 `/etc/os-release` 识别 `nixos`，列出 `nixos/` 下的桌面方案（当前为 `dux-niri`）。
   - **硬件配置衔接**：检查并复制 `/etc/nixos/hardware-configuration.nix`（不存在时可协助运行 `sudo nixos-generate-config`）。
   - **主机参数确认**：自动检测当前用户名、主机名、架构、时区、UEFI/BIOS 引导模式与 `stateVersion`。
   - **国内镜像源可选开关**：可选择启用 USTC / TUNA Nix Binary Cache（保留 `https://cache.nixos.org` 兜底），并在**首次 `nixos-rebuild switch` 时直接附带 `--option extra-substituters`** 立即生效；若启用 Flatpak，也会自动将 Flathub 切换至 SJTU 国内镜像（`https://mirror.sjtu.edu.cn/flathub`）。
   - **浏览器交互选择（默认 `firefox`）**：支持单选或多选 `firefox`、`microsoft-edge`、`google-chrome`、`chromium`，全部适配 Niri Wayland 与 `fcitx5` 中文输入。
   - **常用软件交互选择（默认全选）**：支持全选（回车）、部分勾选或输入 `none` 跳过，包含 `flatpak`、`bazaar`、`steam`、`qq`、`wechat`、`orca`（亦可用 `--orca` / `--no-orca` 命令行覆写）。
   - **Flake 安全重建**：对 `hardware-configuration.nix` 与 `host.nix` 执行 `git add --intent-to-add` 防止 Flake 忽略未跟踪文件，随后确认运行 `sudo nixos-rebuild switch`。
   - **用户配置与工具初始化**：以**不覆盖已有用户配置与个人 Rime 词库**的方式初始化 `~/.config/niri/config.kdl`、`~/.config/kitty/kitty.conf`、`~/.local/share/fcitx5/rime/default.custom.yaml`、`~/.local/share/fcitx5/themes/Matugen/theme.conf`、`~/.config/code-flags.conf`，配置 Flathub 源，并询问是否立即运行 `dsh-setup` 与 `orca-setup`。
4. 完成后重启系统，即可进入 **Dux Greeter + Niri** 会话。

### 常用参数

```bash
./install.sh --help
./install.sh --os nixos --de dux-niri --dry-run
./install.sh --os nixos --de dux-niri --mirror --dry-run
./install.sh --os nixos --de dux-niri --no-orca --dry-run
```

---

## 内置与可选核心组件说明

- **桌面与组件（NixOS 原生模块）**：`programs.niri`、`programs.dux-shell`（DMS）、`programs.dux-files`（`dfiles`，已接管 XDG FileChooser Portal）、`programs.dux-calendar`（`dcal`）、`programs.dux-search`（`dsearch`）、`services.displayManager.dux-greeter`、`pkgs.dux-gop`（`dgop`）、`kitty`（默认启动 `fish`，系统登录 Shell 保留 POSIX `bash`）、`xwayland-satellite`。
- **会话开机自启**：
  - `config/niri/config.kdl` 中通过 `spawn-at-startup` 启动 `fcitx5 -d --replace` 与 `wl-paste --watch cliphist store`（文本与图片剪贴板监听）。
  - `dms.service`、`dfiles.service`、`dcal.service`、`dsearch.service` 与图形 Polkit 提权代理（`polkit-gnome-authentication-agent-1`）由 NixOS `systemd.user.services` 绑定至 `graphical-session.target` 自动启动，避免重复实例冲突。
  - `xwayland-satellite` 已安装在 `PATH` 中，Niri 25.08+ 按需自动拉起，确保 Steam / WeChat 等 XWayland 窗口开箱即用。
- **中文输入法**：`fcitx5`（`waylandFrontend = true`）+ `fcitx5-rime`（注入 `pkgs.rime-ice` 雾凇拼音），配置参考 `SHORiN-KiWATA/shorin-dux-niri`（竖排候选、滚轮翻页、`Super+空格` 与左右 `Shift` 切换、预置 Material 3 深色 `Matugen` 主题，避免缺失主题回退异常）。
- **代码编辑器**：开启 `nixpkgs.config.allowUnfree = true` 并预装 `pkgs.vscode`，默认注入 `--ozone-platform-hint=auto --enable-wayland-ime --wayland-text-input-version=3`（同时初始化 `~/.config/code-flags.conf`），在 Niri Wayland 下原生支持 Fcitx5 中文输入。
- **可选浏览器与常用软件（`modules/apps.nix`）**：
  - **浏览器**：默认 `firefox`；可选 `microsoft-edge`、`google-chrome`、`chromium`（均已注入 Wayland + Fcitx5 IME 启动参数）。
  - **Flatpak & Bazaar**：启用 `services.flatpak`、`xdg.portal` 与 `fonts.fontDir`；安装现代 Flathub GTK4/Libadwaita 应用商店 **`pkgs.bazaar`**（GNOME Circle / Kolunmi Bazaar，非 GNU `bzr`），勾选 `bazaar` 时自动启用 `flatpak` 并在脚本中自动添加 Flathub 源（若缺失原生包自动回退至 `flatpak install flathub io.github.kolunmi.Bazaar`）。
  - **Steam / QQ / WeChat**：Steam 自动启用 `programs.steam`（含 Remote Play 与局域网传输防火墙端口）及 32 位图形驱动 `hardware.graphics.enable32Bit = true`；QQ 已注入 Wayland + Fcitx5 IME 参数；WeChat 通过 `xwayland-satellite` 运行。
  - **Orca AI Agent IDE（`stablyai/orca`，AppImage 原生直跑 + 应用内自更新）**：
    - 开启 `enableOrca = true` 后自动配置 `programs.appimage`（`enable = true`、`binfmt = true`，并通过 `appimage-run.override` 补充 `libsecret`、`libnotify`、`xdg-utils`、`wl-clipboard`、`git`、`openssh`、`python3` 运行依赖）。
    - AppImage 安装于用户可写目录 `~/Applications/orca-linux.AppImage`，因此 **Orca 内置自动更新可直接覆盖升级**，不受 NixOS `/nix/store` 只读限制。
    - 系统提供 `orca-setup` 与 `orca-ide` 两个辅助命令（刻意命名为 `orca-ide` 以避免与 Linux `orca` 屏幕阅读器及 Orca 内部终端会话 CLI 冲突）：
      ```bash
      # 下载最新官方 AppImage（自动匹配 x86_64 / aarch64）、提取图标并生成桌面快捷方式
      orca-setup

      # 终端启动 Orca（自动注入 Wayland 窗口装饰与 Fcitx5 中文输入法参数；缺失时自动调用 orca-setup）
      orca-ide
      ```
    - 生成 `~/.local/share/applications/orca.desktop` 后，按下 **`Super + Z`** 打开 Dux Shell 开始菜单，直接搜索 **`Orca`** 即可图形化启动。
- **DeepSeek Harness (`dsh` & `dsh-tui`)**：
  - 系统预装 `nodejs_24`、`pnpm` 及原生模块编译工具链，并将全局 npm 前缀设为可写用户目录 `~/.local/share/npm-global`（规避 NixOS `/nix/store` 只读限制）。
  - 系统提供 `dsh-setup`、`dsh`、`dsh-tui` 命令：
    ```bash
    # 手动安装或升级 @deepseek-ai/dsh@next 与 @dsh-tui/dsh-tui
    dsh-setup
    dsh-setup --update

    # 配置 DeepSeek API Key（也可写入 ~/.dsh/.env 或在 Web UI 中配置）
    export DEEPSEEK_API_KEY="sk-your-api-key"
    # 可选：自定义兼容端点
    # export DEEPSEEK_BASE_URL="https://api.deepseek.com/v1"

    # 启动 CLI / TUI
    dsh
    dsh-tui
    ```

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

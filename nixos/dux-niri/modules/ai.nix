# AI 编程与效率工具模块（由 host.nix 中的 enableOrca / enableClaudeCode / enableCodex / enableAgy / enableDsh / enableMagpie 控制）
#
# 软件来源策略（严格遵循“官方 nixpkgs 优先”原则）：
#   1. 官方 nixpkgs 原生包（nixos-unstable）：
#      - pkgs.claude-code      -> Claude Code 终端 Agent（提供 claude 命令）
#      - pkgs.codex            -> OpenAI Codex 终端 Agent（提供 codex 命令）
#      - pkgs.antigravity-cli  -> Google Antigravity CLI（提供 agy 命令，依赖 allowUnfree = true）
#      - pkgs.deepseek-harness -> DeepSeek Harness 核心（原生 /bin/dsh，内置 NixOS 补丁、nodejs_24、pnpm_11 与 bubblewrap）
#   2. 暂未收录于 nixpkgs，采用上游官方发布渠道的软件（共 2 项）：
#      - Magpie (yetone/magpie)：作者官方 Release Flake `github:yetone/magpie-releases`（预签名二进制，免源码编译）
#      - Orca (stablyai/orca)：官方 GitHub Releases AppImage + NixOS `programs.appimage` (`binfmt = true`)，保留应用内自更新
#      - dsh-tui：DeepSeek Harness 社区 TUI 插件，由官方 `/bin/dsh plugin` 按需注册到用户目录 `~/.dsh/profiles/tui`
{
  config,
  lib,
  pkgs,
  inputs,
  host,
  ...
}:
let
  apps = host.apps or { };

  # 从 host.nix 读取各项 AI 工具开关（默认全部开启）
  enableOrca = host.enableOrca or (apps.orca or true);
  enableClaudeCode = host.enableClaudeCode or true;
  enableCodex = host.enableCodex or true;
  enableAgy = host.enableAgy or true;
  enableDsh = host.enableDsh or true;
  enableMagpie = host.enableMagpie or true;

  # ---------------------------------------------------------------------------
  # 1. DeepSeek Harness (dsh + dsh-tui) 轻量辅助命令
  #    核心 `dsh` 直接由官方 nixpkgs 的 `pkgs.deepseek-harness` 提供，不再需要
  #    npm 全局安装或 NPM_CONFIG_PREFIX；此处仅保留用于注册社区 `dsh-tui` 插件的辅助脚本。
  # ---------------------------------------------------------------------------
  dshBin = "${pkgs.deepseek-harness}/bin/dsh";

  dshSetup = pkgs.writeShellScriptBin "dsh-setup" ''
    set -euo pipefail

    if [ "''${1:-}" = "-h" ] || [ "''${1:-}" = "--help" ]; then
      cat <<'EOF'
用法: dsh-setup [--update | -u]

功能:
  调用官方 nixpkgs 原生安装的 DeepSeek Harness (dsh)，将社区终端界面插件
  (@dsh-tui/dsh-tui) 安装并注册到 ~/.dsh/profiles/tui。
  若上游包名处于迁移过渡期导致主包名安装失败，会自动尝试回退至
  @deepseek-harness-tui/dsh-tui。

选项:
  -u, --update   强制重新安装/升级 tui 配置档案插件
  -h, --help     显示此帮助信息
EOF
      exit 0
    fi

    FORCE_UPDATE=0
    if [ "''${1:-}" = "--update" ] || [ "''${1:-}" = "-u" ]; then
      FORCE_UPDATE=1
    fi

    DSH_HOME_DIR="''${DSH_HOME:-$HOME/.dsh}"
    TUI_PROFILE_DIR="$DSH_HOME_DIR/profiles/tui"
    TUI_PKG_JSON="$TUI_PROFILE_DIR/package.json"

    has_tui_plugin() {
      [ -r "$TUI_PKG_JSON" ] && ${pkgs.gnugrep}/bin/grep -Eq '@(dsh-tui|deepseek-harness-tui)/dsh-tui' "$TUI_PKG_JSON"
    }

    if [ "$FORCE_UPDATE" -eq 0 ] && has_tui_plugin; then
      echo "[dsh-setup] dsh-tui 插件已注册于 $TUI_PROFILE_DIR（如需强制更新请运行 dsh-setup --update）。"
      echo "[dsh-setup] 提示：设置 DEEPSEEK_API_KEY 后可直接运行 dsh 或 dsh-tui。"
      exit 0
    fi

    echo "[dsh-setup] 正在使用官方 dsh (${dshBin}) 为 tui profile 注册 @dsh-tui/dsh-tui 插件..."
    if "${dshBin}" plugin --profile tui add @dsh-tui/dsh-tui; then
      echo "[dsh-setup] 已成功注册 @dsh-tui/dsh-tui 到 $TUI_PROFILE_DIR。"
    else
      echo "[dsh-setup] 警告：安装 @dsh-tui/dsh-tui 失败，尝试回退至 @deepseek-harness-tui/dsh-tui ..." >&2
      if "${dshBin}" plugin --profile tui add @deepseek-harness-tui/dsh-tui; then
        echo "[dsh-setup] 已成功通过回退包名注册 @deepseek-harness-tui/dsh-tui 到 $TUI_PROFILE_DIR。"
      else
        echo "[dsh-setup] 错误：未能自动注册 dsh-tui 插件（已尝试 @dsh-tui/dsh-tui 与 @deepseek-harness-tui/dsh-tui）。" >&2
        echo "[dsh-setup] 请检查网络连接后手动重试：" >&2
        echo "  dsh plugin --profile tui add @dsh-tui/dsh-tui" >&2
        echo "  或: dsh plugin --profile tui add @deepseek-harness-tui/dsh-tui" >&2
        exit 1
      fi
    fi

    echo "[dsh-setup] 初始化完成！设置 DEEPSEEK_API_KEY 后即可直接运行 dsh 或 dsh-tui。"
  '';

  # `dsh-tui` 快捷启动包装器：首次缺失 tui profile 时自动触发 dsh-setup，再透传参数启动官方 dsh
  dshTuiWrapper = pkgs.writeShellScriptBin "dsh-tui" ''
    set -euo pipefail

    DSH_HOME_DIR="''${DSH_HOME:-$HOME/.dsh}"
    TUI_PROFILE_DIR="$DSH_HOME_DIR/profiles/tui"
    TUI_PKG_JSON="$TUI_PROFILE_DIR/package.json"

    if [ ! -d "$TUI_PROFILE_DIR" ] || ! ${pkgs.gnugrep}/bin/grep -Eq '@(dsh-tui|deepseek-harness-tui)/dsh-tui' "$TUI_PKG_JSON" 2>/dev/null; then
      echo "[dsh-tui] 首次运行：未检测到 tui 配置档案，正在自动运行 dsh-setup 注册插件..." >&2
      ${dshSetup}/bin/dsh-setup
    fi

    exec "${dshBin}" --profile tui "$@"
  '';

  # ---------------------------------------------------------------------------
  # 2. Orca AI Agent IDE (stablyai/orca) 官方 AppImage 安装与启动命令
  #    因 nixpkgs 暂无 orca-ide 且用户希望保留应用内自动更新，保持 AppImage 存放在
  #    用户可写目录 ~/Applications/orca-linux.AppImage。
  # ---------------------------------------------------------------------------
  orcaSetup = pkgs.writeShellScriptBin "orca-setup" ''
    set -euo pipefail

    if [ "''${1:-}" = "-h" ] || [ "''${1:-}" = "--help" ]; then
      cat <<'EOF'
用法: orca-setup

功能:
  1. 根据当前 CPU 架构自动从 GitHub Releases 下载最新官方 Orca AppImage
     (x86_64: orca-linux.AppImage / aarch64: orca-linux-arm64.AppImage)。
  2. 采用临时文件 (.part) 原子替换写入 ~/Applications/orca-linux.AppImage，
     因为位于用户可写目录，Orca 应用内自动更新可直接覆盖升级。
  3. 尝试从 AppImage 提取应用图标，并生成 ~/.local/share/applications/orca.desktop，
     使按下 Super+Z 在 Dux Shell 开始菜单即可搜索 Orca 启动。
EOF
      exit 0
    fi

    # 1. 根据当前系统架构匹配官方永久最新直链
    ARCH="$(${pkgs.coreutils}/bin/uname -m)"
    case "$ARCH" in
      x86_64|amd64)
        ASSET_NAME="orca-linux.AppImage"
        ;;
      aarch64|arm64)
        ASSET_NAME="orca-linux-arm64.AppImage"
        ;;
      *)
        echo "[orca-setup] 错误：暂不支持当前 CPU 架构: $ARCH" >&2
        exit 1
        ;;
    esac

    DOWNLOAD_URL="https://github.com/stablyai/orca/releases/latest/download/$ASSET_NAME"
    APP_DIR="$HOME/Applications"
    APP_PATH="$APP_DIR/orca-linux.AppImage"
    TMP_FILE="$APP_DIR/orca-linux.AppImage.part"
    DESKTOP_DIR="$HOME/.local/share/applications"
    DESKTOP_FILE="$DESKTOP_DIR/orca.desktop"
    ICON_DIR="$HOME/.local/share/icons"
    EXTRACT_DIR=""

    # 异常退出或中断时清理临时下载文件与解包目录，防止残留损坏文件
    cleanup() {
      ${pkgs.coreutils}/bin/rm -f "$TMP_FILE"
      if [ -n "$EXTRACT_DIR" ] && [ -d "$EXTRACT_DIR" ]; then
        ${pkgs.coreutils}/bin/rm -rf "$EXTRACT_DIR"
      fi
    }
    trap cleanup EXIT

    ${pkgs.coreutils}/bin/mkdir -p "$APP_DIR" "$DESKTOP_DIR" "$ICON_DIR"

    # 2. 先下载至 .part 临时文件再原子重命名为最终路径并赋予可执行权限
    echo "[orca-setup] 正在下载最新 Orca AppImage ($ARCH)..."
    echo "[orca-setup] 下载地址: $DOWNLOAD_URL"
    ${pkgs.curl}/bin/curl -fL --retry 3 --connect-timeout 15 --progress-bar -o "$TMP_FILE" "$DOWNLOAD_URL"

    if [ ! -s "$TMP_FILE" ]; then
      echo "[orca-setup] 错误：下载得到的文件为空，已取消更新。" >&2
      exit 1
    fi

    ${pkgs.coreutils}/bin/chmod +x "$TMP_FILE"
    ${pkgs.coreutils}/bin/mv -f "$TMP_FILE" "$APP_PATH"
    echo "[orca-setup] 已就绪: $APP_PATH"

    # 3. 尝试从 Type 2 AppImage 的 SquashFS 段中静默提取图标（不运行 Electron，不依赖 FUSE）
    ICON_VALUE="applications-development"
    SQUASH_OFFSET="$(${pkgs.python3}/bin/python3 -c '
import struct, sys
path = sys.argv[1]
try:
    with open(path, "rb") as f:
        hdr = f.read(64)
        if len(hdr) == 64 and hdr[:4] == b"\x7fELF" and hdr[4] == 2 and hdr[5] == 1:
            e_shoff = struct.unpack_from("<Q", hdr, 40)[0]
            e_shentsize = struct.unpack_from("<H", hdr, 58)[0]
            e_shnum = struct.unpack_from("<H", hdr, 60)[0]
            offset = e_shoff + e_shentsize * e_shnum
            f.seek(offset)
            if f.read(4) == b"hsqs":
                print(offset)
except Exception:
    pass
' "$APP_PATH" 2>/dev/null || true)"

    if [ -n "$SQUASH_OFFSET" ]; then
      EXTRACT_DIR="$(${pkgs.coreutils}/bin/mktemp -d)"
      ${pkgs.squashfsTools}/bin/unsquashfs -q -no-xattrs -o "$SQUASH_OFFSET" -d "$EXTRACT_DIR/root" "$APP_PATH" \
        '.DirIcon' '*.png' '*.svg' 'usr/share/icons' >/dev/null 2>&1 || true

      FOUND_ICON=""
      if [ -f "$EXTRACT_DIR/root/.DirIcon" ]; then
        FOUND_ICON="$EXTRACT_DIR/root/.DirIcon"
      else
        # 优先选取体积最大的 png 或 svg 图标文件（通常为 512x512 / 256x256 高清图标）
        FOUND_ICON="$(${pkgs.findutils}/bin/find "$EXTRACT_DIR/root" -type f \( -iname '*.png' -o -iname '*.svg' \) -printf '%s %p\n' 2>/dev/null | ${pkgs.coreutils}/bin/sort -rn | ${pkgs.coreutils}/bin/head -n 1 | ${pkgs.coreutils}/bin/cut -d' ' -f2- || true)"
      fi

      if [ -n "$FOUND_ICON" ] && [ -f "$FOUND_ICON" ]; then
        RESOLVED_ICON="$(${pkgs.coreutils}/bin/readlink -f "$FOUND_ICON" 2>/dev/null || printf '%s' "$FOUND_ICON")"
        ICON_EXT="png"
        case "$RESOLVED_ICON" in
          *.svg|*.SVG) ICON_EXT="svg" ;;
        esac
        TARGET_ICON="$ICON_DIR/orca.$ICON_EXT"
        if ${pkgs.coreutils}/bin/cp -L "$FOUND_ICON" "$TARGET_ICON" 2>/dev/null; then
          ICON_VALUE="$TARGET_ICON"
          echo "[orca-setup] 已提取应用图标: $TARGET_ICON"
        fi
      fi
    fi

    # 4. 生成 XDG 桌面启动项，供 Super+Z (Dux Shell 开始菜单) 检索并调用 orca-ide 启动
    cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=Orca
GenericName=AI Agent IDE
Comment=Orca AI Agent IDE (AppImage)
Exec=orca-ide %U
Icon=$ICON_VALUE
Terminal=false
Categories=Development;IDE;
Keywords=Orca;AI;Agent;IDE;Code;
StartupWMClass=Orca
EOF

    ${pkgs.desktop-file-utils}/bin/update-desktop-database "$DESKTOP_DIR" >/dev/null 2>&1 || true
    echo "[orca-setup] 已生成桌面启动项: $DESKTOP_FILE"
    echo "[orca-setup] 完成！可按 Super+Z 搜索 Orca，或在终端执行 orca-ide 启动。"
  '';

  # Orca 启动包装器：刻意命名为 `orca-ide`，避免与 Linux 屏幕阅读器 `orca`
  # 或 Orca 内部终端注入的会话 CLI 发生命令冲突
  orcaIde = pkgs.writeShellScriptBin "orca-ide" ''
    set -euo pipefail

    APP_PATH="$HOME/Applications/orca-linux.AppImage"

    # 若本地尚未下载 AppImage，自动提示并调用 orca-setup 拉取最新版
    if [ ! -x "$APP_PATH" ]; then
      echo "[orca-ide] 未检测到 $APP_PATH，正在自动调用 orca-setup 下载最新版 Orca AppImage..." >&2
      if ! ${orcaSetup}/bin/orca-setup; then
        echo "[orca-ide] 自动下载失败，请检查网络连接后在终端手动执行 orca-setup。" >&2
        ${pkgs.libnotify}/bin/notify-send "Orca 启动失败" "未能自动下载 orca-linux.AppImage，请联网后在终端执行 orca-setup。" 2>/dev/null || true
        exit 1
      fi
    fi

    # 通过 NixOS programs.appimage (binfmt_misc) 直接执行 AppImage，
    # 并注入 Wayland 原生窗口装饰与 Fcitx5 雾凇拼音中文输入法支持参数
    exec "$APP_PATH" \
      --ozone-platform-hint=auto \
      --enable-features=WaylandWindowDecorations \
      --enable-wayland-ime \
      "$@"
  '';
in
{
  # 通过 overlay 引入上游官方 yetone/magpie-releases Flake（提供 pkgs.magpie 与 pkgs.magpie-cli）
  nixpkgs.overlays = lib.optional (inputs ? magpie) inputs.magpie.overlays.default;

  # AppImage 原生直跑支持（供 Orca AI Agent IDE 等 AppImage 应用直接使用，保留应用内自动更新能力）
  programs.appimage = lib.mkIf enableOrca {
    enable = true;
    binfmt = true;
    package = pkgs.appimage-run.override {
      extraPkgs =
        pkgs: with pkgs; [
          libsecret
          libnotify
          xdg-utils
          wl-clipboard
          git
          openssh
          python3
        ];
    };
  };

  # 按 host.nix 开关安装各类 AI 编程与效率工具
  environment.systemPackages =
    # [官方 nixpkgs] Claude Code 终端 Agent（提供 claude 命令）
    lib.optional enableClaudeCode pkgs.claude-code
    # [官方 nixpkgs] OpenAI Codex 终端 Agent（提供 codex 命令）
    ++ lib.optional enableCodex pkgs.codex
    # [官方 nixpkgs] Google Antigravity CLI（提供 agy 命令，由 allowUnfree = true 放行）
    ++ lib.optional enableAgy pkgs.antigravity-cli
    # [官方 nixpkgs] DeepSeek Harness 核心原生包（提供 /bin/dsh）+ 轻量 dsh-tui 插件辅助脚本
    ++ lib.optionals enableDsh [
      pkgs.deepseek-harness
      dshSetup
      dshTuiWrapper
    ]
    # [作者官方 Flake yetone/magpie-releases] Magpie 桌面 GUI 版（预签名二进制 + autoPatchelfHook + webkitgtk_4_1）
    # 严禁与 pkgs.magpie-cli 同时安装：两者二进制名均为 /bin/magpie，并存会导致 Nix profile 冲突！
    ++ lib.optional (enableMagpie && (inputs ? magpie)) pkgs.magpie
    # [官方 AppImage] Orca AI Agent IDE 辅助命令（orca-setup 下载与生成桌面项；orca-ide 以 Wayland+Fcitx5 启动）
    ++ lib.optionals enableOrca [
      orcaSetup
      orcaIde
    ];
}

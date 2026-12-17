# 可选浏览器与常用桌面软件模块（由 host.nix 中的 browsers、apps 与 enableOrca 字段控制）
{
  config,
  lib,
  pkgs,
  host,
  ...
}:
let
  # 读取选定的浏览器列表（默认仅包含 firefox）与常用软件开关（默认全开）
  browsers = host.browsers or [ "firefox" ];
  apps = host.apps or { };

  enableFirefox = builtins.elem "firefox" browsers;
  enableEdge = builtins.elem "microsoft-edge" browsers;
  enableChrome = builtins.elem "google-chrome" browsers;
  enableChromium = builtins.elem "chromium" browsers;

  enableBazaar = apps.bazaar or true;
  # Bazaar 是 Flathub 图形应用商店，勾选 Bazaar 时自动确保 Flatpak 服务同步开启
  enableFlatpak = (apps.flatpak or true) || enableBazaar;
  enableSteam = apps.steam or true;
  enableQQ = apps.qq or true;
  enableWechat = apps.wechat or true;
  # 默认开启 Orca（优先读取 host.enableOrca，同时兼容 host.apps.orca）
  enableOrca = host.enableOrca or (apps.orca or true);

  # 为 Chromium/Electron 系应用统一注入 Wayland 原生渲染与 Fcitx5 text-input-v3 参数
  waylandImeArgs = "--ozone-platform-hint=auto --enable-wayland-ime --wayland-text-input-version=3";

  # Orca 安装/更新辅助命令：下载官方最新版 AppImage 至用户可写目录 ~/Applications，
  # 尝试提取应用图标并生成 ~/.local/share/applications/orca.desktop（供 Super+Z Dux Shell 开始菜单检索启动）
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
  # Firefox 浏览器（Niri 下原生支持 Wayland 与 Fcitx5 中文输入）
  programs.firefox.enable = enableFirefox;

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

  # Flatpak 沙盒应用支持：同时启用 XDG Desktop Portal 与系统字体目录映射，防止沙盒内中文缺失
  services.flatpak.enable = enableFlatpak;
  xdg.portal.enable = lib.mkIf enableFlatpak (lib.mkDefault true);
  fonts.fontDir.enable = lib.mkIf enableFlatpak true;

  # Steam 游戏平台：开放 Remote Play、专用服务器与局域网游戏传输所需防火墙端口
  # （XWayland 兼容层 xwayland-satellite 已在 dux-niri.nix 中预装）
  programs.steam = lib.mkIf enableSteam {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
    localNetworkGameTransfers.openFirewall = true;
  };

  # 为 Steam 及 32 位游戏/Wine 启用 32 位 OpenGL/Vulkan 图形加速支持
  hardware.graphics = lib.mkIf enableSteam {
    enable = true;
    enable32Bit = true;
  };

  # 按 host.nix 勾选结果安装对应浏览器与常用软件
  environment.systemPackages =
    lib.optional enableEdge (
      pkgs.microsoft-edge.override {
        commandLineArgs = waylandImeArgs;
      }
    )
    ++ lib.optional enableChrome (
      pkgs.google-chrome.override {
        commandLineArgs = waylandImeArgs;
      }
    )
    ++ lib.optional enableChromium (
      pkgs.chromium.override {
        commandLineArgs = waylandImeArgs;
      }
    )
    # 现代 GTK4/Libadwaita Flathub 图形应用商店（GNOME Circle / Kolunmi Bazaar，非 GNU bzr）
    ++ lib.optional enableBazaar pkgs.bazaar
    # Linux QQ（Electron 应用，注入 Wayland + Fcitx5 参数以支持中文输入）
    ++ lib.optional enableQQ (
      pkgs.qq.override {
        commandLineArgs = waylandImeArgs;
      }
    )
    # Linux 微信（通过 xwayland-satellite 与 XMODIFIERS=@im=fcitx 运行）
    ++ lib.optional enableWechat pkgs.wechat
    # Orca AI Agent IDE 辅助命令（orca-setup 下载 AppImage 与生成桌面项；orca-ide 以 Wayland+Fcitx5 启动）
    ++ lib.optionals enableOrca [
      orcaSetup
      orcaIde
    ];
}

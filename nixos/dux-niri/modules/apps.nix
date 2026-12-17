# 可选浏览器、开发工具与应用商店、社交与游戏娱乐模块
# （全部软件包均直接采用官方 nixpkgs 原生包 / NixOS 官方模块，由 host.nix 中的 browsers 与 apps 字段控制）
{
  config,
  lib,
  pkgs,
  host,
  ...
}:
let
  username = host.username or "iranran";
  userHome = "/home/${username}";

  # 1. 浏览器（Browsers，默认仅选 firefox）
  browsers = host.browsers or [ "firefox" ];
  enableFirefox = builtins.elem "firefox" browsers;
  enableEdge = builtins.elem "microsoft-edge" browsers;
  enableChrome = builtins.elem "google-chrome" browsers;
  enableChromium = builtins.elem "chromium" browsers;

  # 3. 开发工具与应用商店 & 4. 社交与游戏娱乐（默认全开）
  apps = host.apps or { };
  enableVscode = apps.vscode or true;
  enableBazaar = apps.bazaar or true;
  # Bazaar 是 Flathub 图形应用商店，勾选 Bazaar 时自动确保 Flatpak 服务同步开启
  enableFlatpak = (apps.flatpak or true) || enableBazaar;
  enableQQ = apps.qq or true;
  enableWechat = apps.wechat or true;
  enableSteam = apps.steam or true;

  # 为 Chromium/Electron 系应用统一注入 Wayland 原生渲染与 Fcitx5 text-input-v3 参数
  waylandImeArgs = "--ozone-platform-hint=auto --enable-wayland-ime --wayland-text-input-version=3";

  # [官方 nixpkgs] VS Code 注入 Wayland 原生渲染与 Fcitx5 中文输入法启动参数
  vscodeWayland = pkgs.vscode.override {
    commandLineArgs = waylandImeArgs;
  };

  # 用于首次初始化 ~/.config/code-flags.conf 的模板文件，确保各种方式启动 VS Code 均支持 Wayland 输入法
  codeFlagsFile = pkgs.writeText "code-flags.conf" ''
    --ozone-platform-hint=auto
    --enable-wayland-ime
    --wayland-text-input-version=3
  '';
in
{
  # [官方 nixpkgs] Firefox 浏览器（Niri 下原生支持 Wayland 与 Fcitx5 中文输入）
  programs.firefox.enable = enableFirefox;

  # [官方 NixOS 模块] Flatpak 沙盒应用支持：同时启用 XDG Desktop Portal 与系统字体目录映射，防止沙盒内中文缺失
  services.flatpak.enable = enableFlatpak;
  xdg.portal.enable = lib.mkIf enableFlatpak (lib.mkDefault true);
  fonts.fontDir.enable = lib.mkIf enableFlatpak true;

  # [官方 NixOS 模块] Steam 游戏平台：开放 Remote Play、专用服务器与局域网游戏传输所需防火墙端口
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

  # 按 host.nix 勾选结果安装对应官方 nixpkgs 软件包
  environment.systemPackages =
    # --- 1. 浏览器（Browsers，均来自官方 nixpkgs）---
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
    # --- 3. 开发工具与应用商店（Dev & App Store，均来自官方 nixpkgs）---
    ++ lib.optional enableVscode vscodeWayland
    # 现代 GTK4/Libadwaita Flathub 图形应用商店（GNOME Circle / Kolunmi Bazaar，非 GNU bzr）
    ++ lib.optional enableBazaar pkgs.bazaar
    # --- 4. 社交与游戏娱乐（Social & Gaming，均来自官方 nixpkgs）---
    # Linux QQ（Electron 应用，注入 Wayland + Fcitx5 参数以支持中文输入）
    ++ lib.optional enableQQ (
      pkgs.qq.override {
        commandLineArgs = waylandImeArgs;
      }
    )
    # Linux 微信（通过 xwayland-satellite 与 XMODIFIERS=@im=fcitx 运行）
    ++ lib.optional enableWechat pkgs.wechat;

  # 若启用了 VS Code，首次激活时为用户写入 ~/.config/code-flags.conf（已存在则保留用户自定义内容，不覆盖）
  system.activationScripts.vscodeWaylandFlags = lib.mkIf enableVscode (
    lib.stringAfter [ "users" ] ''
      if id "${username}" >/dev/null 2>&1 && [ -d "${userHome}" ]; then
        install -d -m 0755 -o "${username}" -g users "${userHome}/.config"
        if [ ! -e "${userHome}/.config/code-flags.conf" ]; then
          install -m 0644 -o "${username}" -g users "${codeFlagsFile}" "${userHome}/.config/code-flags.conf"
        fi
      fi
    ''
  );
}

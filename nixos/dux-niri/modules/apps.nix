# 可选浏览器与常用桌面软件模块（由 host.nix 中的 browsers 与 apps 字段控制）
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

  # 为 Chromium/Electron 系应用统一注入 Wayland 原生渲染与 Fcitx5 text-input-v3 参数
  waylandImeArgs = "--ozone-platform-hint=auto --enable-wayland-ime --wayland-text-input-version=3";
in
{
  # Firefox 浏览器（Niri 下原生支持 Wayland 与 Fcitx5 中文输入）
  programs.firefox.enable = enableFirefox;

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
    ++ lib.optional enableWechat pkgs.wechat;
}

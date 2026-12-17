# Niri 窗口管理器与 Dux 全家桶桌面套件模块（全部采用官方 nixpkgs / nixos-unstable 原生模块与包）
# 包含：Niri、Dux Shell (DMS)、Dux Files (dfiles)、Dux Calendar (dcal)、
#       Dux Search (dsearch)、Dux Greeter、Dux GOP (dgop)、Polkit 图形认证代理、kitty 与 fish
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
  niriConfigSrc = ../config/niri/config.kdl;
  kittyConfigSrc = ../config/kitty/kitty.conf;
in
{
  # 启用 Niri 可滚动平铺 Wayland 合成器
  programs.niri = {
    enable = true;
    # 关闭默认的 Nautilus 文件选择器，改由下方 Dux Files (dfiles) 接管 XDG FileChooser Portal
    useNautilus = false;
  };

  # 启用 Fish Shell（保持系统用户登录 Shell 仍为 POSIX 兼容的 bash，仅由 kitty 默认启动 fish）
  programs.fish.enable = true;

  # Dux Modular Shell (DMS)：顶栏、应用启动器、剪贴板、控制中心、锁屏与动态配色
  # 通过 systemd 用户服务 dms.service 随 graphical-session.target（由 niri-session 触发）自动启动
  programs.dux-shell = {
    enable = true;
    systemd = {
      enable = true;
      target = "graphical-session.target";
    };
  };

  # Dux Files (dfiles)：独立图形文件管理器，启用后台守护服务并注册 XDG 文件选择对话框后端
  programs.dux-files = {
    enable = true;
    systemd = {
      enable = true;
      target = "graphical-session.target";
    };
    portal.enable = true;
  };

  # Dux Calendar (dcal)：日历应用，启用后台同步与提醒守护服务 dcal.service
  programs.dux-calendar = {
    enable = true;
    systemd = {
      enable = true;
      target = "graphical-session.target";
    };
  };

  # Dux Search (dsearch)：文件系统高速索引与模糊搜索服务（供 DMS 启动器检索文件）
  programs.dux-search = {
    enable = true;
    systemd = {
      enable = true;
      target = "graphical-session.target";
    };
  };

  # Dux Greeter：基于 greetd、与 Dux Shell 风格一致的图形登录管理器
  services.displayManager.dux-greeter = {
    enable = true;
    # 指定 Greeter 运行在 Niri 合成器下
    compositor.name = "niri";
    # 同步主用户的 DMS 主题配色、壁纸与会话外观到登录界面
    configHome = userHome;
  };

  # 将 XDG Desktop Portal 的文件打开/保存对话框路由至 Dux Files (dfiles)
  # 使用 lib.mkForce 覆盖 programs.niri 在 useNautilus = false 时默认写入的 "gtk" 回退，避免模块冲突
  xdg.portal = {
    enable = true;
    config = {
      niri."org.freedesktop.impl.portal.FileChooser" = lib.mkForce [ "dfiles" ];
      common."org.freedesktop.impl.portal.FileChooser" = lib.mkDefault [ "dfiles" ];
    };
  };

  # Wayland 全局桌面会话环境变量（使 Electron/Chromium/Qt 应用优先走原生 Wayland）
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    ELECTRON_OZONE_PLATFORM_HINT = "auto";
    QT_QPA_PLATFORM = "wayland";
    QT_QPA_PLATFORMTHEME = "gtk3";
    QT_QPA_PLATFORMTHEME_QT6 = "gtk3";
  };

  # 桌面基础工具：Dux GOP 资源监控、kitty 默认终端、Wayland 剪贴板、XWayland 桥接与媒体控制工具
  # 说明：Niri 25.08+ 会在 PATH 中检测到 xwayland-satellite 时按需自动拉起，
  # 保障 Steam、微信等依赖 X11/XWayland 的应用开箱即用。
  environment.systemPackages = with pkgs; [
    dux-gop # 提供 dgop 系统与进程监控 CLI/API
    kitty # 默认终端模拟器
    wl-clipboard # Wayland 剪贴板工具（wl-copy / wl-paste）
    cliphist # 剪贴板历史记录守护依赖
    xwayland-satellite # Niri 专用无根 XWayland 兼容层
    brightnessctl # 屏幕亮度命令行工具
    playerctl # MPRIS 媒体播放控制工具
  ];

  # 图形化 Polkit 提权认证代理（Flatpak/Bazaar 安装、磁盘挂载等需要密码弹窗时使用）
  # 以单个 systemd 用户服务运行，而非将 polkit_gnome 放入 systemPackages，避免与 /etc/xdg/autostart 重复拉起
  systemd.user.services.polkit-gnome-authentication-agent-1 = {
    description = "GNOME Polkit 图形认证代理";
    wantedBy = [ "graphical-session.target" ];
    wants = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
      Restart = "on-failure";
      RestartSec = 1;
      TimeoutStopSec = 10;
    };
  };

  # 在 /etc 下保留只读参考副本，方便随时与 ~/.config/{niri,kitty} 对比或重置
  environment.etc = {
    "iranran-dots/niri/config.kdl".source = niriConfigSrc;
    "iranran-dots/kitty/kitty.conf".source = kittyConfigSrc;
  };

  # 首次系统激活时自动部署 ~/.config/niri/config.kdl 与 ~/.config/kitty/kitty.conf；
  # 若目标文件已存在则跳过，避免覆盖用户手工微调
  system.activationScripts.duxNiriConfig = lib.stringAfter [ "users" ] ''
    if id "${username}" >/dev/null 2>&1 && [ -d "${userHome}" ]; then
      install -d -m 0755 -o "${username}" -g users "${userHome}/.config/niri"
      if [ ! -e "${userHome}/.config/niri/config.kdl" ]; then
        install -m 0644 -o "${username}" -g users "${niriConfigSrc}" "${userHome}/.config/niri/config.kdl"
      fi

      install -d -m 0755 -o "${username}" -g users "${userHome}/.config/kitty"
      if [ ! -e "${userHome}/.config/kitty/kitty.conf" ]; then
        install -m 0644 -o "${username}" -g users "${kittyConfigSrc}" "${userHome}/.config/kitty/kitty.conf"
      fi
    fi
  '';
}

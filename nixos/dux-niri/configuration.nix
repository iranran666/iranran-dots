# NixOS 主系统配置（基础系统、引导、网络、音频、字体、用户与 VS Code）
{
  config,
  lib,
  pkgs,
  host,
  ...
}:
let
  # 从 host.nix 读取主机参数并提供安全默认值
  username = host.username or "iranran";
  hostname = host.hostname or "dux-niri";
  timeZone = host.timeZone or "Asia/Shanghai";
  locale = host.locale or "zh_CN.UTF-8";
  useEfi = host.efi or true;
  useMirror = host.useMirror or false;
  grubDevice = host.grubDevice or "/dev/sda";
  userHome = "/home/${username}";

  # 为 VS Code 注入 Wayland 原生渲染与 Fcitx5 中文输入法启动参数
  vscodeWayland = pkgs.vscode.override {
    commandLineArgs = "--ozone-platform-hint=auto --enable-wayland-ime --wayland-text-input-version=3";
  };

  # 用于首次初始化 ~/.config/code-flags.conf 的模板文件，确保各种方式启动 VS Code 均支持 Wayland 输入法
  codeFlagsFile = pkgs.writeText "code-flags.conf" ''
    --ozone-platform-hint=auto
    --enable-wayland-ime
    --wayland-text-input-version=3
  '';
in
{
  # 导入拆分的桌面、输入法、DeepSeek Harness 与可选软件模块
  imports = [
    ./modules/dux-niri.nix
    ./modules/fcitx5-rime.nix
    ./modules/dsh.nix
    ./modules/apps.nix
  ];

  # Nix 核心设置：启用新命令行与 Flakes，按需配置国内镜像二进制缓存（保留官方源兜底）
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    auto-optimise-store = true;
    substituters = lib.mkIf useMirror [
      "https://mirrors.ustc.edu.cn/nix-channels/store"
      "https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store"
      "https://cache.nixos.org"
    ];
  };

  # 允许安装非自由软件（VS Code、Chrome/Edge、Steam、QQ、微信及部分硬件固件均依赖此项）
  nixpkgs.config.allowUnfree = true;

  # 系统引导器：根据 host.nix 中的 efi 字段自动适配 UEFI (systemd-boot) 或 BIOS (GRUB)
  boot.loader = lib.mkMerge [
    (lib.mkIf useEfi {
      systemd-boot.enable = lib.mkDefault true;
      efi.canTouchEfiVariables = lib.mkDefault true;
    })
    (lib.mkIf (!useEfi) {
      grub.enable = lib.mkDefault true;
      grub.device = lib.mkDefault grubDevice;
    })
  ];

  # 主机名与 NetworkManager 网络管理（供 Dux Shell 网络面板直接调用）
  networking = {
    hostName = hostname;
    networkmanager.enable = true;
  };

  # 时区与中英文区域语言设置
  time.timeZone = timeZone;
  i18n = {
    defaultLocale = locale;
    supportedLocales = [
      "en_US.UTF-8/UTF-8"
      "zh_CN.UTF-8/UTF-8"
    ];
    extraLocaleSettings = {
      LC_ADDRESS = locale;
      LC_IDENTIFICATION = locale;
      LC_MEASUREMENT = locale;
      LC_MONETARY = locale;
      LC_NAME = locale;
      LC_NUMERIC = locale;
      LC_PAPER = locale;
      LC_TELEPHONE = locale;
      LC_TIME = locale;
    };
  };

  # PipeWire 音频服务（开启 ALSA、32 位兼容、PulseAudio 兼容层与 WirePlumber 会话管理）
  security.rtkit.enable = true;
  services.pulseaudio.enable = false;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;
  };

  # 蓝牙、电源性能模式（供 DMS 电源配置切换）、D-Bus、虚拟文件系统、外设自动挂载与 Polkit 提权框架
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };
  services = {
    dbus.enable = true;
    gvfs.enable = true;
    udisks2.enable = true;
    power-profiles-daemon.enable = true;
  };
  security.polkit.enable = true;

  # 字体配置：中文字体（思源黑体/宋体）、彩色 Emoji 与 Nerd Font 终端图标字体
  fonts = {
    enableDefaultPackages = true;
    packages = with pkgs; [
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif
      noto-fonts-color-emoji
      nerd-fonts.jetbrains-mono
      nerd-fonts.symbols-only
    ];
    fontconfig = {
      enable = true;
      defaultFonts = {
        sansSerif = [
          "Noto Sans CJK SC"
          "Noto Sans"
        ];
        serif = [
          "Noto Serif CJK SC"
          "Noto Serif"
        ];
        monospace = [
          "JetBrainsMono Nerd Font"
          "Noto Sans Mono CJK SC"
        ];
        emoji = [ "Noto Color Emoji" ];
      };
    };
  };

  # 主登录用户配置：赋予管理员 sudo (wheel)、网络、显示设备、输入设备与音频权限
  users.users.${username} = {
    isNormalUser = true;
    createHome = true;
    extraGroups = [
      "wheel"
      "networkmanager"
      "video"
      "input"
      "audio"
    ];
  };

  # 系统基础命令行工具与预装 VS Code（已配置 Wayland + Fcitx5 IME）
  environment.systemPackages = with pkgs; [
    git
    curl
    wget
    jq
    ripgrep
    fd
    unzip
    btop
    tree
    vscodeWayland
  ];

  # 首次激活时为用户写入 ~/.config/code-flags.conf（若已存在则保留用户自定义内容，不覆盖）
  system.activationScripts.vscodeWaylandFlags = lib.stringAfter [ "users" ] ''
    if id "${username}" >/dev/null 2>&1 && [ -d "${userHome}" ]; then
      install -d -m 0755 -o "${username}" -g users "${userHome}/.config"
      if [ ! -e "${userHome}/.config/code-flags.conf" ]; then
        install -m 0644 -o "${username}" -g users "${codeFlagsFile}" "${userHome}/.config/code-flags.conf"
      fi
    fi
  '';

  # 系统初始状态版本号（由 host.nix 统一管理）
  system.stateVersion = host.stateVersion or "26.11";
}

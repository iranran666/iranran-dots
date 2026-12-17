# nixos/dux-niri 主机专属参数配置
# 运行根目录 ./install.sh 时会自动检测本机信息并交互式覆盖更新此文件，
# 你也可以在执行 nixos-rebuild switch 前手动修改以下字段。
{
  # 主登录用户名（默认加入 wheel / networkmanager / video / input / audio 组）
  # 默认值: "iranran"
  username = "iranran";

  # 系统主机名，同时作为 Flake 目标名（nixosConfigurations.<hostname>）
  # 默认值: "dux-niri"
  hostname = "dux-niri";

  # CPU 架构平台；常见可选值: "x86_64-linux"、"aarch64-linux"
  # 默认值: "x86_64-linux"
  system = "x86_64-linux";

  # 系统时区（IANA 时区名称）
  # 默认值: "Asia/Shanghai"
  timeZone = "Asia/Shanghai";

  # 默认系统语言环境；常用可选值: "zh_CN.UTF-8"、"en_US.UTF-8"
  # 默认值: "zh_CN.UTF-8"
  locale = "zh_CN.UTF-8";

  # 引导模式开关：true 表示 UEFI（systemd-boot），false 表示传统 Legacy BIOS（GRUB）
  # 默认值: true
  efi = true;

  # 仅在 efi = false 时生效：GRUB 安装目标磁盘设备路径（如 "/dev/sda"、"/dev/nvme0n1"）
  # 默认值: "/dev/sda"
  grubDevice = "/dev/sda";

  # NixOS 状态版本号（决定有状态服务的默认数据格式，初次安装后一般无需随意升级）
  # 默认值: "26.11"（./install.sh 会优先继承本机 /etc/nixos/configuration.nix 中的值）
  stateVersion = "26.11";

  # 国内镜像源加速开关：true 时启用中科大 (USTC) 与清华 (TUNA) Nix 二进制缓存，
  # 并保留官方 https://cache.nixos.org 兜底；默认值: false
  useMirror = false;

  # 预装浏览器列表（支持多选）
  # 可选值: "firefox"、"microsoft-edge"、"google-chrome"、"chromium"；默认值: [ "firefox" ]
  browsers = [ "firefox" ];

  # 可选常用软件开关（默认全部开启，可在 ./install.sh 中自由勾选或跳过）
  apps = {
    # Flatpak 沙盒应用支持（配合 XDG Desktop Portal 与系统字体目录）
    flatpak = true;
    # Bazaar 现代 Flathub 图形应用商店（GTK4/Libadwaita；开启时会自动确保 flatpak 启用）
    bazaar = true;
    # Steam 游戏平台（自动开启 32 位图形驱动与局域网传输/Remote Play 防火墙端口）
    steam = true;
    # Linux QQ（默认注入 Wayland + Fcitx5 中文输入参数）
    qq = true;
    # Linux 微信（配合 xwayland-satellite 在 Niri 下运行）
    wechat = true;
  };

  # 启用 NixOS AppImage 原生直跑支持（programs.appimage + binfmt）并安装 Orca AI Agent IDE
  # AppImage 存放于用户可写目录 ~/Applications/orca-linux.AppImage，完整保留应用内自动更新能力
  enableOrca = true;
}

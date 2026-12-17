# 硬件配置占位文件（hardware-configuration.nix）
#
# 注意：请勿直接将此占位文件用于真实物理机系统重建！
# 在目标 NixOS 机器上运行仓库根目录的 ./install.sh 时，脚本会自动检测并复制
# 本机的 /etc/nixos/hardware-configuration.nix 覆盖此文件
# （若不存在则会提示协助运行 sudo nixos-generate-config 生成）。
{
  lib,
  modulesPath,
  ...
}:
{
  imports = [
    # 占位引入：避免在未替换真机硬件配置前执行 nix flake check 时缺少基础模块
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  # 最小化根分区占位声明，仅用于让 Flake 在尚未复制真机配置前也能完成语法与求值检查
  fileSystems."/" = lib.mkDefault {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };

  # 默认主机平台架构（真机硬件配置中会自动替换为实际平台）
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}

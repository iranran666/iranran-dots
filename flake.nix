{
  description = "iranran-dots: 免下载零依赖一键安装入口（支持 nix run github:iranran666/iranran-dots）";

  # 仅依赖官方 nixpkgs (nixos-unstable)，保持根目录安装入口轻量、零外部依赖
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    {
      self,
      nixpkgs,
    }:
    let
      # 支持主流桌面 Linux 架构
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
    in
    {
      # 导出可执行安装器包：将所需基础 GNU 工具链注入 PATH 后调用 ${self}/install.sh
      # 说明：${self} 位于只读 /nix/store，install.sh 会自动检测到只读目录并拷贝至可写临时目录执行，
      # 退出时自动清理临时目录，本机零残留，且使用 path: Flake 引用保证新生成的配置被完整读取。
      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          runtimePath = pkgs.lib.makeBinPath [
            pkgs.bash
            pkgs.coreutils
            pkgs.curl
            pkgs.gnutar
            pkgs.gzip
            pkgs.gnugrep
            pkgs.gnused
            pkgs.findutils
          ];
          installer = pkgs.writeShellScriptBin "iranran-dots-install" ''
            set -euo pipefail
            # 将 Nix 提供的标准工具置于 PATH 前列，同时保留宿主机 PATH（确保 sudo / nixos-rebuild 等系统命令可用）
            export PATH="${runtimePath}''${PATH:+:$PATH}"
            exec ${pkgs.bash}/bin/bash "${self}/install.sh" "$@"
          '';
        in
        {
          default = installer // {
            meta = (installer.meta or { }) // {
              description = "iranran-dots 免下载一键交互式安装脚本";
              mainProgram = "iranran-dots-install";
            };
          };
        }
      );

      # 导出 `nix run github:iranran666/iranran-dots` 默认入口
      apps = forAllSystems (
        system:
        let
          installer = self.packages.${system}.default;
        in
        {
          default = {
            type = "app";
            program = "${installer}/bin/iranran-dots-install";
            meta = {
              description = "iranran-dots 免下载一键交互式安装脚本";
            };
          };
        }
      );
    };
}

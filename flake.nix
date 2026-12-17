{
  description = "iranran-dots: 免下载零依赖一键安装入口（支持通过归档直链 nix run --no-write-lock-file 启动）";

  # 使用 NixOS 官方通道 CDN 归档直链，彻底避免未登录访问 api.github.com 触发 403 限流，
  # 且 100% 命中官方与国内镜像二进制缓存，保持根目录安装入口轻量、零外部依赖
  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.xz";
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
            # 必须保留 NixOS setuid 包装器目录（/run/wrappers/bin，含 sudo）与宿主机原有 PATH（含 nixos-rebuild）在前，
            # 仅将 Nix 提供的 GNU 基础工具链置于末尾作兜底，避免遮蔽系统关键命令。
            export PATH="/run/wrappers/bin''${PATH:+:$PATH}:${runtimePath}"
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

      # 导出 `nix --extra-experimental-features 'nix-command flakes' run --no-write-lock-file 'https://github.com/iranran666/iranran-dots/archive/master.tar.gz'` 默认入口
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

{
  description = "iranran-dots: NixOS Niri + Dux 全家桶桌面环境配置";

  # Flake 上游依赖输入
  inputs = {
    # 使用 nixos-unstable（对应 NixOS 26.11+），已原生内置 Dux 全家桶模块与最新软件包：
    # programs.dux-shell、programs.dux-files、programs.dux-calendar、
    # programs.dux-search、services.displayManager.dux-greeter、pkgs.dux-gop、pkgs.bazaar
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  # Flake 输出：导出可被 `nixos-rebuild switch --flake .#<主机名>` 引用的系统配置
  outputs =
    {
      self,
      nixpkgs,
      ...
    }@inputs:
    let
      # 读取由 ./install.sh 生成或手动编辑的主机参数
      host = import ./host.nix;

      # 构造 NixOS 系统配置的辅助函数，将 inputs 与 host 传入所有子模块
      mkSystem =
        hostConfig:
        nixpkgs.lib.nixosSystem {
          system = hostConfig.system or "x86_64-linux";
          specialArgs = {
            inherit inputs;
            host = hostConfig;
          };
          modules = [
            # 真机硬件扫描配置（由 ./install.sh 从 /etc/nixos/hardware-configuration.nix 复制）
            ./hardware-configuration.nix
            # 主系统配置（内部引入 dux-niri、fcitx5-rime、dsh、apps 四个模块）
            ./configuration.nix
          ];
        };
    in
    {
      # 同时导出当前自定义主机名与默认入口 dux-niri（当主机名不同时），方便灵活重建
      nixosConfigurations = {
        "${host.hostname}" = mkSystem host;
      }
      // nixpkgs.lib.optionalAttrs (host.hostname != "dux-niri") {
        dux-niri = mkSystem (host // { hostname = "dux-niri"; });
      };
    };
}

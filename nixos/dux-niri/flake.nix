{
  description = "iranran-dots: NixOS Niri + Dux 全家桶桌面环境配置";

  # Flake 上游依赖输入
  # 原则：凡官方 nixpkgs 已收录的软件包一律优先使用官方源；
  # 仅对暂未进入 nixpkgs 的极少数上游工具引入作者官方 Release Flake。
  inputs = {
    # 使用官方 nixos-unstable（对应 NixOS 26.11+），原生内置绝大多数所需模块与软件包：
    # - 桌面套件: programs.niri、programs.dux-shell/dux-files/dux-calendar/dux-search、
    #             services.displayManager.dux-greeter、pkgs.dux-gop、fcitx5 + rime-ice
    # - AI 工具:  pkgs.claude-code、pkgs.codex、pkgs.antigravity-cli (agy)、pkgs.deepseek-harness (dsh)
    # - 常用软件: pkgs.vscode、pkgs.bazaar、firefox/edge/chrome/chromium、steam、qq、wechat
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Magpie（https://github.com/yetone/magpie）目前暂未收录至官方 nixpkgs，
    # 引入上游作者自动同步维护的官方 Release Flake（预签名二进制 + autoPatchelfHook，无需源码编译）
    magpie = {
      url = "github:yetone/magpie-releases";
      inputs.nixpkgs.follows = "nixpkgs";
    };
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
            # 主系统配置（内部引入 dux-niri、fcitx5-rime、ai、apps 四个模块）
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

{
  description = "iranran-dots: NixOS Niri + Dux 全家桶桌面环境配置";

  # Flake 上游依赖输入
  # 原则：凡官方 nixpkgs 已收录的软件包一律优先使用官方源；
  # 仅对暂未进入 nixpkgs 的极少数上游工具引入作者官方 Release Flake。
  inputs = {
    # 使用 NixOS 官方通道 CDN 归档直链（对应 nixos-unstable / 26.11+），彻底避免未登录访问 api.github.com 触发 403 限流，
    # 且 100% 命中官方与国内镜像二进制缓存；原生内置绝大多数所需模块与软件包：
    # - 桌面套件: programs.niri、programs.dux-shell/dux-files/dux-calendar/dux-search、
    #             services.displayManager.dux-greeter、pkgs.dux-gop、fcitx5 + rime-ice
    # - AI 工具:  pkgs.claude-code、pkgs.codex、pkgs.antigravity-cli (agy)、pkgs.deepseek-harness (dsh)
    # - 常用软件: pkgs.vscode、pkgs.bazaar、firefox/edge/chrome/chromium、steam、qq、wechat
    nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.xz";

    # Magpie（https://github.com/yetone/magpie）目前暂未收录至官方 nixpkgs，
    # 使用作者官方发布仓库归档直链（走 codeload.github.com，不调用 api.github.com），
    # 提供预签名二进制 + autoPatchelfHook，无需源码编译
    magpie = {
      url = "https://github.com/yetone/magpie-releases/archive/main.tar.gz";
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
      # 动态导出当前 host.nix 中的主机名配置，并保留 dux-niri 与 default 别名，方便灵活重建：
      # - 当真机主机名为 nixos（如全新裸 NixOS）时，--flake "path:...#nixos" 可 100% 精准匹配
      # - 当 host.hostname 恰好等于 "dux-niri" 或 "default" 时通过 optionalAttrs 避免属性集键冲突
      nixosConfigurations =
        {
          "${host.hostname}" = mkSystem host;
        }
        // nixpkgs.lib.optionalAttrs (host.hostname != "dux-niri") {
          dux-niri = mkSystem (host // { hostname = "dux-niri"; });
        }
        // nixpkgs.lib.optionalAttrs (host.hostname != "default") {
          default = mkSystem host;
        };
    };
}

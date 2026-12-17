# DeepSeek Harness (dsh) 与交互式终端界面 (dsh-tui) 模块
#
# 背景说明：
# 1. 上游 @deepseek-ai/dsh@next 与 @dsh-tui/dsh-tui 需要 Node.js >= 22.19 或 >= 24。
# 2. NixOS 中 /nix/store 为只读目录，直接执行 `npm install -g` 会因无写入权限而失败。
# 3. @dsh-tui/dsh-tui (0.1.2) 的 peerDependencies 要求 @deepseek-ai/dsh-* ^0.1.0-rc.6，
#    因此本模块将全局 npm 前缀声明到用户可写目录 ~/.local/share/npm-global，并提供幂等的
#    `dsh-setup`、`dsh`、`dsh-tui` 命令包装器，避免只读报错与 rc 版本错配，实现开箱即用。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # 幂等安装/升级脚本：将 @deepseek-ai/dsh@next 安装到用户可写前缀，并为 tui profile 注册 @dsh-tui/dsh-tui
  dshSetup = pkgs.writeShellScriptBin "dsh-setup" ''
    set -euo pipefail

    # 统一使用用户态可写 npm 全局前缀，并确保依赖工具链与前缀 bin 目录位于 PATH 前列
    NPM_PREFIX="''${NPM_CONFIG_PREFIX:-$HOME/.local/share/npm-global}"
    export NPM_CONFIG_PREFIX="$NPM_PREFIX"
    export PATH="$NPM_PREFIX/bin:${lib.makeBinPath [ pkgs.nodejs_24 pkgs.pnpm pkgs.python3 pkgs.gnumake pkgs.gcc pkgs.pkg-config pkgs.gnugrep pkgs.coreutils ]}:$PATH"

    mkdir -p "$NPM_PREFIX/bin"

    # 支持 `dsh-setup --update` / `-u` 强制升级到最新上游版本
    FORCE_UPDATE=0
    if [ "''${1:-}" = "--update" ] || [ "''${1:-}" = "-u" ]; then
      FORCE_UPDATE=1
    fi

    # 1. 安装或更新 DeepSeek Harness CLI (@deepseek-ai/dsh@next)
    if [ "$FORCE_UPDATE" -eq 1 ] || [ ! -x "$NPM_PREFIX/bin/dsh" ]; then
      echo "[dsh-setup] 正在安装 @deepseek-ai/dsh@next 到 $NPM_PREFIX ..."
      ${pkgs.nodejs_24}/bin/npm install -g --prefix "$NPM_PREFIX" @deepseek-ai/dsh@next
    else
      echo "[dsh-setup] dsh 已存在于 $NPM_PREFIX/bin/dsh（如需升级请运行 dsh-setup --update）。"
    fi

    # 2. 将 @dsh-tui/dsh-tui 插件安装并注册到 ~/.dsh/profiles/tui
    DSH_HOME_DIR="''${DSH_HOME:-$HOME/.dsh}"
    TUI_PROFILE_DIR="$DSH_HOME_DIR/profiles/tui"
    if [ "$FORCE_UPDATE" -eq 1 ] || [ ! -d "$TUI_PROFILE_DIR" ] || ! ${pkgs.gnugrep}/bin/grep -q "@dsh-tui/dsh-tui" "$TUI_PROFILE_DIR/package.json" 2>/dev/null; then
      echo "[dsh-setup] 正在为 tui 配置档案安装 @dsh-tui/dsh-tui 插件..."
      "$NPM_PREFIX/bin/dsh" plugin --profile tui add @dsh-tui/dsh-tui
    else
      echo "[dsh-setup] @dsh-tui/dsh-tui 已注册于 $TUI_PROFILE_DIR。"
    fi

    echo "[dsh-setup] 初始化完成！设置 DEEPSEEK_API_KEY 后即可直接运行 dsh 或 dsh-tui。"
  '';

  # `dsh` 命令包装器：首次运行若尚未安装则自动触发 dsh-setup，随后透传全部参数执行真实 dsh
  dshWrapper = pkgs.writeShellScriptBin "dsh" ''
    set -euo pipefail

    NPM_PREFIX="''${NPM_CONFIG_PREFIX:-$HOME/.local/share/npm-global}"
    export NPM_CONFIG_PREFIX="$NPM_PREFIX"
    export PATH="$NPM_PREFIX/bin:$PATH"

    if [ ! -x "$NPM_PREFIX/bin/dsh" ]; then
      echo "[dsh] 首次运行：正在自动安装 @deepseek-ai/dsh@next 与 @dsh-tui/dsh-tui ..." >&2
      ${dshSetup}/bin/dsh-setup
    fi

    exec "$NPM_PREFIX/bin/dsh" "$@"
  '';

  # `dsh-tui` 快捷启动包装器：自动确保 dsh 与 tui 插件就绪，并以 `dsh --profile tui` 启动终端界面
  dshTuiWrapper = pkgs.writeShellScriptBin "dsh-tui" ''
    set -euo pipefail

    NPM_PREFIX="''${NPM_CONFIG_PREFIX:-$HOME/.local/share/npm-global}"
    export NPM_CONFIG_PREFIX="$NPM_PREFIX"
    export PATH="$NPM_PREFIX/bin:$PATH"

    DSH_HOME_DIR="''${DSH_HOME:-$HOME/.dsh}"
    TUI_PROFILE_DIR="$DSH_HOME_DIR/profiles/tui"

    if [ ! -x "$NPM_PREFIX/bin/dsh" ] || [ ! -d "$TUI_PROFILE_DIR" ] || ! ${pkgs.gnugrep}/bin/grep -q "@dsh-tui/dsh-tui" "$TUI_PROFILE_DIR/package.json" 2>/dev/null; then
      echo "[dsh-tui] 首次运行：正在自动安装 @deepseek-ai/dsh@next 与 @dsh-tui/dsh-tui ..." >&2
      ${dshSetup}/bin/dsh-setup
    fi

    exec "$NPM_PREFIX/bin/dsh" --profile tui "$@"
  '';
in
{
  # 预装 Node.js 24、pnpm、原生模块（如 node-pty）编译依赖以及 dsh 包装命令
  environment.systemPackages = with pkgs; [
    nodejs_24
    pnpm
    python3
    gnumake
    gcc
    pkg-config
    dshSetup
    dshWrapper
    dshTuiWrapper
  ];

  # 在登录与 POSIX 交互式 Shell 初始化时自动导出用户态 npm 全局前缀并将其 bin 目录加入 PATH
  environment.extraInit = ''
    export NPM_CONFIG_PREFIX="$HOME/.local/share/npm-global"
    case ":$PATH:" in
      *":$HOME/.local/share/npm-global/bin:"*) ;;
      *) export PATH="$HOME/.local/share/npm-global/bin:$HOME/.local/bin:$PATH" ;;
    esac
  '';

  # 同时为 Fish 交互式 Shell 导出用户态 npm 全局前缀与 PATH，
  # 确保在 kitty 默认进入 fish 后可直接运行 dsh-setup、dsh 与 dsh-tui
  programs.fish.interactiveShellInit = ''
    set -gx NPM_CONFIG_PREFIX "$HOME/.local/share/npm-global"
    fish_add_path -g "$HOME/.local/share/npm-global/bin" "$HOME/.local/bin"
  '';
}

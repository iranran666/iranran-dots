#!/usr/bin/env bash
# =============================================================================
# iranran-dots 一键安装与部署脚本（支持免下载一行命令直装）
#
# 用途:
#   在已安装好基础 Linux 发行版（当前支持 NixOS，架构可扩展至 arch/cachyos 等）上，
#   自动检测当前系统、扫描可选桌面环境方案，并按用途分类交互式完成主机参数、镜像源、
#   浏览器、AI 编程工具、开发工具与应用商店、社交与游戏娱乐软件选择及系统重建部署。
#
# 免下载一行命令直装:
#   curl -fsSL https://raw.githubusercontent.com/iranran666/iranran-dots/master/install.sh | bash
#   nix --extra-experimental-features 'nix-command flakes' run --no-write-lock-file 'https://github.com/iranran666/iranran-dots/archive/master.tar.gz'
#
# 常用参数:
#   --os <id>              手动指定系统目录（默认自动读取 /etc/os-release 中的 ID）
#   --de <name>            手动指定桌面方案目录（如 dux-niri）
#   --repo <owner/repo>    远程自引导拉取的 GitHub 仓库（默认 iranran666/iranran-dots）
#   --branch <branch>      远程自引导拉取的分支名（默认 master）
#   -y, --yes              非交互一键采用全部默认值（仍可被其他命令行开关覆写）
#   --mirror / --no-mirror 强制启用或关闭国内镜像源（USTC/TUNA Nix 缓存 + SJTU Flathub）
#   --browsers <list>      指定浏览器列表（逗号/空格分隔，如 "firefox,chromium"）
#   --<app> / --no-<app>   覆写单项软件开关（orca/claude-code/codex/agy/dsh/magpie/
#                          vscode/flatpak/bazaar/qq/wechat/steam）
#   --dry-run              仅预演检测与生成过程，不改写任何文件也不执行系统重建
#   -h, --help             输出完整帮助说明
# =============================================================================
set -euo pipefail

# 远程一行命令自引导的默认 GitHub 仓库与分支（支持环境变量或 --repo / --branch 覆写）
DEFAULT_GITHUB_REPO="${IRANRAN_DOTS_REPO:-iranran666/iranran-dots}"
DEFAULT_GITHUB_BRANCH="${IRANRAN_DOTS_BRANCH:-master}"

# 脚本运行根目录（在远程自引导或只读 /nix/store 拷贝后会指向可写临时目录）
REPO_ROOT=""

# 命令行可选参数初始值
OPT_OS=""
OPT_DE=""
OPT_REPO=""
OPT_BRANCH=""
OPT_MIRROR=""
OPT_BROWSERS=""

# AI 编程与效率工具命令行覆写开关
OPT_ORCA=""
OPT_CLAUDE_CODE=""
OPT_CODEX=""
OPT_AGY=""
OPT_DSH=""
OPT_MAGPIE=""

# 开发工具与应用商店命令行覆写开关
OPT_VSCODE=""
OPT_FLATPAK=""
OPT_BAZAAR=""

# 社交与游戏娱乐命令行覆写开关
OPT_QQ=""
OPT_WECHAT=""
OPT_STEAM=""

ASSUME_YES=0
DRY_RUN=0

# 国内镜像源与 Flathub 地址常量
CN_NIX_SUBSTITUTERS="https://mirrors.ustc.edu.cn/nix-channels/store https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store"
FLATHUB_REPO_URL="https://dl.flathub.org/repo/flathub.flatpakrepo"
FLATHUB_CN_MIRROR="https://mirror.sjtu.edu.cn/flathub"

# --- 通用日志与交互辅助函数 ---------------------------------------------------

info()  { printf '[INFO] %s\n' "$*"; }
warn()  { printf '[WARN] %s\n' "$*" >&2; }
error() { printf '[ERROR] %s\n' "$*" >&2; }

# 判断当前是否允许交互提问（启用 --yes 或标准输入非终端时自动走默认值）
is_interactive() {
  [ "$ASSUME_YES" -eq 0 ] && [ -t 0 ]
}

# 输出脚本使用说明
usage() {
  cat <<'EOF'
iranran-dots 安装脚本（支持免下载一行命令直装）

用法:
  ./install.sh [选项]
  curl -fsSL https://raw.githubusercontent.com/iranran666/iranran-dots/master/install.sh | bash
  curl -fsSL https://raw.githubusercontent.com/iranran666/iranran-dots/master/install.sh | bash -s -- --mirror --yes
  nix --extra-experimental-features 'nix-command flakes' run --no-write-lock-file 'https://github.com/iranran666/iranran-dots/archive/master.tar.gz'

通用选项:
  --os <id>              指定系统目录（默认自动读取 /etc/os-release 中的 ID，如 nixos）
  --de <name>            指定桌面环境方案目录（如 dux-niri）
  --repo <owner/repo>    远程自引导 GitHub 仓库（默认 iranran666/iranran-dots，或 IRANRAN_DOTS_REPO）
  --branch <branch>      远程自引导分支名（默认 master，或 IRANRAN_DOTS_BRANCH）
  -y, --yes              非交互模式，自动采用全部默认选项（可与下列软件开关组合覆写）
  --mirror               强制启用国内镜像源（USTC/TUNA Nix 缓存 + SJTU Flathub）
  --no-mirror            强制关闭国内镜像源
  --dry-run              仅预演检测与配置步骤，不修改文件也不执行系统重建
  -h, --help             显示此帮助信息

分类软件命令行覆写选项:
  1. 浏览器（默认仅 firefox）:
     --browsers <list>   逗号或空格分隔：firefox,microsoft-edge,google-chrome,chromium

  2. AI 编程与效率工具（默认全选）:
     --orca / --no-orca               Orca AI Agent IDE（官方 AppImage + 自更新）
     --claude-code / --no-claude-code Claude Code（官方 nixpkgs: pkgs.claude-code）
     --codex / --no-codex             OpenAI Codex（官方 nixpkgs: pkgs.codex）
     --agy / --no-agy                 Google Antigravity CLI（官方 nixpkgs: pkgs.antigravity-cli）
     --dsh / --no-dsh                 DeepSeek Harness + dsh-tui（官方 nixpkgs: pkgs.deepseek-harness）
     --magpie / --no-magpie           Magpie AI 网关（作者官方 Flake: yetone/magpie-releases）

  3. 开发工具与应用商店（默认全选）:
     --vscode / --no-vscode           Visual Studio Code（官方 nixpkgs: pkgs.vscode）
     --flatpak / --no-flatpak         Flatpak 沙盒与 Flathub 仓库（官方 services.flatpak）
     --bazaar / --no-bazaar           Bazaar 图形应用商店（官方 nixpkgs: pkgs.bazaar）

  4. 社交与游戏娱乐（默认全选）:
     --qq / --no-qq                   Linux QQ（官方 nixpkgs: pkgs.qq）
     --wechat / --no-wechat           Linux 微信（官方 nixpkgs: pkgs.wechat）
     --steam / --no-steam             Steam 游戏平台（官方 programs.steam）

仓库目录规范:
  <repo_root>/<os>/<desktop-profile>/
  例如: nixos/dux-niri/
EOF
}

# 解析命令行参数
parse_args() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --os)
        [ "$#" -ge 2 ] || { error "--os 需要指定参数"; exit 1; }
        OPT_OS="${2,,}"
        shift 2
        ;;
      --de)
        [ "$#" -ge 2 ] || { error "--de 需要指定参数"; exit 1; }
        OPT_DE="$2"
        shift 2
        ;;
      --repo)
        [ "$#" -ge 2 ] || { error "--repo 需要指定参数（格式: owner/repo）"; exit 1; }
        OPT_REPO="$2"
        shift 2
        ;;
      --branch)
        [ "$#" -ge 2 ] || { error "--branch 需要指定参数"; exit 1; }
        OPT_BRANCH="$2"
        shift 2
        ;;
      -y|--yes)
        ASSUME_YES=1
        shift
        ;;
      --mirror)
        OPT_MIRROR="true"
        shift
        ;;
      --no-mirror)
        OPT_MIRROR="false"
        shift
        ;;
      --browsers)
        [ "$#" -ge 2 ] || { error "--browsers 需要指定参数"; exit 1; }
        OPT_BROWSERS="$2"
        shift 2
        ;;
      --orca)         OPT_ORCA="true"; shift ;;
      --no-orca)      OPT_ORCA="false"; shift ;;
      --claude-code)  OPT_CLAUDE_CODE="true"; shift ;;
      --no-claude-code) OPT_CLAUDE_CODE="false"; shift ;;
      --codex)        OPT_CODEX="true"; shift ;;
      --no-codex)     OPT_CODEX="false"; shift ;;
      --agy)          OPT_AGY="true"; shift ;;
      --no-agy)       OPT_AGY="false"; shift ;;
      --dsh)          OPT_DSH="true"; shift ;;
      --no-dsh)       OPT_DSH="false"; shift ;;
      --magpie)       OPT_MAGPIE="true"; shift ;;
      --no-magpie)    OPT_MAGPIE="false"; shift ;;
      --vscode)       OPT_VSCODE="true"; shift ;;
      --no-vscode)    OPT_VSCODE="false"; shift ;;
      --flatpak)      OPT_FLATPAK="true"; shift ;;
      --no-flatpak)   OPT_FLATPAK="false"; shift ;;
      --bazaar)       OPT_BAZAAR="true"; shift ;;
      --no-bazaar)    OPT_BAZAAR="false"; shift ;;
      --qq)           OPT_QQ="true"; shift ;;
      --no-qq)        OPT_QQ="false"; shift ;;
      --wechat)       OPT_WECHAT="true"; shift ;;
      --no-wechat)    OPT_WECHAT="false"; shift ;;
      --steam)        OPT_STEAM="true"; shift ;;
      --no-steam)     OPT_STEAM="false"; shift ;;
      --dry-run)
        DRY_RUN=1
        shift
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        error "未知参数: $1"
        usage
        exit 1
        ;;
    esac
  done
}

# --- 远程自引导与只读目录自拷贝（支持 curl | bash 与 nix run 免下载直装）---

# 当脚本通过 `curl ... | bash` 执行（本地无仓库目录）或位于只读 `/nix/store` 时，
# 自动准备可写临时目录并在退出时由父进程 EXIT trap 彻底清理，实现本机零残留。
bootstrap_if_needed() {
  local script_source="${BASH_SOURCE[0]:-}"
  local script_dir=""
  if [ -n "$script_source" ] && [ -f "$script_source" ]; then
    script_dir="$(cd -- "$(dirname -- "$script_source")" && pwd)"
  fi

  # 场景 A：通过管道执行（BASH_SOURCE[0] 为空）或脚本所在目录缺少 nixos/ 仓库内容
  if [ -z "$script_dir" ] || [ ! -d "${script_dir}/nixos" ]; then
    if [ "${IRANRAN_DOTS_BOOTSTRAPPED:-0}" = "1" ]; then
      error "自引导后的临时目录仍缺少 nixos/ 配置目录，请检查仓库地址或分支名是否正确。"
      exit 1
    fi

    local dots_repo="${OPT_REPO:-$DEFAULT_GITHUB_REPO}"
    local dots_branch="${OPT_BRANCH:-$DEFAULT_GITHUB_BRANCH}"
    local archive_url="https://github.com/${dots_repo}/archive/refs/heads/${dots_branch}.tar.gz"

    TMP_WORKDIR="$(mktemp -d "${TMPDIR:-/tmp}/iranran-dots.XXXXXX")"
    trap 'chmod -R u+w "$TMP_WORKDIR" 2>/dev/null || true; rm -rf "$TMP_WORKDIR"' EXIT

    info "检测到远程一行命令直装模式，正在拉取配置归档: ${archive_url}"
    if command -v curl >/dev/null 2>&1; then
      curl -fsSL "$archive_url" | tar -xz --strip-components=1 -C "$TMP_WORKDIR"
    elif command -v wget >/dev/null 2>&1; then
      wget -qO- "$archive_url" | tar -xz --strip-components=1 -C "$TMP_WORKDIR"
    else
      error "当前环境既没有 curl 也没有 wget，无法拉取远程配置归档。"
      error "在最小化 NixOS 上建议直接使用零依赖命令: nix --extra-experimental-features 'nix-command flakes' run --no-write-lock-file 'https://github.com/${dots_repo}/archive/${dots_branch}.tar.gz'"
      exit 1
    fi

    if [ ! -f "${TMP_WORKDIR}/install.sh" ] || [ ! -d "${TMP_WORKDIR}/nixos" ]; then
      error "解压后的仓库内容不完整，请确认 ${archive_url} 可正常访问。"
      exit 1
    fi

    # 切勿使用 exec：保持父进程存活以确保子脚本结束后触发 EXIT trap 自动清理 TMP_WORKDIR
    local rc=0
    if [ ! -t 0 ] && [ "$ASSUME_YES" -eq 0 ] && ( : </dev/tty ) 2>/dev/null; then
      IRANRAN_DOTS_BOOTSTRAPPED=1 bash "${TMP_WORKDIR}/install.sh" "$@" </dev/tty || rc=$?
    else
      IRANRAN_DOTS_BOOTSTRAPPED=1 bash "${TMP_WORKDIR}/install.sh" "$@" || rc=$?
    fi
    exit "$rc"
  fi

  # 场景 B：从只读目录运行（如 `nix run` 挂载的只读 /nix/store，或任意无写权限的源目录）
  if [ ! -w "$script_dir" ] || [ ! -w "${script_dir}/nixos" ] || [[ "$script_dir" == /nix/store/* ]]; then
    if [ "${IRANRAN_DOTS_BOOTSTRAPPED:-0}" = "1" ]; then
      error "临时工作目录不可写: ${script_dir}"
      exit 1
    fi

    TMP_WORKDIR="$(mktemp -d "${TMPDIR:-/tmp}/iranran-dots.XXXXXX")"
    trap 'chmod -R u+w "$TMP_WORKDIR" 2>/dev/null || true; rm -rf "$TMP_WORKDIR"' EXIT

    info "检测到只读配置目录 (${script_dir})，正在复制到可写临时目录执行..."
    cp -R "${script_dir}/." "${TMP_WORKDIR}/"
    # 立即恢复整棵临时目录的用户写权限（/nix/store 拷出的目录/文件默认为 0555/0444，不恢复会导致覆写 host.nix 报错）
    chmod -R u+w "$TMP_WORKDIR"

    # 切勿使用 exec：确保退出时父进程 EXIT trap 自动删除临时目录，本地零残留
    local rc=0
    if [ ! -t 0 ] && [ "$ASSUME_YES" -eq 0 ] && ( : </dev/tty ) 2>/dev/null; then
      IRANRAN_DOTS_BOOTSTRAPPED=1 bash "${TMP_WORKDIR}/install.sh" "$@" </dev/tty || rc=$?
    else
      IRANRAN_DOTS_BOOTSTRAPPED=1 bash "${TMP_WORKDIR}/install.sh" "$@" || rc=$?
    fi
    exit "$rc"
  fi

  REPO_ROOT="$script_dir"
}

# 命令执行包装器：--dry-run 模式下只打印待执行命令而不真正执行
run_cmd() {
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '[DRY-RUN]'
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
  fi
}

# 带默认值的文本输入提示（非交互或 --yes 时直接返回默认值）
prompt_default() {
  local label="$1"
  local default_val="$2"
  local reply=""

  if ! is_interactive; then
    printf '%s' "$default_val"
    return 0
  fi

  read -r -p "${label} [${default_val}]: " reply || true
  if [ -z "$reply" ]; then
    printf '%s' "$default_val"
  else
    printf '%s' "$reply"
  fi
}

# 是/否确认提示（第二个参数指定默认选项 Y 或 N）
prompt_confirm() {
  local question="$1"
  local default_yes="${2:-Y}"
  local hint="[Y/n]"
  local reply=""

  if [ "$default_yes" != "Y" ]; then
    hint="[y/N]"
  fi

  if ! is_interactive; then
    [ "$default_yes" = "Y" ]
    return
  fi

  read -r -p "${question} ${hint}: " reply || true
  reply="${reply:-$default_yes}"
  case "$reply" in
    y|Y|yes|YES) return 0 ;;
    *) return 1 ;;
  esac
}

# --- 系统识别与方案菜单扫描 ---------------------------------------------------

# 读取 /etc/os-release 中的 ID 字段识别当前 Linux 发行版（可通过 --os 覆盖）
detect_os() {
  if [ -n "$OPT_OS" ]; then
    printf '%s' "$OPT_OS"
    return 0
  fi

  if [ -r /etc/os-release ]; then
    local id_line=""
    id_line="$(grep -E '^ID=' /etc/os-release | head -n 1 | cut -d= -f2- | tr -d '"' | tr -d "'")"
    if [ -n "$id_line" ]; then
      printf '%s' "${id_line,,}"
      return 0
    fi
  fi

  printf 'unknown'
}

# 扫描仓库根目录中所有包含子方案的系统目录，用于不支持当前系统时给出友好列表
list_available_os() {
  local dir name sub has_profile
  for dir in "$REPO_ROOT"/*/; do
    [ -d "$dir" ] || continue
    name="$(basename "$dir")"
    case "$name" in
      .*|scripts|docs) continue ;;
    esac
    has_profile=0
    for sub in "$dir"*/; do
      if [ -d "$sub" ]; then
        has_profile=1
        break
      fi
    done
    if [ "$has_profile" -eq 1 ]; then
      printf '%s\n' "$name"
    fi
  done
}

# 扫描 <repo_root>/<os>/*/ 下的桌面方案并读取 DESCRIPTION 文件生成编号选择菜单
select_desktop_profile() {
  local os_dir="$1"
  local -a profiles=()
  local dir name desc idx choice

  for dir in "$os_dir"/*/; do
    [ -d "$dir" ] || continue
    name="$(basename "$dir")"
    profiles+=("$name")
  done

  if [ "${#profiles[@]}" -eq 0 ]; then
    error "目录 ${os_dir} 下未找到任何桌面环境方案。"
    exit 1
  fi

  # 若命令行已通过 --de 指定方案，校验目录存在后直接采用
  if [ -n "$OPT_DE" ]; then
    if [ -d "${os_dir}/${OPT_DE}" ]; then
      printf '%s' "$OPT_DE"
      return 0
    fi
    error "未找到桌面环境方案: ${os_dir}/${OPT_DE}"
    printf '可选方案:\n' >&2
    for name in "${profiles[@]}"; do
      printf '  - %s\n' "$name" >&2
    done
    exit 1
  fi

  # 展示带简介的交互式桌面方案菜单
  printf '\n检测到以下可用桌面环境方案 (%s):\n' "$(basename "$os_dir")" >&2
  for idx in "${!profiles[@]}"; do
    name="${profiles[$idx]}"
    desc=""
    if [ -r "${os_dir}/${name}/DESCRIPTION" ]; then
      desc="$(head -n 1 "${os_dir}/${name}/DESCRIPTION")"
    fi
    if [ -n "$desc" ]; then
      printf '  [%d] %s — %s\n' "$((idx + 1))" "$name" "$desc" >&2
    else
      printf '  [%d] %s\n' "$((idx + 1))" "$name" >&2
    fi
  done

  if ! is_interactive; then
    info "非交互模式，默认选择: ${profiles[0]}" >&2
    printf '%s' "${profiles[0]}"
    return 0
  fi

  while true; do
    read -r -p "请选择方案编号 [1]: " choice || true
    choice="${choice:-1}"
    if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#profiles[@]}" ]; then
      printf '%s' "${profiles[$((choice - 1))]}"
      return 0
    fi
    warn "请输入 1 到 ${#profiles[@]} 之间的有效数字。"
  done
}

# --- 按用途分类的 4 大软件选择菜单 --------------------------------------------

# 将浏览器编号或名称字符串标准化并去重
parse_browser_tokens() {
  local raw="$1"
  local normalized="${raw//,/ }"
  local token item
  local -a selected=()

  for token in $normalized; do
    case "${token,,}" in
      1|firefox)              item="firefox" ;;
      2|microsoft-edge|edge)  item="microsoft-edge" ;;
      3|google-chrome|chrome) item="google-chrome" ;;
      4|chromium)             item="chromium" ;;
      *)
        warn "忽略无效浏览器选项: ${token}"
        continue
        ;;
    esac
    if [[ " ${selected[*]:-} " != *" ${item} "* ]]; then
      selected+=("$item")
    fi
  done

  if [ "${#selected[@]}" -eq 0 ]; then
    warn "未匹配到有效浏览器，回退为默认: firefox"
    selected=("firefox")
  fi

  printf '%s' "${selected[*]}"
}

# 第 1 类：🌐 浏览器（Browsers）— 支持单选或多选，直接回车默认仅选 firefox
select_browsers() {
  local reply=""

  if [ -n "$OPT_BROWSERS" ]; then
    parse_browser_tokens "$OPT_BROWSERS"
    return 0
  fi

  printf '\n--- [1/4] 🌐 浏览器（Browsers）— 支持单选或多选，直接回车默认仅选 firefox ---\n' >&2
  printf '  [1] firefox         — Firefox（默认，官方 nixpkgs，原生 Wayland）\n' >&2
  printf '  [2] microsoft-edge  — Microsoft Edge（官方 nixpkgs，Wayland + Fcitx5 IME）\n' >&2
  printf '  [3] google-chrome   — Google Chrome（官方 nixpkgs，Wayland + Fcitx5 IME）\n' >&2
  printf '  [4] chromium        — Chromium（官方 nixpkgs，Wayland + Fcitx5 IME）\n' >&2

  if ! is_interactive; then
    printf 'firefox'
    return 0
  fi

  read -r -p "请输入浏览器编号（空格/逗号分隔）[1]: " reply || true
  reply="${reply:-1}"
  parse_browser_tokens "$reply"
}

# 第 2 类：🤖 AI 编程与效率工具（AI & Agent Tools）— 直接回车默认全选
select_ai_tools() {
  local reply="" token normalized
  local app_orca="false"
  local app_claude="false"
  local app_codex="false"
  local app_agy="false"
  local app_dsh="false"
  local app_magpie="false"

  printf '\n--- [2/4] 🤖 AI 编程与效率工具（AI & Agent Tools）— 直接回车默认全选，输入 none/0 跳过 ---\n' >&2
  printf '  [1] orca        — Orca AI Agent IDE（官方 AppImage + 应用内自更新）\n' >&2
  printf '  [2] claude-code — Claude Code 终端 Agent（官方 nixpkgs: pkgs.claude-code）\n' >&2
  printf '  [3] codex       — OpenAI Codex 终端 Agent（官方 nixpkgs: pkgs.codex）\n' >&2
  printf '  [4] agy         — Google Antigravity CLI（官方 nixpkgs: pkgs.antigravity-cli）\n' >&2
  printf '  [5] dsh         — DeepSeek Harness + dsh-tui（官方 nixpkgs: pkgs.deepseek-harness + TUI 插件）\n' >&2
  printf '  [6] magpie      — Magpie 多 AI 模型订阅与路由网关（作者官方 Flake: yetone/magpie-releases）\n' >&2

  if ! is_interactive; then
    printf 'true true true true true true'
    return 0
  fi

  read -r -p "请选择 AI 工具 [全部: 1 2 3 4 5 6]: " reply || true
  if [ -z "$reply" ] || [ "${reply,,}" = "all" ]; then
    printf 'true true true true true true'
    return 0
  fi

  if [ "${reply,,}" = "none" ] || [ "$reply" = "0" ]; then
    printf 'false false false false false false'
    return 0
  fi

  normalized="${reply//,/ }"
  for token in $normalized; do
    case "${token,,}" in
      1|orca|orca-ide)              app_orca="true" ;;
      2|claude-code|claude)         app_claude="true" ;;
      3|codex)                      app_codex="true" ;;
      4|agy|antigravity|antigravity-cli) app_agy="true" ;;
      5|dsh|dsh-tui|deepseek-harness) app_dsh="true" ;;
      6|magpie)                     app_magpie="true" ;;
      *)                            warn "忽略无效 AI 工具选项: ${token}" ;;
    esac
  done

  printf '%s %s %s %s %s %s' "$app_orca" "$app_claude" "$app_codex" "$app_agy" "$app_dsh" "$app_magpie"
}

# 第 3 类：💻 开发工具与应用商店（Dev & App Store）— 直接回车默认全选
select_dev_store_apps() {
  local reply="" token normalized
  local app_vscode="false"
  local app_flatpak="false"
  local app_bazaar="false"

  printf '\n--- [3/4] 💻 开发工具与应用商店（Dev & App Store）— 直接回车默认全选，输入 none/0 跳过 ---\n' >&2
  printf '  [1] vscode  — Visual Studio Code（官方 nixpkgs，Wayland + Fcitx5 IME）\n' >&2
  printf '  [2] flatpak — Flatpak 沙盒支持与 Flathub 仓库（官方 services.flatpak）\n' >&2
  printf '  [3] bazaar  — Bazaar 现代图形应用商店（官方 nixpkgs: pkgs.bazaar，勾选时自动启用 flatpak）\n' >&2

  if ! is_interactive; then
    printf 'true true true'
    return 0
  fi

  read -r -p "请选择开发工具与应用商店 [全部: 1 2 3]: " reply || true
  if [ -z "$reply" ] || [ "${reply,,}" = "all" ]; then
    printf 'true true true'
    return 0
  fi

  if [ "${reply,,}" = "none" ] || [ "$reply" = "0" ]; then
    printf 'false false false'
    return 0
  fi

  normalized="${reply//,/ }"
  for token in $normalized; do
    case "${token,,}" in
      1|vscode|code) app_vscode="true" ;;
      2|flatpak)     app_flatpak="true" ;;
      3|bazaar)      app_bazaar="true" ;;
      *)             warn "忽略无效开发/商店选项: ${token}" ;;
    esac
  done

  # Bazaar 依赖 Flatpak 运行时，若勾选 Bazaar 但未选 Flatpak 则自动联动开启
  if [ "$app_bazaar" = "true" ] && [ "$app_flatpak" = "false" ]; then
    info "已选择 bazaar，自动一并启用 flatpak 依赖。" >&2
    app_flatpak="true"
  fi

  printf '%s %s %s' "$app_vscode" "$app_flatpak" "$app_bazaar"
}

# 第 4 类：💬 社交与游戏娱乐（Social & Gaming）— 直接回车默认全选
select_social_gaming_apps() {
  local reply="" token normalized
  local app_qq="false"
  local app_wechat="false"
  local app_steam="false"

  printf '\n--- [4/4] 💬 社交与游戏娱乐（Social & Gaming）— 直接回车默认全选，输入 none/0 跳过 ---\n' >&2
  printf '  [1] qq     — Linux QQ（官方 nixpkgs: pkgs.qq，Wayland + Fcitx5 IME）\n' >&2
  printf '  [2] wechat — Linux 微信（官方 nixpkgs: pkgs.wechat，通过 xwayland-satellite 运行）\n' >&2
  printf '  [3] steam  — Steam 游戏平台（官方 programs.steam，含 32 位图形驱动与局域网传输）\n' >&2

  if ! is_interactive; then
    printf 'true true true'
    return 0
  fi

  read -r -p "请选择社交与游戏娱乐软件 [全部: 1 2 3]: " reply || true
  if [ -z "$reply" ] || [ "${reply,,}" = "all" ]; then
    printf 'true true true'
    return 0
  fi

  if [ "${reply,,}" = "none" ] || [ "$reply" = "0" ]; then
    printf 'false false false'
    return 0
  fi

  normalized="${reply//,/ }"
  for token in $normalized; do
    case "${token,,}" in
      1|qq)     app_qq="true" ;;
      2|wechat) app_wechat="true" ;;
      3|steam)  app_steam="true" ;;
      *)        warn "忽略无效社交/游戏选项: ${token}" ;;
    esac
  done

  printf '%s %s %s' "$app_qq" "$app_wechat" "$app_steam"
}

# --- 本机环境探测辅助函数 -----------------------------------------------------

# 探测 Nix 架构三元组（如 x86_64-linux、aarch64-linux）
detect_nix_system() {
  local arch
  arch="$(uname -m 2>/dev/null || echo x86_64)"
  case "$arch" in
    x86_64|amd64) printf 'x86_64-linux' ;;
    aarch64|arm64) printf 'aarch64-linux' ;;
    *) printf '%s-linux' "$arch" ;;
  esac
}

# 优先从现有 /etc/nixos/configuration.nix 或 /etc/localtime 读取时区，默认 Asia/Shanghai
detect_timezone() {
  local tz=""
  if [ -r /etc/nixos/configuration.nix ]; then
    tz="$(grep -E 'time\.timeZone\s*=' /etc/nixos/configuration.nix 2>/dev/null | head -n 1 | sed -E 's/.*"([^"]+)".*/\1/' || true)"
  fi
  if [ -z "$tz" ] && [ -L /etc/localtime ]; then
    tz="$(readlink -f /etc/localtime 2>/dev/null | sed -n 's|.*/zoneinfo/||p' || true)"
  fi
  printf '%s' "${tz:-Asia/Shanghai}"
}

# 读取本机已有的 system.stateVersion 以平滑衔接已有 NixOS 安装，未检测到时默认 26.11
detect_state_version() {
  local sv=""
  if [ -r /etc/nixos/configuration.nix ]; then
    sv="$(grep -E 'system\.stateVersion\s*=' /etc/nixos/configuration.nix 2>/dev/null | head -n 1 | sed -E 's/.*"([^"]+)".*/\1/' || true)"
  fi
  printf '%s' "${sv:-26.11}"
}

# 若为 Legacy BIOS 引导，尝试从已有配置读取 grub.device，默认 /dev/sda
detect_grub_device() {
  local dev=""
  if [ -r /etc/nixos/configuration.nix ]; then
    dev="$(grep -E 'boot\.loader\.grub\.device\s*=' /etc/nixos/configuration.nix 2>/dev/null | head -n 1 | sed -E 's/.*"([^"]+)".*/\1/' || true)"
  fi
  printf '%s' "${dev:-/dev/sda}"
}

# 非破坏性初始化用户配置文件：仅在目标路径不存在时复制，绝不覆盖用户修改或 Rime 词库
seed_file_if_missing() {
  local src="$1"
  local dst="$2"
  if [ ! -r "$src" ]; then
    return 0
  fi
  if [ -e "$dst" ]; then
    info "保留已有用户配置: ${dst}"
    return 0
  fi
  run_cmd mkdir -p "$(dirname "$dst")"
  run_cmd cp "$src" "$dst"
  run_cmd chmod u+w "$dst"
  info "已初始化用户配置: ${dst}"
}

# 以目标普通用户身份执行用户级初始化命令（避免以 root 执行时误写入 /root）
run_as_target_user() {
  local target_user="$1"
  shift
  if [ "${EUID:-$(id -u)}" -eq 0 ]; then
    if [ -n "$target_user" ] && [ "$target_user" != "root" ] && id "$target_user" >/dev/null 2>&1; then
      sudo -u "$target_user" -H "$@"
    else
      return 2
    fi
  else
    "$@"
  fi
}

# --- NixOS 专属部署流程 -------------------------------------------------------

install_nixos() {
  local profile_name="$1"
  local profile_dir="${REPO_ROOT}/nixos/${profile_name}"

  if [ ! -f "${profile_dir}/flake.nix" ]; then
    error "未找到 Flake 入口文件: ${profile_dir}/flake.nix"
    exit 1
  fi

  info "已选择 NixOS 方案: ${profile_name} (${profile_dir})"

  # 第 1 步：检查并复制本机硬件配置 /etc/nixos/hardware-configuration.nix
  local sys_hw="/etc/nixos/hardware-configuration.nix"
  local target_hw="${profile_dir}/hardware-configuration.nix"

  if [ ! -f "$sys_hw" ]; then
    warn "未检测到 ${sys_hw}。"
    if [ "$DRY_RUN" -eq 1 ]; then
      info "[DRY-RUN] 实际运行时将询问并执行: sudo nixos-generate-config"
    elif prompt_confirm "是否现在运行 sudo nixos-generate-config 生成硬件配置？" "Y"; then
      sudo nixos-generate-config
    else
      error "缺少 ${sys_hw}，无法继续部署。请先运行 sudo nixos-generate-config 后重试。"
      exit 1
    fi
  fi

  if [ -f "$sys_hw" ]; then
    info "复制硬件配置: ${sys_hw} -> ${target_hw}"
    # 确保目标目录可写并先移除可能残留的只读旧文件（如从 /nix/store 拷贝而来），避免覆写报 Permission denied
    run_cmd chmod u+w "$profile_dir"
    if [ -e "$target_hw" ]; then
      run_cmd rm -f "$target_hw"
    fi
    run_cmd cp "$sys_hw" "$target_hw"
    run_cmd chmod u+w "$target_hw"
  elif [ "$DRY_RUN" -eq 1 ]; then
    info "[DRY-RUN] 将复制 ${sys_hw} -> ${target_hw}"
  fi

  # 第 2 步：自动探测并交互确认主机基础参数
  local default_user="${SUDO_USER:-${USER:-iranran}}"
  local default_host
  default_host="$(hostname 2>/dev/null || echo dux-niri)"
  default_host="${default_host:-dux-niri}"
  local default_system
  default_system="$(detect_nix_system)"
  local default_tz
  default_tz="$(detect_timezone)"
  local default_sv
  default_sv="$(detect_state_version)"
  local default_efi="false"
  if [ -d /sys/firmware/efi ]; then
    default_efi="true"
  fi
  local default_grub
  default_grub="$(detect_grub_device)"

  printf '\n--- 主机参数确认（直接回车采用默认值）---\n'
  local username hostname system_arch timezone efi_mode grub_device state_version
  username="$(prompt_default "用户名 (username)" "$default_user")"
  hostname="$(prompt_default "主机名 (hostname)" "$default_host")"
  system_arch="$(prompt_default "系统架构 (system)" "$default_system")"
  timezone="$(prompt_default "时区 (timeZone)" "$default_tz")"
  efi_mode="$(prompt_default "是否 UEFI 引导 (true/false)" "$default_efi")"
  if [ "$efi_mode" != "true" ] && [ "$efi_mode" != "false" ]; then
    warn "无效布尔值 '${efi_mode}'，自动回退为 ${default_efi}"
    efi_mode="$default_efi"
  fi
  if [ "$efi_mode" = "false" ]; then
    grub_device="$(prompt_default "BIOS GRUB 设备 (grubDevice)" "$default_grub")"
  else
    grub_device="$default_grub"
  fi
  state_version="$(prompt_default "NixOS stateVersion" "$default_sv")"

  # 第 3 步：选择是否启用国内镜像源（USTC/TUNA Nix 二进制缓存 + SJTU Flathub）
  local use_mirror="false"
  if [ -n "$OPT_MIRROR" ]; then
    use_mirror="$OPT_MIRROR"
    info "已通过命令行参数设置国内镜像源: useMirror=${use_mirror}"
  else
    printf '\n--- 国内镜像源设置 ---\n'
    if prompt_confirm "是否启用国内镜像源加速（USTC/TUNA Nix 缓存 + SJTU Flathub）？" "N"; then
      use_mirror="true"
    fi
  fi

  # 第 4 步：按用途分类依次选择 4 类软件（浏览器 / AI 工具 / 开发与商店 / 社交与游戏）

  # 4.1 浏览器（默认仅 firefox）
  local selected_browsers_str
  selected_browsers_str="$(select_browsers)"
  local browsers_nix="" b
  for b in $selected_browsers_str; do
    if [ -n "$browsers_nix" ]; then
      browsers_nix="${browsers_nix} \"${b}\""
    else
      browsers_nix="\"${b}\""
    fi
  done

  # 4.2 AI 编程与效率工具（默认全选）
  local app_orca app_claude app_codex app_agy app_dsh app_magpie
  read -r app_orca app_claude app_codex app_agy app_dsh app_magpie <<< "$(select_ai_tools)"
  [ -n "$OPT_ORCA" ]        && app_orca="$OPT_ORCA"
  [ -n "$OPT_CLAUDE_CODE" ] && app_claude="$OPT_CLAUDE_CODE"
  [ -n "$OPT_CODEX" ]       && app_codex="$OPT_CODEX"
  [ -n "$OPT_AGY" ]         && app_agy="$OPT_AGY"
  [ -n "$OPT_DSH" ]         && app_dsh="$OPT_DSH"
  [ -n "$OPT_MAGPIE" ]      && app_magpie="$OPT_MAGPIE"

  # 4.3 开发工具与应用商店（默认全选）
  local app_vscode app_flatpak app_bazaar
  read -r app_vscode app_flatpak app_bazaar <<< "$(select_dev_store_apps)"
  [ -n "$OPT_VSCODE" ]  && app_vscode="$OPT_VSCODE"
  [ -n "$OPT_FLATPAK" ] && app_flatpak="$OPT_FLATPAK"
  [ -n "$OPT_BAZAAR" ]  && app_bazaar="$OPT_BAZAAR"
  if [ "$app_bazaar" = "true" ] && [ "$app_flatpak" = "false" ]; then
    info "已启用 bazaar，自动联动开启 flatpak 依赖。"
    app_flatpak="true"
  fi

  # 4.4 社交与游戏娱乐（默认全选）
  local app_qq app_wechat app_steam
  read -r app_qq app_wechat app_steam <<< "$(select_social_gaming_apps)"
  [ -n "$OPT_QQ" ]     && app_qq="$OPT_QQ"
  [ -n "$OPT_WECHAT" ] && app_wechat="$OPT_WECHAT"
  [ -n "$OPT_STEAM" ]  && app_steam="$OPT_STEAM"

  # 第 5 步：生成并写入 nixos/<profile>/host.nix
  local host_nix_file="${profile_dir}/host.nix"
  local host_nix_content
  host_nix_content="$(cat <<EOF
# 由 ./install.sh 自动生成的主机配置文件（目标主机: ${hostname}）
{
  # 基础主机与引导参数
  username = "${username}";
  hostname = "${hostname}";
  system = "${system_arch}";
  timeZone = "${timezone}";
  locale = "zh_CN.UTF-8";
  efi = ${efi_mode};
  grubDevice = "${grub_device}";
  stateVersion = "${state_version}";

  # 国内镜像源开关（true 时使用 USTC/TUNA Nix 缓存，保留官方源兜底）
  useMirror = ${use_mirror};

  # 1. 浏览器（Browsers，均来自官方 nixpkgs）
  browsers = [ ${browsers_nix} ];

  # 2. AI 编程与效率工具（AI & Agent Tools）
  enableOrca = ${app_orca};
  enableClaudeCode = ${app_claude};
  enableCodex = ${app_codex};
  enableAgy = ${app_agy};
  enableDsh = ${app_dsh};
  enableMagpie = ${app_magpie};

  # 3. 开发工具与应用商店 & 4. 社交与游戏娱乐（均来自官方 nixpkgs）
  apps = {
    # 开发工具与应用商店
    vscode = ${app_vscode};
    flatpak = ${app_flatpak};
    bazaar = ${app_bazaar};

    # 社交与游戏娱乐
    qq = ${app_qq};
    wechat = ${app_wechat};
    steam = ${app_steam};
  };
}
EOF
)"

  if [ "$DRY_RUN" -eq 1 ]; then
    info "[DRY-RUN] 将写入 ${host_nix_file}:"
    printf '%s\n' "$host_nix_content"
  else
    # 确保目标目录可写并先删除可能为只读的旧 host.nix，防止重定向写入时报 Permission denied
    chmod u+w "$profile_dir"
    rm -f "$host_nix_file"
    printf '%s\n' "$host_nix_content" > "$host_nix_file"
    chmod u+w "$host_nix_file"
    info "已更新主机配置: ${host_nix_file}"
  fi

  # 第 6 步：Flake 路径求值兼容处理
  # - 若存在本地 .git 仓库：执行 git add --intent-to-add 避免 Flake 忽略未跟踪文件，使用 "<dir>#<host>"
  # - 若无 .git（如远程 tarball 临时解压目录或 /nix/store 拷贝目录）：显式使用 "path:<dir>#<host>"
  local flake_ref=""
  if [ -e "${REPO_ROOT}/.git" ] && command -v git >/dev/null 2>&1 && git -C "$REPO_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    info "标记 Flake 所需文件为 Git intent-to-add（避免 Flake 忽略未跟踪文件）..."
    run_cmd git -C "$REPO_ROOT" add --intent-to-add -- "$target_hw" "$host_nix_file"
    flake_ref="${profile_dir}#${hostname}"
  else
    info "当前工作目录不含 .git，使用 path: 前缀确保 Nix Flakes 完整读取新生成的配置。"
    flake_ref="path:${profile_dir}#${hostname}"
  fi

  # 第 7 步：执行 nixos-rebuild switch；通过 sudo env 显式透传 NIX_CONFIG 实验特性
  # （全新裸 NixOS 在首次 switch 生效前 /etc/nix/nix.conf 尚未开启 nix-command flakes，且 sudo 会清空普通用户环境变量）；
  # 若启用国内镜像，首次重建即附加 --option extra-substituters 立即加速
  local -a rebuild_cmd=(
    sudo env "NIX_CONFIG=extra-experimental-features = nix-command flakes"
    nixos-rebuild switch --flake "$flake_ref"
  )
  if [ "$use_mirror" = "true" ]; then
    rebuild_cmd+=(--option extra-substituters "$CN_NIX_SUBSTITUTERS")
  fi

  printf '\n即将执行系统切换命令:\n '
  printf ' %q' "${rebuild_cmd[@]}"
  printf '\n\n'

  if [ "$DRY_RUN" -eq 1 ]; then
    info "[DRY-RUN] 跳过实际 nixos-rebuild switch。"
  else
    if ! command -v nixos-rebuild >/dev/null 2>&1; then
      error "未找到 nixos-rebuild 命令，请确认当前处于 NixOS 环境。"
      exit 1
    fi
    if prompt_confirm "确认现在执行 nixos-rebuild switch 吗？" "Y"; then
      "${rebuild_cmd[@]}"
    else
      warn "已取消系统重建。你稍后可手动运行上述命令。"
      exit 0
    fi
  fi

  # 第 8 步：非破坏性同步用户目录初始配置（已存在则保留，绝不覆盖个人 Rime 词库与自定义配置）
  local target_home
  if [ "$username" = "${USER:-}" ] && [ -n "${HOME:-}" ]; then
    target_home="$HOME"
  else
    target_home="/home/${username}"
  fi

  if [ -d "$target_home" ] || [ "$DRY_RUN" -eq 1 ]; then
    seed_file_if_missing "${profile_dir}/config/niri/config.kdl" "${target_home}/.config/niri/config.kdl"
    seed_file_if_missing "${profile_dir}/config/kitty/kitty.conf" "${target_home}/.config/kitty/kitty.conf"
    seed_file_if_missing "${profile_dir}/config/fcitx5/rime/default.custom.yaml" "${target_home}/.local/share/fcitx5/rime/default.custom.yaml"
    seed_file_if_missing "${profile_dir}/config/fcitx5/themes/Matugen/theme.conf" "${target_home}/.local/share/fcitx5/themes/Matugen/theme.conf"
  fi

  # 识别目标普通用户，避免后续用户态初始化（dsh-setup / orca-setup）以 root 误写 /root
  local target_user="${SUDO_USER:-${USER:-$username}}"
  if [ "$target_user" = "root" ] && [ -n "$username" ] && [ "$username" != "root" ]; then
    target_user="$username"
  fi

  # 第 9 步：若启用了 Flatpak / Bazaar，自动添加 Flathub 远程源（启用镜像时切换至 SJTU 国内镜像）
  if [ "$app_flatpak" = "true" ] || [ "$app_bazaar" = "true" ]; then
    info "配置 Flatpak Flathub 远程源..."
    if [ "$DRY_RUN" -eq 1 ]; then
      run_cmd flatpak remote-add --if-not-exists flathub "$FLATHUB_REPO_URL"
      if [ "$use_mirror" = "true" ]; then
        run_cmd flatpak remote-modify flathub "--url=${FLATHUB_CN_MIRROR}"
      fi
      if [ "$app_bazaar" = "true" ]; then
        info "[DRY-RUN] Bazaar 已通过 NixOS 原生包 pkgs.bazaar 声明安装（若环境中缺失则回退至 flatpak install flathub io.github.kolunmi.Bazaar）。"
      fi
    elif command -v flatpak >/dev/null 2>&1; then
      flatpak remote-add --if-not-exists flathub "$FLATHUB_REPO_URL" || warn "添加 Flathub 源失败，请联网后重试。"
      if [ "$use_mirror" = "true" ]; then
        flatpak remote-modify flathub "--url=${FLATHUB_CN_MIRROR}" || warn "切换 SJTU Flathub 镜像失败，仍保留默认 Flathub。"
      fi
      # 兜底机制：若极端情况下原生 pkgs.bazaar 不在 PATH，则通过 Flatpak 安装 io.github.kolunmi.Bazaar
      if [ "$app_bazaar" = "true" ] && ! command -v bazaar >/dev/null 2>&1; then
        info "未检测到原生 bazaar 命令，回退通过 Flatpak 安装 io.github.kolunmi.Bazaar ..."
        flatpak install -y --noninteractive flathub io.github.kolunmi.Bazaar || warn "Flatpak 安装 Bazaar 失败，可稍后手动安装。"
      fi
    else
      warn "当前 PATH 中未检测到 flatpak 命令，重新登录后可手动执行: flatpak remote-add --if-not-exists flathub ${FLATHUB_REPO_URL}"
    fi
  fi

  # 第 10 步：若勾选了 dsh，可选立即初始化 dsh-tui 社区插件（核心 dsh 已由官方 pkgs.deepseek-harness 原生安装）
  if [ "$app_dsh" = "true" ]; then
    if [ "$DRY_RUN" -eq 1 ]; then
      info "[DRY-RUN] 实际重建后将以用户 ${target_user} 身份运行 dsh-setup 为官方 dsh 注册 dsh-tui 插件。"
    elif command -v dsh-setup >/dev/null 2>&1; then
      if prompt_confirm "是否现在联网运行 dsh-setup 为 DeepSeek Harness 注册 dsh-tui 插件？" "Y"; then
        local dsh_rc=0
        run_as_target_user "$target_user" dsh-setup || dsh_rc=$?
        if [ "$dsh_rc" -eq 2 ]; then
          warn "检测到当前为 root 且未能识别目标普通用户，已跳过自动注册；请切换普通用户后执行 dsh-setup。"
        elif [ "$dsh_rc" -ne 0 ]; then
          warn "dsh-setup 执行失败，稍后可在终端手动运行 dsh-setup 重试。"
        fi
      else
        info "已跳过 dsh-setup；首次在终端运行 dsh-tui 时会自动注册插件。"
      fi
    else
      info "提示：重新登录或打开新终端后，可运行 dsh-setup 注册 dsh-tui 插件。"
    fi
  fi

  # 第 11 步：若勾选了 Orca，以目标普通用户身份下载最新 AppImage 并生成 .desktop 快捷方式
  if [ "$app_orca" = "true" ]; then
    if [ "$DRY_RUN" -eq 1 ]; then
      info "[DRY-RUN] 实际重建后将以用户 ${target_user} 身份运行 orca-setup 下载最新 orca-linux.AppImage 并生成 ~/.local/share/applications/orca.desktop。"
    elif command -v orca-setup >/dev/null 2>&1; then
      if prompt_confirm "是否现在联网运行 orca-setup 下载最新 Orca AppImage 并生成桌面快捷方式？" "Y"; then
        local orca_rc=0
        run_as_target_user "$target_user" orca-setup || orca_rc=$?
        if [ "$orca_rc" -eq 2 ]; then
          warn "检测到当前为 root 且未能识别目标普通用户，已跳过自动下载以避免写入 /root/Applications；请切换普通用户后执行 orca-setup。"
        elif [ "$orca_rc" -ne 0 ]; then
          warn "orca-setup 下载失败（可能是网络暂无法访问 GitHub），不影响系统安装；请稍后以普通用户执行 orca-setup 即可。"
        fi
      else
        info "已跳过 orca-setup；稍后可随时运行 orca-setup 下载，或直接运行 orca-ide 自动初始化。"
      fi
    else
      info "提示：重新登录或打开新终端后，可运行 orca-setup 下载最新 Orca AppImage 并生成桌面快捷方式。"
    fi
  fi

  # 按 4 大用途分类输出部署摘要与后续操作指引
  printf '\n============================================================\n'
  info "NixOS (${profile_name}) 配置部署完成！"
  printf '已选配置摘要:\n'
  printf '  - 镜像源加速:         %s\n' "$use_mirror"
  printf '  - Flake 引用路径:     %s\n' "$flake_ref"
  printf '  [1] 🌐 浏览器:        %s\n' "$selected_browsers_str"
  printf '  [2] 🤖 AI 编程工具:   orca=%s claude-code=%s codex=%s agy=%s dsh=%s magpie=%s\n' \
    "$app_orca" "$app_claude" "$app_codex" "$app_agy" "$app_dsh" "$app_magpie"
  printf '  [3] 💻 开发与商店:    vscode=%s flatpak=%s bazaar=%s\n' \
    "$app_vscode" "$app_flatpak" "$app_bazaar"
  printf '  [4] 💬 社交与游戏:    qq=%s wechat=%s steam=%s\n' \
    "$app_qq" "$app_wechat" "$app_steam"
  printf '下一步建议:\n'
  printf '  1. 重启系统以进入 Dux Greeter + Niri 桌面会话。\n'
  printf '  2. 登录后可在终端运行 dms setup colors / dms setup layout（勿覆盖自定义快捷键）。\n'
  printf '  3. Fcitx5 雾凇拼音切换快捷键为 Super+空格（或轻按左右 Shift）。\n'
  if [ "$app_dsh" = "true" ]; then
    printf '  4. 使用 DeepSeek Harness 前请设置 DEEPSEEK_API_KEY，并运行 dsh 或 dsh-tui。\n'
  fi
  if [ "$app_orca" = "true" ]; then
    printf '  5. 启动 Orca AI Agent IDE：按 Super+Z 搜索 Orca，或在终端运行 orca-ide（更新/重装可运行 orca-setup）。\n'
  fi
  if [ "$app_claude" = "true" ] || [ "$app_codex" = "true" ] || [ "$app_agy" = "true" ] || [ "$app_magpie" = "true" ]; then
    printf '  6. 其余已启用 AI 工具可直接在终端或开始菜单启动（claude / codex / agy / magpie）。\n'
  fi
  printf '============================================================\n'
}

# --- 主入口 -------------------------------------------------------------------

main() {
  parse_args "$@"
  bootstrap_if_needed "$@"

  local os_id
  os_id="$(detect_os)"
  info "检测到系统标识 (OS ID): ${os_id}"

  # 检查仓库中是否存在对应系统目录，不存在时列出已有目录并友好退出
  local os_dir="${REPO_ROOT}/${os_id}"
  if [ ! -d "$os_dir" ]; then
    error "当前系统 '${os_id}' 暂未在本仓库提供配置目录 (${os_dir})。"
    printf '仓库中已支持的系统目录:\n' >&2
    local avail
    avail="$(list_available_os || true)"
    if [ -n "$avail" ]; then
      while IFS= read -r item; do
        printf '  - %s\n' "$item" >&2
      done <<< "$avail"
    else
      printf '  (无)\n' >&2
    fi
    printf '提示：可使用 --os <id> 手动指定系统目录，或参考 README.md 添加新系统支持。\n' >&2
    exit 1
  fi

  local profile
  profile="$(select_desktop_profile "$os_dir")"

  # 按系统分派到对应安装处理器（便于未来扩展 arch / cachyos 等发行版）
  case "$os_id" in
    nixos)
      install_nixos "$profile"
      ;;
    *)
      error "已找到目录 ${os_dir}/${profile}，但 install.sh 尚未实现 '${os_id}' 的安装处理器。"
      exit 1
      ;;
  esac
}

main "$@"

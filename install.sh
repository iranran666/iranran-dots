#!/usr/bin/env bash
# =============================================================================
# iranran-dots 一键安装与部署脚本
#
# 用途:
#   在已安装好基础 Linux 发行版（当前支持 NixOS，架构可扩展至 arch/cachyos 等）上，
#   自动检测当前系统、扫描可选桌面环境方案，并交互式完成主机参数、镜像源、浏览器、
#   常用软件选择与系统重建部署。
#
# 常用参数:
#   --os <id>      手动指定系统目录（默认自动读取 /etc/os-release 中的 ID）
#   --de <name>    手动指定桌面方案目录（如 dux-niri）
#   --mirror       强制启用国内镜像源（USTC/TUNA Nix 缓存 + SJTU Flathub）
#   --no-mirror    强制关闭国内镜像源
#   --orca         强制启用 Orca AI Agent IDE（AppImage 原生直跑 + 自更新）
#   --no-orca      强制禁用 Orca AI Agent IDE
#   --dry-run      仅预演检测与生成过程，不改写任何文件也不执行系统重建
#   -h, --help     输出完整帮助说明
# =============================================================================
set -euo pipefail

# 获取脚本所在仓库根目录的绝对路径
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$SCRIPT_DIR"

# 命令行可选参数初始值
OPT_OS=""
OPT_DE=""
OPT_MIRROR=""
OPT_ORCA=""
DRY_RUN=0

# 国内镜像源与 Flathub 地址常量
CN_NIX_SUBSTITUTERS="https://mirrors.ustc.edu.cn/nix-channels/store https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store"
FLATHUB_REPO_URL="https://dl.flathub.org/repo/flathub.flatpakrepo"
FLATHUB_CN_MIRROR="https://mirror.sjtu.edu.cn/flathub"

# --- 通用日志与交互辅助函数 ---------------------------------------------------

info()  { printf '[INFO] %s\n' "$*"; }
warn()  { printf '[WARN] %s\n' "$*" >&2; }
error() { printf '[ERROR] %s\n' "$*" >&2; }

# 输出脚本使用说明
usage() {
  cat <<'EOF'
iranran-dots 安装脚本

用法:
  ./install.sh [选项]

选项:
  --os <id>       指定系统目录（默认自动读取 /etc/os-release 中的 ID，如 nixos）
  --de <name>     指定桌面环境方案目录（如 dux-niri）
  --mirror        强制启用国内镜像源（USTC/TUNA Nix 缓存 + SJTU Flathub）
  --no-mirror     强制关闭国内镜像源
  --orca          强制启用 Orca AI Agent IDE（AppImage 原生直跑 + 自更新）
  --no-orca       强制禁用 Orca AI Agent IDE
  --dry-run       仅预演检测与配置步骤，不修改文件也不执行系统重建
  -h, --help      显示此帮助信息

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
      --mirror)
        OPT_MIRROR="true"
        shift
        ;;
      --no-mirror)
        OPT_MIRROR="false"
        shift
        ;;
      --orca)
        OPT_ORCA="true"
        shift
        ;;
      --no-orca)
        OPT_ORCA="false"
        shift
        ;;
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

# 带默认值的文本输入提示（非交互标准输入时直接返回默认值）
prompt_default() {
  local label="$1"
  local default_val="$2"
  local reply=""

  if [ ! -t 0 ]; then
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

  if [ ! -t 0 ]; then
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

  if [ ! -t 0 ]; then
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

# --- 交互式软件与浏览器选择 ---------------------------------------------------

# 交互选择浏览器（支持空格/逗号分隔多选，直接回车默认仅选 firefox）
select_browsers() {
  local reply="" token normalized item
  local -a selected=()

  printf '\n--- 浏览器选择（支持单选或多选，空格/逗号分隔；直接回车默认仅选 firefox）---\n' >&2
  printf '  [1] firefox         (默认，原生 Wayland)\n' >&2
  printf '  [2] microsoft-edge  (Wayland + Fcitx5 IME)\n' >&2
  printf '  [3] google-chrome   (Wayland + Fcitx5 IME)\n' >&2
  printf '  [4] chromium        (Wayland + Fcitx5 IME)\n' >&2

  if [ ! -t 0 ]; then
    printf 'firefox'
    return 0
  fi

  read -r -p "请输入浏览器编号 [1]: " reply || true
  reply="${reply:-1}"
  normalized="${reply//,/ }"

  # 逐项解析并去重，同时兼容输入编号或浏览器名称
  for token in $normalized; do
    case "${token,,}" in
      1|firefox)             item="firefox" ;;
      2|microsoft-edge|edge) item="microsoft-edge" ;;
      3|google-chrome|chrome) item="google-chrome" ;;
      4|chromium)            item="chromium" ;;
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

# 交互选择常用软件（直接回车默认全选 flatpak/bazaar/steam/qq/wechat/orca；输入 none 或 0 全部跳过）
select_optional_apps() {
  local reply="" token normalized
  local app_flatpak="false"
  local app_bazaar="false"
  local app_steam="false"
  local app_qq="false"
  local app_wechat="false"
  local app_orca="false"

  printf '\n--- 可选常用软件（直接回车默认全选；输入编号如 "1 2 3" 可部分选择，输入 none 跳过全部）---\n' >&2
  printf '  [1] flatpak  — Flatpak 沙盒应用支持与 Flathub 源\n' >&2
  printf '  [2] bazaar   — Bazaar (Flathub 现代图形应用商店，勾选时自动启用 flatpak)\n' >&2
  printf '  [3] steam    — Steam 游戏平台（含 32 位图形驱动与局域网传输）\n' >&2
  printf '  [4] qq       — Linux QQ（Wayland + Fcitx5 IME）\n' >&2
  printf '  [5] wechat   — Linux 微信（通过 xwayland-satellite 运行）\n' >&2
  printf '  [6] orca     — Orca AI Agent IDE（AppImage 原生直跑，支持应用内自更新）\n' >&2

  if [ ! -t 0 ]; then
    printf 'true true true true true true'
    return 0
  fi

  read -r -p "请选择需要安装的软件 [全部: 1 2 3 4 5 6]: " reply || true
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
      1|flatpak)      app_flatpak="true" ;;
      2|bazaar)       app_bazaar="true" ;;
      3|steam)        app_steam="true" ;;
      4|qq)           app_qq="true" ;;
      5|wechat)       app_wechat="true" ;;
      6|orca|orca-ide) app_orca="true" ;;
      *)              warn "忽略无效软件选项: ${token}" ;;
    esac
  done

  # Bazaar 依赖 Flatpak 运行时，若勾选 Bazaar 但未选 Flatpak 则自动联动开启
  if [ "$app_bazaar" = "true" ] && [ "$app_flatpak" = "false" ]; then
    info "已选择 bazaar，自动一并启用 flatpak 依赖。" >&2
    app_flatpak="true"
  fi

  printf '%s %s %s %s %s %s' "$app_flatpak" "$app_bazaar" "$app_steam" "$app_qq" "$app_wechat" "$app_orca"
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
  info "已初始化用户配置: ${dst}"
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
    run_cmd cp "$sys_hw" "$target_hw"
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

  # 第 4 步：选择需要安装的浏览器（默认 firefox）并拼装为 Nix 列表字面量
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

  # 第 5 步：选择可选常用软件（默认全选 flatpak / bazaar / steam / qq / wechat / orca）
  local app_flatpak app_bazaar app_steam app_qq app_wechat app_orca
  read -r app_flatpak app_bazaar app_steam app_qq app_wechat app_orca <<< "$(select_optional_apps)"
  if [ -n "$OPT_ORCA" ]; then
    app_orca="$OPT_ORCA"
    info "已通过命令行参数设置 Orca: enableOrca=${app_orca}"
  fi

  # 生成并写入 nixos/<profile>/host.nix
  local host_nix_file="${profile_dir}/host.nix"
  local host_nix_content
  host_nix_content="$(cat <<EOF
# 由 ./install.sh 自动生成的主机配置文件（目标主机: ${hostname}）
{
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
  # 已选浏览器列表
  browsers = [ ${browsers_nix} ];

  # 可选常用软件开关
  apps = {
    flatpak = ${app_flatpak};
    bazaar = ${app_bazaar};
    steam = ${app_steam};
    qq = ${app_qq};
    wechat = ${app_wechat};
  };

  # 启用 NixOS AppImage 原生直跑支持并安装 Orca AI Agent IDE（保留应用内自动更新能力）
  enableOrca = ${app_orca};
}
EOF
)"

  if [ "$DRY_RUN" -eq 1 ]; then
    info "[DRY-RUN] 将写入 ${host_nix_file}:"
    printf '%s\n' "$host_nix_content"
  else
    printf '%s\n' "$host_nix_content" > "$host_nix_file"
    info "已更新主机配置: ${host_nix_file}"
  fi

  # 第 6 步：防踩坑 —— Nix Flakes 在 Git 仓库中会忽略未跟踪的新文件，
  # 对新复制/生成的 hardware-configuration.nix 与 host.nix 执行 intent-to-add 使其对 Flake 可见
  if command -v git >/dev/null 2>&1 && git -C "$REPO_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    info "标记 Flake 所需文件为 Git intent-to-add（避免 Flake 忽略未跟踪文件）..."
    run_cmd git -C "$REPO_ROOT" add --intent-to-add -- "$target_hw" "$host_nix_file"
  fi

  # 第 7 步：执行 nixos-rebuild switch；若启用国内镜像，首次重建即附加 --option extra-substituters 立即加速
  local flake_ref="${profile_dir}#${hostname}"
  local -a rebuild_cmd=(sudo nixos-rebuild switch --flake "$flake_ref")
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

  # 第 10 步：可选立即初始化 DeepSeek Harness (dsh 与 dsh-tui)
  if [ "$DRY_RUN" -eq 1 ]; then
    info "[DRY-RUN] 实际重建后可运行 dsh-setup 初始化 DeepSeek Harness (dsh + dsh-tui)。"
  elif command -v dsh-setup >/dev/null 2>&1; then
    if prompt_confirm "是否现在联网运行 dsh-setup 安装 DeepSeek Harness (dsh + dsh-tui)？" "Y"; then
      if [ "${EUID:-$(id -u)}" -eq 0 ] && [ -n "${SUDO_USER:-}" ]; then
        sudo -u "$SUDO_USER" -H dsh-setup || warn "dsh-setup 执行失败，稍后可在终端手动运行 dsh-setup 重试。"
      else
        dsh-setup || warn "dsh-setup 执行失败，稍后可在终端手动运行 dsh-setup 重试。"
      fi
    else
      info "已跳过 dsh-setup；首次在终端运行 dsh 或 dsh-tui 时会自动初始化。"
    fi
  else
    info "提示：重新登录或打开新终端后，可运行 dsh-setup 初始化 dsh 与 dsh-tui。"
  fi

  # 第 11 步：若勾选了 Orca，以目标普通用户身份下载最新 AppImage 并生成 .desktop 快捷方式（避免写入 /root/Applications）
  if [ "$app_orca" = "true" ]; then
    local orca_target_user="${SUDO_USER:-${USER:-$username}}"
    if [ "$orca_target_user" = "root" ] && [ -n "$username" ] && [ "$username" != "root" ]; then
      orca_target_user="$username"
    fi

    if [ "$DRY_RUN" -eq 1 ]; then
      info "[DRY-RUN] 实际重建后将以用户 ${orca_target_user} 身份运行 orca-setup 下载最新 orca-linux.AppImage 并生成 ~/.local/share/applications/orca.desktop。"
    elif command -v orca-setup >/dev/null 2>&1; then
      if prompt_confirm "是否现在联网运行 orca-setup 下载最新 Orca AppImage 并生成桌面快捷方式？" "Y"; then
        if [ "${EUID:-$(id -u)}" -eq 0 ]; then
          if [ -n "$orca_target_user" ] && [ "$orca_target_user" != "root" ] && id "$orca_target_user" >/dev/null 2>&1; then
            sudo -u "$orca_target_user" -H orca-setup || warn "orca-setup 下载失败（可能是网络暂无法访问 GitHub），不影响系统安装；请稍后以普通用户执行 orca-setup 即可。"
          else
            warn "检测到当前为 root 且未能识别目标普通用户，已跳过自动下载以避免写入 /root/Applications；请切换普通用户后执行 orca-setup。"
          fi
        else
          orca-setup || warn "orca-setup 下载失败（可能是网络暂无法访问 GitHub），不影响系统安装；请稍后在终端执行 orca-setup 即可。"
        fi
      else
        info "已跳过 orca-setup；稍后可随时运行 orca-setup 下载，或直接运行 orca-ide 自动初始化。"
      fi
    else
      info "提示：重新登录或打开新终端后，可运行 orca-setup 下载最新 Orca AppImage 并生成桌面快捷方式。"
    fi
  fi

  # 输出部署摘要与后续操作指引
  printf '\n============================================================\n'
  info "NixOS (${profile_name}) 配置部署完成！"
  printf '已选配置摘要:\n'
  printf '  - 镜像源加速: %s\n' "$use_mirror"
  printf '  - 浏览器:     %s\n' "$selected_browsers_str"
  printf '  - 可选软件:   flatpak=%s bazaar=%s steam=%s qq=%s wechat=%s orca=%s\n' \
    "$app_flatpak" "$app_bazaar" "$app_steam" "$app_qq" "$app_wechat" "$app_orca"
  printf '下一步建议:\n'
  printf '  1. 重启系统以进入 Dux Greeter + Niri 桌面会话。\n'
  printf '  2. 登录后可在终端运行 dms setup colors / dms setup layout（勿覆盖自定义快捷键）。\n'
  printf '  3. 使用 DeepSeek Harness 前请设置 DEEPSEEK_API_KEY，并运行 dsh 或 dsh-tui。\n'
  printf '  4. Fcitx5 雾凇拼音切换快捷键为 Super+空格（或轻按左右 Shift）。\n'
  if [ "$app_orca" = "true" ]; then
    printf '  5. 启动 Orca AI Agent IDE：按 Super+Z 搜索 Orca，或在终端运行 orca-ide（重新下载或刷新快捷方式可运行 orca-setup）。\n'
  fi
  printf '============================================================\n'
}

# --- 主入口 -------------------------------------------------------------------

main() {
  parse_args "$@"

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

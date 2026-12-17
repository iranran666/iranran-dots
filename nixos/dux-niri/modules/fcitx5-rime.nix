# Fcitx5 + Rime 雾凇拼音 (rime-ice) 中文输入法模块（全部采用官方 nixpkgs 原生包）
# 配置风格与快捷键参考 SHORiN-KiWATA/shorin-dux-niri，并针对 NixOS Wayland 环境做了非破坏性适配
{
  config,
  lib,
  pkgs,
  host,
  ...
}:
let
  username = host.username or "iranran";
  userHome = "/home/${username}";
  rimeCustomSrc = ../config/fcitx5/rime/default.custom.yaml;
  matugenThemeSrc = ../config/fcitx5/themes/Matugen/theme.conf;
in
{
  # 启用 Fcitx5 输入法框架
  # 说明：config/niri/config.kdl 中通过 `spawn-at-startup "fcitx5" "-d" "--replace"` 启动守护进程，
  # 既确保完整继承 Niri Wayland 会话环境变量，又能安全替换 XDG 自启动实例，避免重复抢占协议。
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5 = {
      # 启用原生 Wayland 输入法前端（text-input-v3），避免 GTK/Electron 闪烁与告警
      waylandFrontend = true;
      # 安装 Fcitx5 插件：注入 pkgs.rime-ice 雾凇拼音词库的 fcitx5-rime、GTK/Qt 前端与图形配置工具
      addons = [
        (pkgs.fcitx5-rime.override {
          rimeDataPkgs = [ pkgs.rime-ice ];
        })
        pkgs.fcitx5-gtk
        pkgs.qt6Packages.fcitx5-qt
        pkgs.qt6Packages.fcitx5-configtool
      ];

      # 声明式默认配置会生成到 /etc/xdg/fcitx5/{config,profile,conf/classicui.conf}
      # 保持 ignoreUserConfig = false（默认），确保 ~/.local/share/fcitx5 下的个人 Rime 词库与用户自定义配置永久保留
      settings = {
        # 全局热键与输入行为配置（对应 /etc/xdg/fcitx5/config）
        globalOptions = {
          Hotkey = {
            # 按住切换键修饰键时允许轮换切换输入法
            EnumerateWithTriggerKeys = true;
            EnumerateForwardKeys = "";
            EnumerateBackwardKeys = "";
            # 轮换输入法时不跳过第一项（英文键盘）
            EnumerateSkipFirst = false;
            # 单按修饰键（如轻按左右 Shift）触发切换的超时判定（毫秒）
            ModifierOnlyKeyTimeout = 250;
          };
          # 主切换快捷键：Super+空格（Niri 中刻意不绑定 Mod+Space，完全留给此处）
          "Hotkey/TriggerKeys" = {
            "0" = "Super+space";
            "1" = "Zenkaku_Hankaku";
            "2" = "Hangul";
          };
          "Hotkey/ActivateKeys" = {
            "0" = "Hangul_Hanja";
          };
          "Hotkey/DeactivateKeys" = {
            "0" = "Hangul_Romaja";
          };
          # 备用切换键：轻按左 Shift 或右 Shift 快速切换中英文
          "Hotkey/AltTriggerKeys" = {
            "0" = "Shift_L";
            "1" = "Shift_R";
          };
          # 输入法分组前后切换热键
          "Hotkey/EnumerateGroupForwardKeys" = {
            "0" = "Super+space";
          };
          "Hotkey/EnumerateGroupBackwardKeys" = {
            "0" = "Shift+Super+space";
          };
          # 候选词翻页快捷键（方向键上下翻页）
          "Hotkey/PrevPage" = {
            "0" = "Up";
          };
          "Hotkey/NextPage" = {
            "0" = "Down";
          };
          # 候选词逐项移动快捷键（Tab / Shift+Tab）
          "Hotkey/PrevCandidate" = {
            "0" = "Shift+Tab";
          };
          "Hotkey/NextCandidate" = {
            "0" = "Tab";
          };
          # 切换内嵌预编辑文本显示
          "Hotkey/TogglePreedit" = {
            "0" = "Control+Alt+P";
          };
          Behavior = {
            # 新窗口默认不激活中文输入法（初始为英文键盘）
            ActiveByDefault = false;
            # 窗口重新聚焦时不重置输入状态
            resetStateWhenFocusIn = "No";
            # 不同应用之间不共享输入状态
            ShareInputState = "No";
            # 在程序中启用预编辑文本显示
            PreeditEnabledByDefault = true;
            # 切换输入法时弹出紧凑的输入法提示气泡
            ShowInputMethodInformation = true;
            showInputMethodInformationWhenFocusIn = false;
            CompactInputMethodInformation = true;
            ShowFirstInputMethodInformation = true;
            # 每页显示 5 个候选词
            DefaultPageSize = 5;
            OverrideXkbOption = false;
            CustomXkbOption = "";
            EnabledAddons = "";
            DisabledAddons = "";
            # 启动时预加载默认输入法，减少首次切换延迟
            PreloadInputMethod = true;
            # 密码输入框中禁止启用输入法与预编辑，保障安全
            AllowInputMethodForPassword = false;
            ShowPreeditForPassword = false;
            AutoSavePeriod = 0;
          };
        };

        # 输入法分组配置（对应 /etc/xdg/fcitx5/profile）
        # 仅保留英文键盘 keyboard-us 与 rime（省略未安装的 mozc，防止切换轮空）
        inputMethod = {
          "Groups/0" = {
            Name = "默认";
            "Default Layout" = "us";
            DefaultIM = "rime";
          };
          "Groups/0/Items/0" = {
            Name = "keyboard-us";
            Layout = "";
          };
          "Groups/0/Items/1" = {
            Name = "rime";
            Layout = "";
          };
          GroupOrder = {
            "0" = "默认";
          };
        };

        # ClassicUI 候选框界面配置（对应 /etc/xdg/fcitx5/conf/classicui.conf）
        addons.classicui.globalSection = {
          # 竖排候选列表 + 支持鼠标滚轮翻页
          "Vertical Candidate List" = true;
          WheelForPaging = true;
          Font = "Sans Serif 11";
          MenuFont = "Sans Serif 10";
          TrayFont = "Sans Serif 10";
          TrayOutlineColor = "#000000";
          TrayTextColor = "#ffffff";
          PreferTextIcon = false;
          ShowLayoutNameInIcon = true;
          UseInputMethodLanguageToDisplayText = true;
          # 默认使用 Matugen 主题（下方会预置默认 Material 3 深色 theme.conf，避免缺失主题回退异常）
          Theme = "Matugen";
          DarkTheme = "default-dark";
          UseDarkTheme = false;
          # 支持桌面强调色与 Wayland 分数缩放（高分屏清晰不模糊）
          UseAccentColor = true;
          PerScreenDPI = false;
          ForceWaylandDPI = 0;
          EnableFractionalScale = true;
        };
      };
    };
  };

  # Wayland 兼容输入法环境变量
  # 说明：在 waylandFrontend = true 下刻意不全局设置 GTK_IM_MODULE，让 GTK/Wayland 原生走 text-input-v3；
  # XMODIFIERS 保障 XWayland 应用，QT_IM_MODULES 优先 Wayland 并回退 fcitx，SDL_IM_MODULE 适配游戏/SDL 应用
  environment.sessionVariables = {
    XMODIFIERS = "@im=fcitx";
    QT_IM_MODULES = "wayland;fcitx";
    SDL_IM_MODULE = "fcitx";
  };

  # 在 /etc 下保留参考副本，便于查看或手动恢复默认配置
  environment.etc = {
    "iranran-dots/fcitx5/rime/default.custom.yaml".source = rimeCustomSrc;
    "iranran-dots/fcitx5/themes/Matugen/theme.conf".source = matugenThemeSrc;
  };

  # 首次系统激活时非破坏性初始化用户 Rime 配置（启用雾凇拼音）与默认 Matugen 主题；
  # 若用户目录已有文件则绝不覆盖，完整保护个人 Rime 词库与后续 matugen 动态生成的主题文件
  system.activationScripts.fcitx5RimeSeed = lib.stringAfter [ "users" ] ''
    if id "${username}" >/dev/null 2>&1 && [ -d "${userHome}" ]; then
      install -d -m 0755 -o "${username}" -g users "${userHome}/.local/share/fcitx5/rime"
      if [ ! -e "${userHome}/.local/share/fcitx5/rime/default.custom.yaml" ]; then
        install -m 0644 -o "${username}" -g users "${rimeCustomSrc}" "${userHome}/.local/share/fcitx5/rime/default.custom.yaml"
      fi

      install -d -m 0755 -o "${username}" -g users "${userHome}/.local/share/fcitx5/themes/Matugen"
      if [ ! -e "${userHome}/.local/share/fcitx5/themes/Matugen/theme.conf" ]; then
        install -m 0644 -o "${username}" -g users "${matugenThemeSrc}" "${userHome}/.local/share/fcitx5/themes/Matugen/theme.conf"
      fi
    fi
  '';
}

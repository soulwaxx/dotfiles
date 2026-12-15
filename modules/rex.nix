{
  config,
  lib,
  pkgs,
  ...
}:
let
  theme = config.dotfiles.theme.current;
  p = theme.palette;
  # Keep the ID of the corrected theme imported by Rex, so applying Nix
  # updates that theme in place and leaves the original stock import alone.
  mocha = "custom-15FBAC1E-2A33-4DAD-AE30-9616AF80A00F";
  macchiato = "custom-D0944761-B6BC-41A3-99B7-D7677967C2A0";
  preferences = pkgs.writeText "rex-macos.json" (
    builtins.toJSON {
      # Rex 1.0 stores client settings in UserDefaults, not init.lua. Own only
      # portable settings, not window/session state, host IDs, or remote control.
      settings = {
        "Workspace.appearance" = "system";
        "Workspace.darkThemeID" = mocha;
        "Workspace.lightThemeID" = "merino-light";
        "Workspace.activityGrouping" = "priority";
        "Workspace.inactivePaneFadeMode" = "both";
        "Workspace.interfaceStyle" = "useTheme";
        "Workspace.notificationPosition" = "top-right";
        "Workspace.prefersGeneratedTitles" = true;
        "Workspace.shellIconTheme" = "themed";
        "Workspace.sidebarPosition" = "left";
        "Workspace.tabBarEdge" = "top";
        "Workspace.tabIconColorMode" = "activeTabs";
        "Workspace.tabIconTintMode" = "off";
        "Workspace.tabStyle" = "horizontal";
        "Workspace.terminalCellHeightPercent" = 1.06;
        "Workspace.terminalCopyOnSelect" = true;
        "Workspace.terminalCursorBlinkIntervalMilliseconds" = 0;
        "Workspace.terminalCursorBlinkUsesCustomInterval" = false;
        "Workspace.terminalCursorStyle" = "block";
        "Workspace.terminalFontName" = theme.font.mono;
        "Workspace.terminalFontPointSize" = 13.5;
        "Workspace.terminalFontSmoothing" = true;
        # Approximate Ghostty's thickened Regular face with the installed Medium face.
        "Workspace.terminalFontStyle" = "Medium";
        # Keep the ANSI and true colors unchanged, as in Ghostty.
        "Workspace.terminalImproveTextContrast" = false;
        "Workspace.terminalUseThemePalette" = false;
        "Workspace.terminalOptionKeyBehavior" = "leftActsAsAlt";
        "Workspace.terminalPaddingColor" = "extend";
        "Workspace.terminalPaddingX" = 12.0;
        "Workspace.terminalPaddingY" = 12.0;
        "Workspace.terminalSelectionBackground" = "theme";
        "Workspace.terminalSelectionForeground" = "theme";
        "Workspace.terminalUsesDisplayP3" = true;
        "Workspace.usesPaneGlass" = false;
        "Workspace.usesStandardInactiveWindowPaneStyles" = true;
        # Homebrew remains the updater, rather than Sparkle.
        SUAutomaticallyUpdate = false;
        SUEnableAutomaticChecks = false;
      };
      themes = [
        {
          id = mocha;
          name = "Catppuccin Mocha (Dotfiles)";
          # Ghostty overrides the bundled Mocha background, but not the
          # text color inside its cursor and selection.
          background = p.crust;
          accentText = p.base;
          foreground = p.text;
          cursor = p.rosewater;
          ansi = [
            p.surface1
            p.red
            p.green
            p.yellow
            p.blue
            p.pink
            p.teal
            p.subtext1
            p.surface2
            "#f7aec2"
            "#c2ecbf"
            "#fcd682"
            "#aeccfc"
            "#f398da"
            "#b1eae1"
            p.subtext0
          ];
        }
        {
          id = macchiato;
          name = "Catppuccin Macchiato";
          background = "#24273a";
          accentText = "#24273a";
          foreground = "#cad3f5";
          cursor = "#f4dbd6";
          ansi = [
            "#494d64"
            "#ed8796"
            "#a6da95"
            "#eed49f"
            "#8aadf4"
            "#f5bde6"
            "#8bd5ca"
            "#b8c0e0"
            "#5b6078"
            "#f2a7b2"
            "#bde3b0"
            "#f4e3c1"
            "#adc5f7"
            "#f493da"
            "#a5ded6"
            "#a5adcb"
          ];
        }
      ];
      activity =
        let
          status = sound: badgesDockIcon: alerts: {
            inherit sound badgesDockIcon;
            isEnabled = true;
            showsInTabs = true;
            showsNotification = alerts;
            playsSound = alerts;
          };
        in
        {
          working = status "loading" false false;
          done = status "success" true false;
          error = status "error" true true;
          blocked = status "attention" true true;
        };
    }
  );
  applyPreferences = pkgs.writeShellScriptBin "rex-apply-preferences" ''
    # A running client can overwrite externally written UserDefaults on quit.
    if /usr/bin/pgrep -u "$UID" -x Rex >/dev/null; then
      if [[ "''${1:-}" == --on-switch ]]; then
        echo "Warning: Rex is still running; skipped its preferences." >&2
        echo "After quitting Rex with Cmd+Q, run rex-apply-preferences from another terminal." >&2
        exit 0
      fi
      echo "Rex is still running. Quit it with Cmd+Q before applying preferences." >&2
      exit 1
    fi
    exec ${lib.getExe pkgs.python3} ${../config/rex/apply-macos-preferences.py} ${preferences}
  '';
in
{
  xdg.configFile."rex/init.lua".source =
    config.lib.file.mkOutOfStoreSymlink "${config.dotfiles.path}/config/rex/init.lua";

  home.packages = lib.optionals pkgs.stdenv.hostPlatform.isDarwin [ applyPreferences ];

  home.activation.rexMacPreferences = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run ${lib.getExe applyPreferences} --on-switch
    ''
  );
}

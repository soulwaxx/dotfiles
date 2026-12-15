{ config, lib, ... }:
let
  theme = config.dotfiles.theme.current;
  p = theme.palette;
  themeFile = "rex/dotfiles-mocha";

  # Match Ghostty's bundled Catppuccin Mocha ANSI colors. Slots 9–14 are
  # lighter variants not in the shared Catppuccin UI palette.
  ansiColors = [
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
in
{
  xdg.configFile = {
    "rex/init.lua".source =
      config.lib.file.mkOutOfStoreSymlink "${config.dotfiles.path}/config/rex/init.lua";

    "rex/dotfiles.lua".text = ''
      return {
        font = ${builtins.toJSON theme.font.mono},
        theme_path = ${builtins.toJSON "${config.xdg.configHome}/${themeFile}"},
      }
    '';

    "${themeFile}".text = ''
      ${lib.concatStringsSep "\n" (lib.imap0 (i: color: "palette = ${toString i}=${color}") ansiColors)}
      background = ${p.crust}
      foreground = ${p.text}
      cursor-color = ${p.rosewater}
      cursor-text = ${p.base}
      selection-background = ${p.rosewater}
      selection-foreground = ${p.base}
    '';
  };
}

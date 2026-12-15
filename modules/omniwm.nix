{ config, ... }:
{
  # OmniWM saves Settings edits through the link into the working tree.
  xdg.configFile."omniwm/settings.luau".source =
    config.lib.file.mkOutOfStoreSymlink "${config.dotfiles.path}/config/omniwm/settings.luau";
}

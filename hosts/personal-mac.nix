{
  username,
  ...
}:
{
  imports = [
    ../modules/darwin/system.nix
    ../modules/darwin/personal-homebrew.nix
  ];

  home-manager.users.${username} = {
    imports = [
      ../modules/profiles/base-home.nix
      ../modules/profiles/darwin-home.nix
      ../modules/profiles/personal-home.nix
      ../modules/pi-roam
    ];
    home.homeDirectory = "/Users/${username}";
    dotfiles.pi.billionContext.enable = true;
  };
}

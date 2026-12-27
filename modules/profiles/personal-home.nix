{
  imports = [
    ../host-specific/personal.nix
  ];

  # Provider and subagent models are the defaults in modules/dotfiles.nix.
  dotfiles.pi.defaultModel = "claude-opus-5-6";
}

{
  imports = [
    ../host-specific/work.nix
  ];

  dotfiles = {
    aws.mcp = {
      endpointRegion = "eu-central-1";
      operationRegion = "eu-west-1";
    };
    claude = {
      enableWorkIntegrations = true;
      # Work hosts keep no personal vault: the Drive-synced work vault is the
      # default config, and no brain shell is defined.
      obsidian.vaultPath = null;
      obsidian.workVault.enable = true;
    };
    kubernetes.enable = true;
  };
}

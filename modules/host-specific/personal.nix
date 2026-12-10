{
  config,
  ...
}:
{
  imports = [ ../ssh-allowed-signers.nix ];

  ssh.allowedSigners = [
    {
      emailConfigFile = "${config.home.homeDirectory}/.gitconfig.personal";
      keyFile = "${config.home.homeDirectory}/.ssh/git_personal.pub";
    }
  ];

  # Retain pi's long cache setting on personal hosts, including when manually
  # selecting Anthropic. Work hosts keep pi's default to avoid higher
  # per-token cache write costs on Anthropic.
  home.sessionVariables.PI_CACHE_RETENTION = "long";

  # pi-anthropic-auth labels subscription requests cc_entrypoint=sdk-cli by
  # default; users measured sdk-* labels draining the 5-hour window ~2x faster
  # than interactive or custom labels (anthropics/claude-code#97074, unconfirmed
  # by Anthropic). Send an honest custom label instead. Work hosts keep the
  # default: employer contract and admin usage attribution apply there.
  # Revisit if Anthropic documents entrypoint weighting or objects to relabeling.
  home.file.".pi/agent/extensions/pi-anthropic-auth/config.json".text = builtins.toJSON {
    entrypoint = "pi";
  };

  programs.zsh.shellAliases = {
    probook = "ssh -i ~/.ssh/probook soulwaxx@probook";
    tnas-f2-424 = "ssh -i ~/.ssh/omv omv@tnas-f2-424";
    prd-oci-vm1-arm = "ssh -i ~/.ssh/oci ubuntu@prd-oci-vm1-arm";
  };

  # Personal git identity
  programs.git = {
    includes = [ { path = "~/.gitconfig.personal"; } ];
    settings = {
      "gpg \"ssh\"".allowedSignersFile = "~/.ssh/allowed_signers";
    };
    signing = {
      key = "~/.ssh/git_personal.pub";
      format = "ssh";
      signByDefault = true;
    };
  };
}

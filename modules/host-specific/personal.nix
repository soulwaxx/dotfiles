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

  # pi: request Anthropic's 1-hour prompt cache instead of 5 minutes. Personal
  # hosts use a Claude subscription, where Claude Code also defaults its main
  # conversation to 1 hour. Work hosts pay per token and keep pi's 5-minute
  # default, since 1-hour cache writes cost 2x input instead of 1.25x. Applies
  # to all pi Anthropic requests, subagents included.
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

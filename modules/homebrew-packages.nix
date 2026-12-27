let
  # Homebrew 6+ refuses formulae/casks from untrusted third-party taps. Trust
  # is declared per tap in the Brewfile; HOMEBREW_NO_REQUIRE_TAP_TRUST is
  # deprecated (removed 2027-12-11, https://docs.brew.sh/Tap-Trust).
  trustedTap = name: {
    inherit name;
    trusted = true;
  };

  workTaps = map trustedTap [
    "argoproj/tap"
    "aws/tap"
  ];

  baseBrews = [
    "curl"
    "wget"
    "gh"
    "git"
  ];

  cloudBrews = [
    "awscli"
  ];

  # Work-only: personal-mac sets no `dotfiles.kubernetes.enable`, so shipping
  # these in commonBrews contradicted the flag that already gates k9s and the
  # Linux equivalents (modules/linux/packages.nix).
  kubernetesBrews = [
    "kubectl"
    "helm"
    "krew" # kubectl plugin manager (Linux: modules/linux/packages.nix)
    "kubectx" # kubectx/kubens
    "kustomize"
  ];

  # Standalone CLI binaries. On macOS Homebrew owns most user-facing packages;
  # Linux gets the same tools via Nix (modules/linux/packages.nix). LSPs and
  # formatters are no longer pinned by Nix here — nvim's Mason owns them on both
  # platforms. Config-generating Home Manager program modules (bat, fzf,
  # starship, atuin, git/delta, …) stay Nix-managed on both.
  cliBrews = [
    "btop"
    "chafa"
    "cmake"
    "curl-impersonate" # required by fetchContent.curl in config/pi/web-search.json
    "eza"
    "fblog"
    "fd"
    "ffmpeg"
    "glow"
    "graphviz"
    "herdr" # config lives in modules/herdr.nix
    "jq"
    "make" # GNU make (installs as gmake)
    "nixfmt" # nvim conform + treefmt parity; Mason has no darwin-arm64 nixfmt
    "p7zip"
    "poppler" # pdftoppm CLI
    "ripgrep"
    "shellcheck"
    "statix" # nvim-lint nix source; Mason only builds it slowly from cargo
    "tree-sitter-cli" # nvim-treesitter parser compilation (the plain `tree-sitter` formula ships only the library)
    "unar"
    "yazi"
    "yq" # Mike Farah's Go yq (== nixpkgs yq-go)
    "yamlfmt" # YAML formatter (parity with nvim conform); also general-purpose
  ];

  devToolchainBrews = [
    "node@26" # parity with Linux and npm-based activation scripts. An alias of `node` until Node 27, then keg-only, so PATH is declared in modules/dotfiles.nix
    "uv"
    "pre-commit"
    "rust"
    "rust-analyzer" # editor LSP parity with Linux (Linux ships it via packages.nix)
  ];

  commonBrews = baseBrews ++ cloudBrews ++ devToolchainBrews ++ cliBrews;

  darwinBrews = [
    # Linux installs neovim via Nix (programs.neovim in modules/neovim.nix).
    "neovim"
    "flock"
    "docker"
    "docker-buildx"
    "docker-compose"
    "docker-credential-helper"
    "docker-credential-helper-ecr"
    "python3"
    # Managed as a launchd service so obsidian-second-brain's semantic search
    # (features.semantic → 127.0.0.1:11434, see obsidian-second-brain.nix)
    # survives reboots instead of silently degrading to BM25-only.
    {
      name = "ollama";
      start_service = true;
      restart_service = "changed";
    }
    "ncurses"
    "imagemagick"
    "ghostscript"
    "mermaid-cli"
    # `mo uninstall` removes an app plus its leftovers (caches, prefs,
    # LaunchAgents/Daemons plists) for apps not managed as casks here, which
    # bypass onActivation.cleanup = "zap". See also `btm-reset` in aliases.nix.
    "mole"
  ];

  darwinCasks = [
    "the-unarchiver"
    "drawio"
    "spotify"
    "discord"
    "ghostty"
    "omniwm"
    "rex-app"
    "visual-studio-code"
    "obsidian"
    "orbstack"
    "font-jetbrains-mono"
    "font-jetbrains-mono-nerd-font"
    "crisp"
  ];

  # Work-host-only Homebrew packages, referenced from hosts/work-macbook.nix.
  workBrews = kubernetesBrews ++ [
    "argocd"
    "aws-sso-cli"
    "argoproj/tap/kubectl-argo-rollouts"
    "aws/tap/eks-node-viewer"
    "flyway"
    "k6"
    "keeper-commander"
    "opencode" # config lives in modules/opencode.nix
    "terraform-docs"
  ];

  workCasks = [
    "session-manager-plugin"
  ];

  # Personal-host-only Homebrew packages, referenced from hosts/personal-mac.nix.
  personalTaps = map trustedTap [
    "streetpea/streetpea"
  ];

  personalCasks = [
    "streetpea/streetpea/chiaki-ng"
  ];
in
# Only the composed lists are exported; the category bindings above are
# assembly detail and had no consumers.
{
  inherit
    workTaps
    commonBrews
    darwinBrews
    darwinCasks
    workBrews
    workCasks
    personalTaps
    personalCasks
    ;
}

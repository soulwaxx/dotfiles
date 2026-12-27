{
  config,
  lib,
  pkgs,
  rex,
  ...
}:
let
  basePackages = [
    pkgs.curl # keep: system curl on Linux is often outdated; brew not available
    pkgs.gh # keep: fast-moving; macOS uses brew gh for cadence
    pkgs.htop # linux-only complement to btop
    pkgs.unzip # macOS ships unzip via system
    pkgs.wget # keep: macOS uses brew wget for newer version
  ];

  cloudPackages = [
    pkgs.awscli2 # keep: fast-moving; macOS uses brew awscli for cadence
  ];

  kubernetesPackages = [
    pkgs.argocd # keep: ArgoCD CLI — work tool, needed on servers/NAS
    pkgs.kubectl # keep: version must match cluster; macOS uses brew kubectl
    pkgs.kubernetes-helm # keep: macOS uses brew helm for version cadence
    pkgs.krew # kubectl plugin manager
    pkgs.kubectx
    pkgs.kustomize
  ];

  # Standalone CLI binaries. macOS gets these from Homebrew
  # (modules/homebrew-packages.nix cliBrews); Linux has no brew, so Nix owns
  # them here. LSPs/formatters are not pinned — nvim's Mason owns them.
  cliPackages = [
    pkgs.btop
    pkgs.chafa
    pkgs.cmake
    pkgs.curl-impersonate # required by fetchContent.curl in config/pi/web-search.json
    pkgs.eza
    pkgs.fblog
    pkgs.fd
    pkgs.ffmpeg
    pkgs.glow
    pkgs.graphviz
    pkgs.herdr # config lives in modules/herdr.nix
    pkgs.ghostscript
    pkgs.imagemagick
    pkgs.jq
    pkgs.gnumake
    pkgs.mermaid-cli
    pkgs.nixfmt # nvim conform (nix) + treefmt parity
    pkgs.statix # nvim-lint nix source
    pkgs.p7zip
    pkgs.poppler-utils # pdftoppm CLI
    pkgs.ripgrep
    rex.packages.${pkgs.stdenv.hostPlatform.system}.default # personal server/CLI; no service
    pkgs.shellcheck
    pkgs.tree-sitter
    pkgs.unar
    pkgs.yamlfmt # YAML formatter (parity with nvim conform)
    pkgs.yazi
    pkgs.yq-go
  ];

  devToolchainPackages = [
    pkgs.cargo # rust toolchain; macOS uses brew rust
    pkgs.clippy
    pkgs.nodejs_26 # Node 26 parity with macOS Homebrew node@26
    pkgs.opentofu # Linux stays on the Nix-native Terraform-compatible CLI
    pkgs.pre-commit # keep: macOS uses brew pre-commit (python ecosystem)
    pkgs.rust-analyzer
    pkgs.rustc
    pkgs.rustfmt
    pkgs.uv # keep: fast-moving; macOS uses brew uv for cadence
  ];
in
{
  # Linux package set. macOS routes the same tools through Homebrew
  # (modules/homebrew-packages.nix); there is no cross-platform shared list.
  home.packages =
    basePackages
    ++ cloudPackages
    ++ cliPackages
    # Herd copies selections through wl-copy on Wayland desktops.
    ++ lib.optionals config.dotfiles.linux.enableDesktop [ pkgs.wl-clipboard ]
    ++ lib.optionals config.dotfiles.kubernetes.enable kubernetesPackages
    ++ devToolchainPackages;
}

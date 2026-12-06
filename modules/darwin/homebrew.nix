_:
let
  packages = import ../homebrew-packages.nix;
in
{
  homebrew = {
    enable = true;
    onActivation = {
      # nix-darwin passes `--zap --force-cleanup`, so the non-interactive
      # confirmation Homebrew requires is already supplied. Tap trust is
      # declared per tap in ../homebrew-packages.nix.
      cleanup = "zap";
      # Keep Homebrew updates/upgrades explicit via `brew-upgrade` / `cfg-upgrade`.
      autoUpdate = false;
      upgrade = false;
    };
    brews = packages.commonBrews ++ packages.darwinBrews;
    casks = packages.darwinCasks;
  };
}

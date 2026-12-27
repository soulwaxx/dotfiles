#!/usr/bin/env bash
# Pi Roam launcher (modules/pi-roam). Adds `update` and `rollback`, which Pi
# Roam lacks for its own core, and forwards every other command.
#
# Layout: releases/<version>, with `current` and `previous` links. Links are
# relative so the tree can be moved. A running server keeps its own release:
# Node resolves `current` once, at start.
set -euo pipefail

package=@earendil-works/pi-roam
root="${PI_ROAM_ROOT:-$HOME/.local/share/pi-roam}"
# Homebrew's node: Pi Roam needs a newer patch release than nixpkgs may have.
PATH="${PI_ROAM_NODE_BIN:?}:$PATH"
export PATH

entry() {
  printf '%s/node_modules/%s/dist/pi-roam.js' "$1" "$package"
}

version_of() {
  if [[ -L "$root/$1" ]]; then
    basename "$(readlink "$root/$1")"
  fi
}

point() {
  ln -sfn "releases/$2" "$root/$1"
}

prune() {
  local release version
  # A server may still run an older release and load files from it.
  if node "$(entry "$root/current")" status >/dev/null 2>&1; then
    return 0
  fi
  for release in "$root"/releases/*; do
    version="$(basename "$release")"
    if [[ "$version" != "$(version_of current)" && "$version" != "$(version_of previous)" ]]; then
      rm -rf "$release"
    fi
  done
}

update() {
  local latest current
  latest="$(npm view "$package" dist-tags.latest)"
  if [[ -z "$latest" ]]; then
    echo "pi-roam: npm reported no stable version" >&2
    return 1
  fi
  current="$(version_of current)"
  if [[ "$latest" == "$current" ]]; then
    echo "pi-roam: $current is the latest stable version"
    return 0
  fi

  mkdir -p "$root/releases"
  if [[ ! -d "$root/releases/$latest" ]]; then
    staging="$(mktemp -d "$root/.staging-XXXXXX")"
    trap 'rm -rf "$staging"' EXIT
    # No dependency needs its install script.
    npm install --prefix "$staging" --ignore-scripts --omit=dev --engine-strict \
      --no-audit --no-fund --loglevel=error "$package@$latest"
    node "$(entry "$staging")" paths >/dev/null
    mv "$staging" "$root/releases/$latest"
  fi

  if [[ -n "$current" ]]; then
    point previous "$current"
  fi
  point current "$latest"
  prune
  echo "pi-roam: ${current:-nothing} -> $latest; a running server changes at \`pi-roam restart\`"
}

rollback() {
  local current previous
  current="$(version_of current)"
  previous="$(version_of previous)"
  if [[ -z "$previous" ]]; then
    echo "pi-roam: no previous version to roll back to" >&2
    return 1
  fi
  point current "$previous"
  point previous "$current"
  echo "pi-roam: $current -> $previous; a running server changes at \`pi-roam restart\`"
}

case "${1:-}" in
  update)
    update
    ;;
  rollback)
    rollback
    ;;
  *)
    if [[ ! -L "$root/current" ]]; then
      echo "pi-roam: not installed; run \`pi-roam update\`" >&2
      exit 1
    fi
    # The server hands its environment to agents. Interactive shells hold the
    # values of ~/.secrets, so pass on only what Pi Roam and dev tools need.
    environment=()
    for name in HOME USER LOGNAME SHELL PATH TMPDIR TERM COLORTERM LANG LC_ALL LC_CTYPE SSH_AUTH_SOCK; do
      if [[ -n "${!name:-}" ]]; then
        environment+=("$name=${!name}")
      fi
    done
    exec env -i "${environment[@]}" node "$(entry "$root/current")" "$@"
    ;;
esac

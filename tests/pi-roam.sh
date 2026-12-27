#!/usr/bin/env bash
# Tests modules/pi-roam/pi-roam.sh with fake node and npm commands.
set -euo pipefail

script="$1"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin"
export HOME="$work/home" PI_ROAM_ROOT="$work/root" PI_ROAM_NODE_BIN="$work/bin"
export FAKE="$work/fake"
mkdir -p "$HOME" "$FAKE"

fail() {
  echo "FAIL: $*" >&2
  exit 1
}
is() {
  [[ "$(basename "$(readlink "$PI_ROAM_ROOT/$1")")" == "$2" ]] || fail "$1 is not $2"
}
roam() {
  "$BASH" "$script" "$@"
}

cat >"$work/bin/npm" <<EOF
#!$BASH
set -eu
if [[ "\$1" == view ]]; then
  cat "$FAKE/latest"
  exit 0
fi
[[ ! -e "$FAKE/install-fails" ]] || exit 1
while [[ \$# -gt 0 ]]; do
  if [[ "\$1" == --prefix ]]; then prefix="\$2"; fi
  spec="\$1"
  shift
done
dist="\$prefix/node_modules/@earendil-works/pi-roam/dist"
mkdir -p "\$dist"
echo "\${spec##*@}" >"\$dist/pi-roam.js"
EOF
# Without its fixed path the fake would depend on FAKE surviving env -i.
cat >"$work/bin/node" <<EOF
#!$BASH
set -eu
entry="\$1"
shift
case "\${1:-}" in
  status) [[ -e "$FAKE/running" ]] ;;
  paths) [[ ! -e "$FAKE/broken" ]] ;;
  env) env ;;
  *) echo "\$(cat "\$entry") \$*" ;;
esac
EOF
chmod +x "$work/bin/npm" "$work/bin/node"

if roam start 2>/dev/null; then fail "ran without an install"; fi
if roam rollback 2>/dev/null; then fail "rolled back without a previous version"; fi

echo 1.0.0 >"$FAKE/latest"
roam update >/dev/null
is current 1.0.0
[[ ! -e "$PI_ROAM_ROOT/previous" ]] || fail "first install set previous"
[[ "$(roam plugin update x)" == "1.0.0 plugin update x" ]] || fail "arguments not forwarded"

echo 1.1.0 >"$FAKE/latest"
touch "$FAKE/install-fails"
if roam update >/dev/null 2>&1; then fail "failed install reported success"; fi
rm "$FAKE/install-fails"
touch "$FAKE/broken"
if roam update >/dev/null 2>&1; then fail "broken release was accepted"; fi
rm "$FAKE/broken"
is current 1.0.0
[[ -z "$(find "$PI_ROAM_ROOT" -maxdepth 1 -name '.staging-*')" ]] || fail "staging left behind"

roam update >/dev/null
is current 1.1.0
is previous 1.0.0
roam rollback >/dev/null
is current 1.0.0
is previous 1.1.0
roam update >/dev/null
is current 1.1.0

# Releases stay while a server may use them, then only two are kept.
touch "$FAKE/running"
echo 1.2.0 >"$FAKE/latest"
roam update >/dev/null
[[ -d "$PI_ROAM_ROOT/releases/1.0.0" ]] || fail "pruned under a running server"
rm "$FAKE/running"
echo 1.3.0 >"$FAKE/latest"
roam update >/dev/null
[[ "$(ls "$PI_ROAM_ROOT/releases")" == $'1.2.0\n1.3.0' ]] || fail "old releases not pruned"

# Secrets exported by the interactive shell must not reach the server.
environment="$(GH_TOKEN=leak SSH_AUTH_SOCK=/agent roam env)"
[[ "$environment" != *leak* ]] || fail "environment leaked to the server"
[[ "$environment" == *"HOME=$HOME"* && "$environment" == *SSH_AUTH_SOCK=/agent* ]] ||
  fail "needed variables missing"

echo "pi-roam: ok"

#!/usr/bin/env bash
# Run from the repository: bash tests/yazi-shell.sh
set -euo pipefail

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/start" "$tmp/target" "$tmp/target with spaces"
# Extract the real shell function, not a copy of its logic.
awk '/^        y\(\) \{$/ { found=1 } found { print } found && /^        }$/ { exit }' modules/zsh/default.nix > "$tmp/function.zsh"
test -s "$tmp/function.zsh"
printf '#!%s\n' "$BASH" > "$tmp/bin/yazi"
cat >> "$tmp/bin/yazi" <<'STUB'
set -eu
[[ "$1" == 'argument with spaces' && "$2" == --cwd-file=* && $# == 2 ]]
cwd_file=${2#--cwd-file=}
printf '%s' "$cwd_file" > "$TEST_ROOT/cwd-file"
case "$TEST_CASE" in
  success|spaces) printf '%s' "$TEST_TARGET" > "$cwd_file" ;;
  cancel) : ;;
  error) printf '%s' "$TEST_TARGET" > "$cwd_file"; exit 42 ;;
  *) exit 99 ;;
esac
STUB
chmod +x "$tmp/bin/yazi"
export TEST_ROOT="$tmp" PATH="$tmp/bin:$PATH"
for case in success spaces cancel error; do
  export TEST_CASE=$case TEST_TARGET="$tmp/target with spaces"
  if [[ $case == success ]]; then TEST_TARGET="$tmp/target"; fi
  export TEST_TARGET
  zsh -f -c '
    source "$TEST_ROOT/function.zsh"
    cd "$TEST_ROOT/start"
    result=0
    y "argument with spaces" || result=$?
    expected=0
    [[ $TEST_CASE == error ]] && expected=42
    [[ $result == $expected ]] || { print -u2 "wrong status: $result"; exit 1; }
    expected_pwd="$TEST_ROOT/start"
    [[ $TEST_CASE == spaces || $TEST_CASE == success ]] && expected_pwd=$TEST_TARGET
    [[ $PWD == $expected_pwd ]] || { print -u2 "wrong cwd: $PWD"; exit 1; }
    [[ ! -e "$(<"$TEST_ROOT/cwd-file")" ]] || { print -u2 "temporary file remains"; exit 1; }
  '
  echo "PASS: shell y $case"
done

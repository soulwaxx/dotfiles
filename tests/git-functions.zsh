#!/usr/bin/env zsh
set -eu
source "${1:-modules/zsh/git-functions.zsh}"
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
export HOME=$root GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_EDITOR=true GIT_PAGER=cat
export FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.org
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.org
fail() { print -ru2 -- "$*"; exit 1; }
reject() { if "$@" </dev/null; then fail "unexpected success: $*"; fi; }
cd "$root"
reject gdbr
git init -q -b main
git commit -qm base --allow-empty
git tag main
[[ $(_git_current_branch) == main ]] || fail 'tag shadowed branch'
[[ $(_git_get_base_branch) == refs/heads/main ]] || fail 'local base missing'
git tag -d main
git switch -qc topic
print first > one
git add one
git commit -qm first
print staged > two
git add two
print amended > one
git-amend-files one
[[ $(git diff --cached --name-only) == two ]] || fail 'unrelated staged change amended'
git commit -qm second
git update-ref refs/remotes/origin/trunk main
git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/trunk
git branch -f main HEAD
print dirty >> one
out=$(gdbr)
[[ $out == *'+amended'* && $out != *dirty* ]] || fail 'wrong branch diff'
nvim() { [[ $1 == -c && $2 == 'DiffviewOpen '*...HEAD ]] && git rev-parse --verify "${${2#DiffviewOpen }%...HEAD}"; }
[[ $(gdr) == $(git rev-parse origin/trunk) ]] || fail 'wrong Diffview range'
git restore one
reject git-squash 0
reject git-squash abc
reject git-undo-hard 0
reject git-undo-soft 99
reject git-cherry-pick-interactive missing
[[ $(FZF_DEFAULT_OPTS='--filter=second' _git_pick_commits 30 HEAD) == $(git rev-parse HEAD) ]] || fail 'wrong fixup selection'
[[ $(FZF_DEFAULT_OPTS='--filter=second --accept-nth=2' git-log -1) == $(git rev-parse --short HEAD) ]] || fail 'graph hash missing'
git switch -qc replay origin/trunk
FZF_DEFAULT_OPTS='--filter= --tac' git-cherry-pick-interactive topic <<< y
[[ $(git log -2 --format=%s) == $'second\nfirst' ]] || fail 'wrong cherry-pick order'
git switch -q topic
git remote add origin "$root/remote"
git init -q --bare remote
git push -qu origin HEAD:topic
(cd remote && git-worktree-list) || fail 'bare repo worktree listing failed'
git-worktree-new "$root/other tree" other
[[ $(git -C "$root/other tree" branch --show-current) == other ]] || fail 'worktree creation failed'
git-worktree-remove "$root/other tree"
FZF_DEFAULT_OPTS='--filter=^other$' git-branch-delete
reject git show-ref --verify --quiet refs/heads/other
reject git-amend
print third > three
git add three
git commit -qm third
reject git-squash 2
before=$(git rev-parse HEAD)
if git-undo-soft 1 <<< n; then fail 'cancelled reset succeeded'; fi
[[ $(git rev-parse HEAD) == $before ]] || fail 'cancelled reset ran'
git-squash 2 <<< $'rewrite\ny'
[[ $(git rev-list --count HEAD) == 3 && $(git rev-parse 'HEAD^{tree}') == $(git rev-parse "$before^{tree}") ]] || fail 'bad squash'
git-push-force <<< topic
[[ $(git rev-parse topic) == $(git rev-parse origin/topic) ]] || fail 'force push failed'
git switch -q main
git branch merged
git push -qu origin merged
git push -q origin --delete topic merged
git-prune-local <<< y || :
reject git show-ref --verify --quiet refs/heads/merged
git show-ref --verify --quiet refs/heads/topic || fail 'pruned unmerged commits'
git switch -q --detach
reject git-push-set-upstream
reject git-push-preview
git switch -q main
# Conflicts outside the calling directory, including literal pathspecs and a deletion.
files=('a*' 'abc' $'line\nbreak' removed)
for file in $files; do print base > "$file"; done
git add -- $files
git commit -qm files
git switch -qc side
for file in $files; do print side > "$file"; done
git commit -qam side
git switch -q main
for file in $files; do print main > "$file"; done
rm removed
git commit -qam main
reject git merge side
mkdir sub
cd sub
git-resolve-all ours <<< y
[[ -z $(git ls-files -u -- :/) && ! -e ../removed && -z $(git diff --cached --name-only) ]] || fail 'incorrect resolution'
git merge --abort
reject git merge side
git-resolve-all theirs <<< y
[[ -z $(git ls-files -u -- :/) && $(git write-tree) == $(git rev-parse 'side^{tree}') ]] || fail 'incorrect theirs resolution'
git merge --abort
git remote set-url --push origin git@github.com:example/repo.git
gh() { [[ $* == *'repos/example/repo/branches/feat%2Ftest%23x%25'* ]] || return 1; print false; }
_git_require_not_protected_branch 'feat/test#x%' origin
gh() { print true; }
reject _git_require_not_protected_branch main origin
gh() { return 1; }
reject _git_require_not_protected_branch main origin
print 'Git function tests passed'

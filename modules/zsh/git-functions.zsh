#!/usr/bin/env zsh
# Git workflow helpers, sourced by interactive zsh.

# Check the terminal per call so pipes and command substitutions stay plain.
_git_styled() {
    local fd=$1 style=$2 ending=$3
    shift 3
    if [[ -t $fd ]]; then
        printf "%s%s%s$ending" "${(%)style}" "$*" "${(%):-%f%b}" >&$fd
    else
        printf "%s$ending" "$*" >&$fd
    fi
}

_git_header() { _git_styled 1 '%B%F{6}' '\n' "$*"; }
_git_info() { _git_styled 1 '%F{4}' '\n' "$*"; }
_git_success() { _git_styled 1 '%F{2}' '\n' "$*"; }
_git_warn() { _git_styled 1 '%F{3}' '\n' "$*"; }
_git_error() { _git_styled 2 '%F{1}' '\n' "$*"; }
_git_prompt() { _git_styled 1 '%B' '' "$*"; }

_git_confirm() {
    local response
    _git_prompt "$1"
    if ! IFS= read -r response || [[ ${response:l} != y ]]; then
        _git_warn 'Cancelled.'
        return 1
    fi
}

_git_require_repo() {
    # Bare repositories can still manage worktrees and inspect history.
    if ! git rev-parse --git-dir &>/dev/null; then
        _git_error 'Error: not a Git repository'
        return 1
    fi
}

_git_require_fzf() {
    _git_require_repo || return 1
    if ! command -v fzf &>/dev/null; then
        _git_error 'Error: fzf not installed'
        return 1
    fi
}

_git_current_branch() {
    _git_require_repo || return 1
    local branch
    branch=$(git branch --show-current) || return 1
    if [[ -z $branch ]]; then
        _git_error 'Error: detached HEAD (no current branch)'
        return 1
    fi
    print -r -- "$branch"
}

# Review the fetched branch; for local history operations keep preferring
# the local base unless we're on it. Never fetch as a side effect.
_git_get_base_branch() {
    local specified=${1:-} mode=${2:-local} current default branch fallback=''
    if [[ -n $specified ]]; then
        if [[ $specified == -* ]] || ! git rev-parse --verify --quiet --end-of-options "$specified^{commit}" >/dev/null; then
            _git_error "Error: invalid base commit '$specified'"
            return 1
        fi
        print -r -- "$specified"
        return
    fi

    current=$(git branch --show-current) || return 1
    default=$(git symbolic-ref --quiet refs/remotes/origin/HEAD) || default=''
    default=${default#refs/remotes/origin/}
    for branch in $default main master develop development; do
        if [[ -z $fallback ]] && git show-ref --verify --quiet "refs/heads/$branch"; then
            fallback="refs/heads/$branch"
            if [[ $mode == local && $current != "$branch" ]]; then
                break
            fi
        fi
        if git show-ref --verify --quiet "refs/remotes/origin/$branch"; then
            print -r -- "refs/remotes/origin/$branch"
            return
        fi
        if [[ $mode == local && -n $fallback ]]; then
            break
        fi
    done
    if [[ -n $fallback ]]; then
        print -r -- "$fallback"
        return
    fi
    _git_error 'Error: could not determine base branch'
    return 1
}

# Count the same range with and without upstream history. A local tip can
# hide published commits deeper in the range. Avoid a Git process per commit.
_git_confirm_if_published() {
    local range=$1 upstream total unpublished response
    upstream=$(git rev-parse --symbolic-full-name '@{u}' 2>/dev/null) || return 0
    total=$(git rev-list --count "$range" --) || return 1
    unpublished=$(git rev-list --count "$range" --not "$upstream" --) || return 1
    if [[ $total != "$unpublished" ]]; then
        _git_warn "The rewrite range includes published history ($upstream)."
        _git_prompt "Type 'rewrite' to continue rewriting published history: "
        if ! IFS= read -r response || [[ $response != rewrite ]]; then
            _git_warn 'Cancelled.'
            return 1
        fi
    fi
}

# Branch management

git-branch-delete() {
    _git_require_fzf || return 1
    local flag=-d branches selection branch failed=0
    case ${1:-} in
        -f|--force) flag=-D ;;
        '') ;;
        *) _git_error 'Usage: git-branch-delete [--force]'; return 1 ;;
    esac
    # Exclude branches checked out in any worktree, without matching names as regexes.
    branches=$(git for-each-ref --omit-empty --format='%(if)%(worktreepath)%(then)%(else)%(refname:lstrip=2)%(end)' refs/heads) || return 1
    if [[ -z $branches ]]; then
        _git_info 'No other local branches to delete.'
        return 0
    fi
    selection=$(print -r -- "$branches" | fzf --multi --preview='git log refs/heads/{} --') || return 1
    for branch in ${(f)selection}; do
        git branch "$flag" -- "$branch" || failed=1
    done
    return $failed
}

git-prune-local() {
    _git_require_repo || return 1
    _git_info 'Fetching and pruning remote references...'
    git fetch --all --prune || return 1
    local refs branch tracking failed=0
    local -a gone
    refs=$(LC_ALL=C git for-each-ref --format='%(if)%(worktreepath)%(then)%(else)%(refname:lstrip=2) %(upstream:track)%(end)' refs/heads) || return 1
    while IFS=' ' read -r branch tracking; do
        [[ $tracking == '[gone]' ]] && gone+=("$branch")
    done <<< "$refs"
    if (( ! $#gone )); then
        _git_info 'No unused branches with missing upstreams.'
        return 0
    fi
    _git_warn 'These branches have missing upstreams:'
    printf '%s\n' "${gone[@]}"
    _git_confirm 'Delete merged branches only? (y/N): ' || return 1
    for branch in "${gone[@]}"; do
        if ! git branch -d -- "$branch"; then
            _git_warn "Kept '$branch'. Review it before using git-branch-delete --force."
            failed=1
        fi
    done
    return $failed
}

# Branch review and history

gdbr() {
    _git_require_repo || return 1
    local base
    base=$(_git_get_base_branch '' remote) || return 1
    git diff --stat -p "$base...HEAD" --
}

gdr() {
    _git_require_repo || return 1
    local base oid
    base=$(_git_get_base_branch '' remote) || return 1
    # A valid ref may contain Ex command separators. Pass only an object ID.
    oid=$(git rev-parse --verify "$base^{commit}") || return 1
    nvim -c "DiffviewOpen $oid...HEAD"
}

git-compare() {
    _git_require_repo || return 1
    local left=${1:-HEAD} right
    right=$(_git_get_base_branch "${2:-}") || return 1
    _git_header "Commits in $left but not in $right:"
    git log --oneline --graph --end-of-options "$right..$left" -- || return 1
    _git_header "Commits in $right but not in $left:"
    git log --oneline --graph --end-of-options "$left..$right" --
}

git-log() {
    _git_require_fzf || return 1
    # Graph prefixes vary in width. Separate the hash from both graph and
    # subject, and omit connector-only rows from the selectable items.
    git log --graph --color=always --format='%x09%C(auto)%h%x09%s %C(dim)%cr%Creset' "$@" |
        awk -F '\t' 'NF >= 3' |
        fzf --ansi --no-sort --reverse --tiebreak=index --delimiter='\t' \
            --preview='git show --color=always {2} --' --preview-window='right:60%:wrap' \
            --bind='ctrl-d:preview-page-down,ctrl-u:preview-page-up,ctrl-f:preview-down,ctrl-b:preview-up' \
            --bind='enter:execute(git show {2} --)' \
            --header='CTRL-D/U: page down/up | CTRL-F/B: scroll | Enter: full view | ESC: quit'
}

git-history() {
    _git_require_repo || return 1
    local base count
    base=$(_git_get_base_branch "${1:-}") || return 1
    _git_header "Commits on current branch (diverged from $base):"
    git log --oneline --graph --decorate "$base..HEAD" -- || return 1
    count=$(git rev-list --count "$base..HEAD" --) || return 1
    _git_info "Total commits: $count"
}

# Commit operations

git-commit-verbose() {
    _git_require_repo || return 1
    _git_header 'Working tree (first column: staged):'
    git status --short || return 1
    _git_info 'Commit message: short subject, blank line, then details wrapped at 72 characters.'
    git commit -v "$@"
}

git-commit-template() {
    _git_require_repo || return 1
    git commit -F - --edit "$@" <<'EOF'
# Title: Brief summary (50 chars or less)


# Why this change is needed:
# -

# What was changed:
# -

# Breaking changes or notes:
# -

EOF
}

_git_check_amend() {
    _git_require_repo || return 1
    # HEAD^! selects just the tip, including for root and merge commits.
    _git_confirm_if_published 'HEAD^!'
}

git-amend() {
    _git_check_amend || return 1
    git commit --amend --no-edit "$@"
}

git-amend-msg() {
    _git_check_amend || return 1
    git commit --amend "$@"
}

git-amend-files() {
    if (( ! $# )); then
        _git_error 'Usage: git-amend-files <file1> [file2] ...'
        return 1
    fi
    _git_check_amend || return 1
    git --literal-pathspecs add -- "$@" || return 1
    git --literal-pathspecs commit --amend --only --no-edit -- "$@"
}

# Squash and rebase

_git_valid_count() {
    # Never evaluate user text as shell arithmetic or a sequence editor command.
    if [[ ! $1 =~ '^[1-9][0-9]*$' || ${#1} -gt 9 ]]; then
        _git_error 'Expected a positive decimal commit count.'
        return 1
    fi
}

git-squash() {
    _git_require_repo || return 1
    local count=${1:-} base range total merges
    local -a start
    if ! _git_valid_count "$count" || [[ $count == 1 ]]; then
        _git_error 'Usage: git-squash <number-of-commits (at least 2)> [base-branch]'
        return 1
    fi
    base=HEAD
    if [[ -n ${2:-} ]]; then
        base=$(_git_get_base_branch "$2") || return 1
        base="$base..HEAD"
    fi
    total=$(git rev-list --count --first-parent "$base" --) || return 1
    if (( count > total )); then
        _git_error "Only $total first-parent commits available."
        return 1
    fi
    if git rev-parse --verify --quiet "HEAD~$count" >/dev/null; then
        start=("HEAD~$count")
        range="HEAD~$count..HEAD"
    else
        start=(--root)
        range=HEAD
    fi
    merges=$(git rev-list --merges -1 "$range" --) || return 1
    if [[ -n $merges ]]; then
        _git_error 'Refusing to flatten merge commits. Use git-rebase-interactive instead.'
        return 1
    fi
    _git_confirm_if_published "$range" || return 1
    _git_header 'Commits to be squashed:'
    git log --oneline "$range" -- || return 1
    _git_confirm 'Continue? (y/N): ' || return 1
    # Match commands, not line numbers. Disable automatic fixup reordering.
    GIT_SEQUENCE_EDITOR="sed -i.bak '1!s/^pick /squash /'" \
        git -c rebase.abbreviateCommands=false rebase -i --no-autosquash "${start[@]}"
}

_git_rebase() {
    _git_require_repo || return 1
    local mode=$1 base
    base=$(_git_get_base_branch "${2:-}") || return 1
    _git_confirm_if_published "$base..HEAD" || return 1
    _git_info "Rebasing onto $base ($mode)..."
    case $mode in
        interactive) git rebase -i "$base" ;;
        autosquash) _git_confirm 'Continue? (y/N): ' && git rebase -i --autosquash "$base" ;;
        ours|theirs) _git_confirm 'Continue? (y/N): ' && git rebase -X "$mode" "$base" ;;
    esac
}

git-rebase-interactive() { _git_rebase interactive "${1:-}"; }
git-autosquash() { _git_rebase autosquash "${1:-}"; }

git-rebase-with-strategy() {
    case ${1:-} in
        ours|theirs) _git_rebase "$1" "${2:-}" ;;
        *) _git_error 'Usage: git-rebase-with-strategy <ours (base)|theirs (rebased branch)> [base-branch]'; return 1 ;;
    esac
}

# Interactive commit selection

_git_pick_commits() {
    _git_require_fzf || return 1
    local limit=$1 revision=$2
    shift 2
    git log --no-color --format='%H %h %s' --topo-order -n "$limit" "$revision" -- |
        fzf --with-nth=2.. --preview='git show --color=always {1} --' --accept-nth=1 "$@"
}

git-fixup() {
    _git_require_repo || return 1
    local commit=${1:-}
    if [[ -n $commit ]]; then
        shift
    else
        commit=$(_git_pick_commits 30 HEAD) || return 1
    fi
    git commit --fixup="$commit" "$@" || return 1
    _git_info 'To autosquash, run: git-autosquash'
}

git-cherry-pick-interactive() {
    _git_require_repo || return 1
    local base
    local -a history selected ordered
    base=$(_git_get_base_branch "${1:-}") || return 1
    _git_header "Select commits to cherry-pick from $base:"
    selected=("${(@f)$(_git_pick_commits 50 "HEAD..$base" --multi)}") || return 1
    # Intersect in parent-first order, independent of fzf selection order.
    history=("${(@f)$(git rev-list --topo-order --reverse -n 50 "HEAD..$base" --)}") || return 1
    ordered=("${(@)history:*selected}")
    (( $#ordered && $#ordered == $#selected )) || return 1
    _git_header 'Cherry-picking commits:'
    git log --no-walk=unsorted --oneline "${ordered[@]}" -- || return 1
    _git_confirm 'Continue? (y/N): ' || return 1
    git cherry-pick "${ordered[@]}"
}

# Undo and reset

_git_undo() {
    _git_require_repo || return 1
    local mode=$1 count=$2 target response
    _git_valid_count "$count" || return 1
    target=$(git rev-parse --verify "HEAD~$count") || return 1
    _git_confirm_if_published "$target..HEAD" || return 1
    git log --oneline "$target..HEAD" -- || return 1
    if [[ $mode == hard ]]; then
        _git_warn 'Hard reset discards staged and unstaged tracked changes, including changes unrelated to these commits.'
        _git_prompt "Type 'yes' to confirm: "
        IFS= read -r response && [[ $response == yes ]] || { _git_warn 'Cancelled.'; return 1; }
    else
        _git_confirm 'Undo these commits and keep changes staged? (y/N): ' || return 1
    fi
    git reset "--$mode" "$target" || return 1
    git status
}

git-undo-hard() { _git_undo hard "${1:-1}"; }
git-undo-soft() { _git_undo soft "${1:-1}"; }

# Conflict resolution

git-conflicts() {
    _git_require_repo || return 1
    local conflicts
    conflicts=$(git diff --name-only --diff-filter=U --) || return 1
    if [[ -z $conflicts ]]; then
        _git_info 'No conflicts found'
        return 0
    fi
    _git_header 'Files with conflicts:'
    print -r -- "$conflicts"
    _git_info 'Use git checkout --ours|--theirs -- <file> or git-resolve-all ours|theirs.'
    _git_info 'During rebase, ours is the base and theirs is the commit being replayed.'
}

# Run from the root in a subshell: diff returns repository-relative names.
git-resolve-all() (
    _git_require_repo || return 1
    local strategy=${1:-} stage root conflicts file entries
    case $strategy in
        ours) stage=2 ;;
        theirs) stage=3 ;;
        *) _git_error 'Usage: git-resolve-all <ours|theirs>'; return 1 ;;
    esac
    root=$(git rev-parse --show-toplevel) || return 1
    cd -- "$root" || return 1
    export GIT_LITERAL_PATHSPECS=1
    conflicts=$(git diff --name-only -z --diff-filter=U --) || return 1
    if [[ -z $conflicts ]]; then
        _git_info 'No conflicts to resolve'
        return 0
    fi
    git-conflicts || return 1
    _git_confirm "Resolve all using $strategy? (y/N): " || return 1
    for file in ${(0)conflicts}; do
        entries=$(git ls-files -u -- "$file") || return 1
        [[ -n $entries ]] || return 1
        if [[ $entries == *" $stage"$'\t'* ]]; then
            git checkout "--$strategy" -- "$file" || return 1
            git add -- "$file" || return 1
        else
            # A missing side of a modify/delete conflict means deletion.
            git rm -- "$file" || return 1
        fi
    done
    _git_success 'All conflicts resolved. Review and commit.'
)

# Stashes

git-stash-browse() {
    _git_require_fzf || return 1
    local stash index action
    stash=$(git stash list --format='%gd %s' | fzf --preview='git stash show -p {1}' --preview-window=right:60%) || return 1
    index=${stash%% *}
    _git_info "Selected: $stash"
    _git_header '1) Apply  2) Pop  3) Drop  4) Show  5) Cancel'
    _git_prompt 'Choose action: '
    read -r action || return 1
    case $action in
        1) git stash apply "$index" ;;
        2) git stash pop "$index" ;;
        3) _git_confirm "Drop $index? (y/N): " && git stash drop "$index" ;;
        4) git stash show -p "$index" ;;
        *) _git_warn 'Cancelled.' ;;
    esac
}

git-stash-save() {
    _git_require_repo || return 1
    if [[ -z ${1:-} ]]; then
        _git_error 'Usage: git-stash-save <message>'
        return 1
    fi
    git stash push -m "$*"
}

# Push operations

_git_require_not_protected_branch() {
    local branch=$1 remote=$2 url repo protected
    url=$(git remote get-url --push -- "$remote") || return 1
    case $url in
        git@github.com:*|git://github.com/*|ssh://git@github.com/*|https://github.com/*|http://github.com/*)
            repo=${url#*github.com[:/]}
            repo=${repo%.git} ;;
        *) return 0 ;;
    esac
    # Query the push destination, not gh's inferred repository. Never treat
    # authentication or API failures as evidence a GitHub branch is unprotected.
    local encoded=${branch//\%/%25}
    encoded=${encoded//\//%2F}
    encoded=${encoded//\#/%23}
    if ! protected=$(gh api --hostname github.com "repos/$repo/branches/$encoded" --jq '.protected'); then
        _git_error "Cannot verify protection for $remote/$branch."
        return 1
    fi
    if [[ $protected != false ]]; then
        _git_error "Refusing to rewrite protected branch '$branch'."
        return 1
    fi
}

git-push-preview() {
    local remote=${1:-origin} branch ref
    branch=$(_git_current_branch) || return 1
    ref="refs/remotes/$remote/$branch"
    if ! git show-ref --verify --quiet "$ref"; then
        _git_error "Remote branch not found: $remote/$branch"
        return 1
    fi
    _git_header "Local commits not in $remote/$branch:"
    git log --oneline --graph --decorate "$ref..HEAD" -- || return 1
    git diff --stat "$ref...HEAD" --
}

# git-push-force [target-branch] [remote]
git-push-force() {
    local branch target remote=${2:-origin} expected source response
    branch=$(_git_current_branch) || return 1
    target=${1:-$branch}
    git check-ref-format "refs/heads/$target" || return 1
    expected=$(git show-ref --verify --hash "refs/remotes/$remote/$target") || return 1
    source=$(git rev-parse --verify HEAD) || return 1
    _git_require_not_protected_branch "$target" "$remote" || return 1
    _git_warn "Force pushing $branch → $remote/$target..."
    _git_header 'Remote-only commits (< removed) and local-only commits (> added):'
    git log --left-right --oneline "$expected...$source" -- || return 1
    _git_prompt "Type target branch name to confirm '$target': "
    if ! IFS= read -r response || [[ $response != "$target" ]]; then
        _git_warn 'Cancelled.'
        return 1
    fi
    git push --force-with-lease="refs/heads/$target:$expected" -- "$remote" "${source}:refs/heads/$target"
}

git-push-set-upstream() {
    local branch remote=${1:-origin}
    branch=$(_git_current_branch) || return 1
    git push -u -- "$remote" "refs/heads/$branch"
}

# Worktrees

git-worktree-new() {
    _git_require_repo || return 1
    if [[ -z ${1:-} || -z ${2:-} ]]; then
        _git_error 'Usage: git-worktree-new <path> <branch>'
        return 1
    fi
    git worktree add -b "$2" -- "$1"
}

git-worktree-list() {
    _git_require_repo || return 1
    git worktree list
}

git-worktree-remove() {
    _git_require_repo || return 1
    if [[ -z ${1:-} ]]; then
        _git_error 'Usage: git-worktree-remove <path>'
        return 1
    fi
    git worktree remove -- "$1"
}

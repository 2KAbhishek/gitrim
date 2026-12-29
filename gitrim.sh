#!/usr/bin/env bash
# Trim unncecessary files from git repository
# Credits to various people over at stackoverflow

CWD=$PWD
SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || realpath "${BASH_SOURCE[0]}" 2>/dev/null || echo "$0")"
FZF_VERSION=""

detect_fzf_version() {
    [ -n "$FZF_VERSION" ] && return 0
    FZF_VERSION="$(fzf --version 2>/dev/null | awk '{print $1}')"
    [ -n "$FZF_VERSION" ] || FZF_VERSION="0.0.0"
}

fzf_at_least() {
    local required="$1"
    detect_fzf_version
    [[ "$(printf '%s\n%s\n' "$required" "$FZF_VERSION" | sort -V | head -n1)" == "$required" ]]
}

fzf_has_user_color() {
    if [[ "${FZF_DEFAULT_OPTS:-}" == *--color* ]]; then
        return 0
    fi
    if [[ -n "${FZF_DEFAULT_OPTS_FILE:-}" && -f "$FZF_DEFAULT_OPTS_FILE" ]] && grep -q -- '--color' "$FZF_DEFAULT_OPTS_FILE" 2>/dev/null; then
        return 0
    fi
    return 1
}

ensure_git_repo() {
    if ! git rev-parse --is-inside-work-tree &>/dev/null; then
        echo -e "\u001b[31;1mError: Not inside a git repository ($PWD).\u001b[0m" >&2
        return 1
    fi
    return 0
}

confirm_action() {
    local prompt="$1"
    local reply
    echo -en "\u001b[33;1m$prompt [y/N]: \u001b[0m"
    read -r reply
    [[ "$reply" == "y" || "$reply" == "Y" ]]
}

append_common_fzf_args() {
    local -n _args="$1"
    if ! fzf_has_user_color; then
        if fzf_at_least "0.52.0"; then
            _args+=(--color='hl:reverse,hl+:bold:reverse,selected-hl:reverse')
        else
            _args+=(--color='hl:reverse,hl+:bold:reverse')
        fi
    fi
}

append_footer_border() {
    local -n _fargs="$1"
    if fzf_at_least "0.72.0"; then
        _fargs+=(--footer-border=inline)
    else
        _fargs+=(--footer-border=line)
    fi
}

# Preview helpers
preview_repo() {
    local repo_dir="$1"
    [ -d "$repo_dir" ] || exit 0
    echo -e "\033[1;36m Repository:\033[0m $repo_dir"
    echo -e "\033[2m$(git -C "$repo_dir" remote get-url origin 2>/dev/null || echo 'No remote')\033[0m"
    echo
    git -c color.status=always --no-optional-locks -C "$repo_dir" status -sb 2>/dev/null || true
    echo
    git -c color.ui=always --no-optional-locks -C "$repo_dir" log -n 5 --oneline 2>/dev/null || true
}

preview_repo_size() {
    local repo_dir="$1"
    [ -d "$repo_dir" ] || exit 0
    echo -e "\033[1;33m󰋊 Repository Size:\033[0m"
    git -C "$repo_dir" count-objects -vH 2>/dev/null || true
    echo
    if command -v timeout &>/dev/null; then
        timeout 1 du -sh "$repo_dir/.git" 2>/dev/null || true
    else
        du -sh "$repo_dir/.git" 2>/dev/null || true
    fi
}

preview_file_content() {
    local filepath="$1"
    [ -z "$filepath" ] && exit 0
    if [ -f "$filepath" ]; then
        if command -v bat &>/dev/null; then
            bat --style=numbers --color=always --line-range=:200 "$filepath" 2>/dev/null || head -n 200 "$filepath"
        else
            head -n 200 "$filepath"
        fi
    else
        echo "(File not in current working tree — exists in git history)"
    fi
}

preview_file_history() {
    local filepath="$1"
    [ -z "$filepath" ] && exit 0
    echo -e "\033[1;35m󰜘 Git History:\033[0m $filepath"
    git -c color.ui=always log --stat -n 10 -- "$filepath" 2>/dev/null || true
}

preview_action_info() {
    local action="$1"
    case "$action" in
    1) printf '󰉋 Select Repository\n\nPick a git repository under the current directory (or home/Projects)\nto target with all subsequent gitrim operations.\n\nCurrent: %s\n' "$PWD" ;;
    2) printf '󰘬 Update Branches\n\nCreates local tracking branches for all remote branches except\nHEAD and master.\n' ;;
    3) printf '󰋊 List Largest Files\n\nInspect largest directories/files in the current repository using\ndust (if installed) or du.\n' ;;
    4) printf '✂ Trim Files from History\n\nSelect a file from git history and rewrite commits using\ngit filter-branch to remove it.\n\n⚠ Destructive operation — prompts for [y/N] confirmation.\n' ;;
    5) printf ' Clean Local Repo\n\nRemoves refs/original, expires reflogs immediately, and runs\naggressive git garbage collection.\n\n⚠ Destructive operation — prompts for [y/N] confirmation.\n' ;;
    6) printf ' Push Changes\n\nForce-pushes all branches and tags to origin.\n\n⚠ Destructive operation — prompts for [y/N] confirmation.\n' ;;
    0) printf '󰗼 Quit\n\nReturn to original directory (%s) and exit.\n' "$CWD" ;;
    esac
}

preview_action_status() {
    echo -e "\033[1;36m Current Directory:\033[0m $PWD"
    if git rev-parse --is-inside-work-tree &>/dev/null; then
        echo -e "\033[1;32mBranch:\033[0m $(git branch --show-current 2>/dev/null || echo detached)"
        echo
        git -C "$PWD" count-objects -vH 2>/dev/null || true
    else
        echo -e "\033[1;33mNot currently inside a git repository.\033[0m"
    fi
}

# Changes to repo provided by user (fzf picker with fallback)
function sel_repo
{
    if command -v fzf &>/dev/null; then
        local repos
        repos="$(find "$CWD" -maxdepth 3 -name ".git" -prune -exec dirname {} \; 2>/dev/null | sort -u)"
        if [ -n "$repos" ]; then
            local -a fzf_args=(
                --ansi
                --layout=reverse
                --highlight-line
                --prompt='󰉋 repo ❯ '
                --preview="'$SCRIPT_PATH' --preview-repo {}"
                --preview-window='right:60%:wrap:border-rounded'
                --preview-label='  Status '
            )
            append_common_fzf_args fzf_args
            if fzf_at_least "0.61.0"; then
                fzf_args+=(--ghost='Select repository to trim...')
            fi
            if fzf_at_least "0.63.0"; then
                fzf_args+=(--footer-border=inline)
                if fzf_at_least "0.77.0"; then
                    fzf_args+=(--footer=' 󰌑 select · ^v size preview · Esc manual input ')
                else
                    fzf_args+=(--footer=' 󰌑 select · Esc manual input ')
                fi
            fi
            if fzf_at_least "0.77.0"; then
                fzf_args+=(
                    --preview2="'$SCRIPT_PATH' --preview-repo-size {}"
                    --preview2-window='40%:wrap:border-top'
                    --preview2-label=' 󰋊 Size '
                    --bind='ctrl-v:toggle-preview2'
                )
            fi
            local chosen
            chosen="$(printf '%s\n' "$repos" | fzf "${fzf_args[@]}")" || chosen=""
            if [ -n "$chosen" ] && [ -d "$chosen" ]; then
                cd "$chosen" || return
                echo "$PWD"
                return 0
            fi
        fi
    fi

    echo -en " \u001b[32;1m\u001b[4m Enter full path to repository :\u001b[0m "
    read -r repo_dir
    cd "$repo_dir" || return
    echo "$PWD"
}

# Makes sure all branches are up-to-date
function update_branch
{
    ensure_git_repo || return 1
    for branch in $(git branch -a | grep remotes | grep -v HEAD | grep -v master); do
        git branch --track "${branch##*/}" "$branch"
    done
}

# Requires dust or du for functionality
function list_largest
{
    echo -en " \u001b[32;1m\u001b[4mEnter directory depth :\u001b[0m "
    read -r depth
    depth="${depth:-2}"
    if hash dust 2>/dev/null; then
        dust -d "$depth"
    else
        du -h --max-depth="$depth" .
    fi
}

# Trims file from git history (fzf picker with fallback + safety confirm)
function trim_file
{
    ensure_git_repo || return 1
    local filepath=""

    if command -v fzf &>/dev/null; then
        local history_files
        history_files="$(git log --pretty=format: --name-only --all 2>/dev/null | sed '/^$/d' | sort -u)"
        if [ -z "$history_files" ]; then
            echo -e "\u001b[33;1mNo files found in git history.\u001b[0m"
            return 0
        fi
        local -a fzf_args=(
            --ansi
            --layout=reverse
            --highlight-line
            --prompt='✂ trim ❯ '
            --preview="'$SCRIPT_PATH' --preview-file-history {}"
            --preview-window='right:60%:wrap:border-rounded'
            --preview-label=' 󰜘 History '
        )
        append_common_fzf_args fzf_args
        if fzf_at_least "0.61.0"; then
            fzf_args+=(--ghost='Pick file path to trim from git history...')
        fi
        if fzf_at_least "0.63.0"; then
            append_footer_border fzf_args
            if fzf_at_least "0.77.0"; then
                fzf_args+=(--footer=' 󰌑 select · ^v content preview · Esc cancel ')
            else
                fzf_args+=(--footer=' 󰌑 select · Esc cancel ')
            fi
        fi
        if fzf_at_least "0.77.0"; then
            fzf_args+=(
                --preview2="'$SCRIPT_PATH' --preview-file-content {}"
                --preview2-window='40%:wrap:border-top'
                --preview2-label=' 󰈙 Content '
                --bind='ctrl-v:toggle-preview2'
            )
        fi
        filepath="$(printf '%s\n' "$history_files" | fzf "${fzf_args[@]}")" || return 0
    else
        echo -en " \u001b[32;1m\u001b[4mEnter file path to trim :\u001b[0m "
        read -r filepath
    fi

    [ -z "$filepath" ] && return 0

    if ! confirm_action "Rewrite git history to remove '$filepath'?"; then
        echo "Cancelled."
        return 0
    fi

    local qpath
    printf -v qpath '%q' "$filepath"
    git filter-branch --tag-name-filter cat --index-filter \
        "git rm -r --cached --ignore-unmatch $qpath" --prune-empty -f -- --all
}

# Remove trimmed files from local repo.
function clean_files
{
    ensure_git_repo || return 1
    if ! confirm_action "Expire reflogs and run aggressive git gc in '$PWD'?"; then
        echo "Cancelled."
        return 0
    fi
    rm -rf .git/refs/original/
    git reflog expire --expire=now --all
    git gc --prune=now
    git gc --aggressive --prune=now
}

# Push changed repo to remote
function push_change
{
    ensure_git_repo || return 1
    if ! confirm_action "FORCE-PUSH all branches and tags to origin for '$PWD'?"; then
        echo "Cancelled."
        return 0
    fi
    git push origin --force --all
    git push origin --force --tag
    echo -e "\u001b[31;1m Warning! Must use rebase or fresh clone on other local repos. \u001b[0m"
}

# Clean up and exit
function bye
{
    cd "$CWD" || return
    clear
    exit
}

run_menu_choice() {
    local choice="$1"
    case "$choice" in
    1)
        sel_repo
        echo
        echo -e " \e[42m Changed repository. \e[0m"
        read -r
        ;;
    2)
        update_branch && echo -e "\n \e[42m All branches up-to-date. \e[0m"
        read -r
        ;;
    3)
        list_largest
        echo
        echo -e " \e[42m Largest files listed. \e[0m"
        read -r
        ;;
    4)
        trim_file
        read -r
        ;;
    5)
        clean_files
        read -r
        ;;
    6)
        push_change
        read -r
        ;;
    0)
        bye
        ;;
    *)
        echo -e " \e[41m Wrong option \e[0m"
        echo -e "  Please try again...  "
        sleep 1
        ;;
    esac
}

# Handle internal preview helper flags
case "${1:-}" in
--preview-repo)
    preview_repo "${2:-}"
    exit 0
    ;;
--preview-repo-size)
    preview_repo_size "${2:-}"
    exit 0
    ;;
--preview-file-content)
    preview_file_content "${2:-}"
    exit 0
    ;;
--preview-file-history)
    preview_file_history "${2:-}"
    exit 0
    ;;
--preview-action)
    preview_action_info "${2:-}"
    exit 0
    ;;
--preview-status)
    preview_action_status
    exit 0
    ;;
-h | --help)
    echo "gitrim: Trim unnecessary files from git history"
    echo
    echo "Usage: gitrim"
    echo "Opens an interactive fzf action menu (falls back to a numbered menu if fzf is missing)."
    echo
    echo "Keybindings (in fzf mode):"
    echo "  Ctrl-v   Toggle secondary preview (fzf 0.77+)"
    echo "  Enter    Run selected action (destructive steps prompt [y/N])"
    exit 0
    ;;
esac

# Infinite loop for menu
while true; do
    if command -v fzf &>/dev/null; then
        actions=$'1\t󰉋 Select Repository\n2\t󰘬 Update Branches\n3\t󰋊 List Largest Files\n4\t✂ Trim Files from History\n5\t Clean Local Repo\n6\t Push Changes (force)\n0\t󰗼 Quit'
        local_args=(
            --ansi
            --no-sort
            --layout=reverse
            --delimiter=$'\t'
            --with-nth=2
            --highlight-line
            --prompt='✂ gitrim ❯ '
            --header="Repo: $PWD"
            --preview="'$SCRIPT_PATH' --preview-action {1}"
            --preview-window='right:60%:wrap:border-rounded'
            --preview-label='  Action '
        )
        append_common_fzf_args local_args
        if fzf_at_least "0.60.0"; then
            local_args+=(--accept-nth=1)
        fi
        if fzf_at_least "0.61.0"; then
            local_args+=(--ghost='Pick a gitrim action...')
        fi
        if fzf_at_least "0.63.0"; then
            append_footer_border local_args
            if fzf_at_least "0.77.0"; then
                local_args+=(--footer=' 󰌑 run · ^v repo status · Esc quit ')
            else
                local_args+=(--footer=' 󰌑 run · Esc quit ')
            fi
        fi
        if fzf_at_least "0.77.0"; then
            local_args+=(
                --preview2="'$SCRIPT_PATH' --preview-status"
                --preview2-window='40%:wrap:border-top'
                --preview2-label='  Repo Status '
                --bind='ctrl-v:toggle-preview2'
            )
        fi
        choice="$(printf '%s\n' "$actions" | fzf "${local_args[@]}")" || bye
        choice="${choice%%$'\t'*}"
        run_menu_choice "$choice"
    else
        clear
        echo
        echo -e " \e[7m Gitrim - Trim Git Repository \e[0m"
        echo -e " \u001b[34;1m (1) Select Repository          (2) Update Branches \u001b[0m"
        echo -e " \u001b[34;1m (3) List Largest Files         (4) Trim Files \u001b[0m"
        echo -e " \u001b[34;1m (5) Clean Local Repo           (6) Push Changes  \u001b[0m"
        echo -e " \u001b[31;1m (0) Quit \u001b[0m"
        echo
        echo -e "\e[1m For best results use the options sequentially per repository.\e[0m"
        echo -en " \u001b[32;1m\u001b[4mSelect Option :\u001b[0m "
        read -r choice
        run_menu_choice "$choice"
    fi
done


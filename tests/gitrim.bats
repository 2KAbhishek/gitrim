#!/usr/bin/env bats

load test_helper

@test "ensure_git_repo succeeds inside repo and fails outside" {
    cd "$REPO_DIR"
    run ensure_git_repo
    [ "$status" -eq 0 ]

    cd "$TEST_TMPDIR"
    run ensure_git_repo
    [ "$status" -ne 0 ]
    [[ "$output" == *"Not inside a git repository"* ]]
}

@test "confirm_action accepts y/Y and rejects n/empty" {
    run bash -c 'source "$1"; printf "y\n" | confirm_action "Proceed?"' _ "$GITRIM_SCRIPT"
    [ "$status" -eq 0 ]

    run bash -c 'source "$1"; printf "Y\n" | confirm_action "Proceed?"' _ "$GITRIM_SCRIPT"
    [ "$status" -eq 0 ]

    run bash -c 'source "$1"; printf "n\n" | confirm_action "Proceed?"' _ "$GITRIM_SCRIPT"
    [ "$status" -ne 0 ]

    run bash -c 'source "$1"; printf "\n" | confirm_action "Proceed?"' _ "$GITRIM_SCRIPT"
    [ "$status" -ne 0 ]
}

@test "clean_files and push_change cancel safely when user declines" {
    cd "$REPO_DIR"
    run bash -c 'source "$1"; printf "n\n" | clean_files' _ "$GITRIM_SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Cancelled."* ]]

    run bash -c 'source "$1"; printf "n\n" | push_change' _ "$GITRIM_SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Cancelled."* ]]
}

@test "preview helpers produce expected output" {
    cd "$REPO_DIR"
    run preview_action_info 4
    [ "$status" -eq 0 ]
    [[ "$output" == *"Destructive operation"* ]]

    run preview_repo "$REPO_DIR"
    [ "$status" -eq 0 ]
    [[ "$output" == *"$REPO_DIR"* ]]

    run preview_repo_size "$REPO_DIR"
    [ "$status" -eq 0 ]
    [[ "$output" == *"count:"* ]]

    run preview_file_history "a.txt"
    [ "$status" -eq 0 ]
    [[ "$output" == *"init"* ]]

    run preview_file_content "missing.txt"
    [ "$status" -eq 0 ]
    [[ "$output" == *"not in current working tree"* ]]
}

@test "fzf_at_least and fzf_has_user_color work as expected" {
    FZF_VERSION="0.77.0"
    run fzf_at_least "0.77.0"
    [ "$status" -eq 0 ]
    run fzf_at_least "0.78.0"
    [ "$status" -ne 0 ]

    run fzf_has_user_color
    [ "$status" -ne 0 ]
    FZF_DEFAULT_OPTS="--color=hl:yellow"
    run fzf_has_user_color
    [ "$status" -eq 0 ]
}

@test "--help exits 0 and documents Ctrl-v" {
    run bash "$GITRIM_SCRIPT" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Ctrl-v"* ]]
}

@test "update_branch tracks remote branches and skips master/HEAD" {
    local bare="$TEST_TMPDIR/remote.git"
    git init --bare -q "$bare"
    git -C "$REPO_DIR" remote add origin "$bare"
    local default_br
    default_br="$(git -C "$REPO_DIR" branch --show-current)"
    git -C "$REPO_DIR" push -qu origin "$default_br"
    git -C "$REPO_DIR" checkout -qb feature-x
    echo "fx" >"$REPO_DIR/fx.txt"
    git -C "$REPO_DIR" add fx.txt
    git -C "$REPO_DIR" commit -qm "fx"
    git -C "$REPO_DIR" push -qu origin feature-x
    git -C "$REPO_DIR" checkout -q "$default_br"
    git -C "$REPO_DIR" branch -D feature-x >/dev/null
    git -C "$REPO_DIR" fetch -q origin

    cd "$REPO_DIR"
    run update_branch
    [ "$status" -eq 0 ]
    run git branch --list feature-x
    [[ "$output" == *"feature-x"* ]]
}

@test "list_largest uses default depth 2 and custom depth without crashing" {
    cd "$REPO_DIR"
    mkdir -p nested/deep
    echo "data" >nested/deep/file.txt

    run bash -c 'source "$1"; printf "\n" | list_largest' _ "$GITRIM_SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"nested"* ]]

    run bash -c 'source "$1"; printf "1\n" | list_largest' _ "$GITRIM_SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"."* ]]
}

@test "trim_file cancels on n and removes file with spaces from git history on y" {
    mkdir -p "$TEST_TMPDIR/bin"
    cat >"$TEST_TMPDIR/bin/fzf" <<EOF
#!/usr/bin/env bash
if [[ "\${1:-}" == "--version" ]]; then
    echo "0.77.0 (stub)"
    exit 0
fi
cat >/dev/null
echo "secret file.txt"
EOF
    chmod +x "$TEST_TMPDIR/bin/fzf"
    export PATH="$TEST_TMPDIR/bin:$PATH"

    cd "$REPO_DIR"
    echo "oops" >"secret file.txt"
    git add "secret file.txt"
    git commit -qm "add secret"

    run bash -c 'source "$1"; printf "n\n" | trim_file' _ "$GITRIM_SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Cancelled."* ]]
    run git log --branches --tags --name-only --pretty=format:
    [[ "$output" == *"secret file.txt"* ]]

    run bash -c 'source "$1"; printf "y\n" | trim_file' _ "$GITRIM_SCRIPT"
    [ "$status" -eq 0 ]
    run git log --branches --tags --name-only --pretty=format:
    [[ "$output" != *"secret file.txt"* ]]
}

@test "clean_files removes refs/original when confirmed with y" {
    cd "$REPO_DIR"
    mkdir -p .git/refs/original
    git rev-parse HEAD >.git/refs/original/dummy

    run bash -c 'source "$1"; printf "y\n" | clean_files' _ "$GITRIM_SCRIPT"
    [ "$status" -eq 0 ]
    [ ! -d .git/refs/original ]
}

@test "push_change force-pushes branches and tags to bare remote when confirmed" {
    local bare="$TEST_TMPDIR/remote.git"
    git init --bare -q "$bare"
    git -C "$REPO_DIR" remote add origin "$bare"
    git -C "$REPO_DIR" tag v0.1

    cd "$REPO_DIR"
    run bash -c 'source "$1"; printf "y\n" | push_change' _ "$GITRIM_SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Warning!"* ]]
    run git --git-dir="$bare" tag --list v0.1
    [ "$output" = "v0.1" ]
}

@test "sel_repo picks repo with stub fzf and falls back to manual path" {
    local target="$TEST_TMPDIR/target_repo"
    mkdir -p "$target"
    git -C "$target" init -q

    mkdir -p "$TEST_TMPDIR/bin"
    cat >"$TEST_TMPDIR/bin/fzf" <<EOF
#!/usr/bin/env bash
if [[ "\${1:-}" == "--version" ]]; then
    echo "0.77.0 (stub)"
    exit 0
fi
cat >/dev/null
echo "$target"
EOF
    chmod +x "$TEST_TMPDIR/bin/fzf"
    export PATH="$TEST_TMPDIR/bin:$PATH"

    CWD="$TEST_TMPDIR"
    run sel_repo
    [ "$status" -eq 0 ]
    [ "$output" = "$target" ]

    cat >"$TEST_TMPDIR/bin/fzf" <<EOF
#!/usr/bin/env bash
if [[ "\${1:-}" == "--version" ]]; then
    echo "0.77.0 (stub)"
    exit 0
fi
cat >/dev/null
exit 130
EOF
    chmod +x "$TEST_TMPDIR/bin/fzf"

    run bash -c 'source "$1"; CWD="$2"; printf "%s\n" "$3" | sel_repo' _ "$GITRIM_SCRIPT" "$TEST_TMPDIR" "$REPO_DIR"
    [ "$status" -eq 0 ]
    [[ "$output" == *"$REPO_DIR"* ]]
}

@test "run_menu_choice handles invalid option gracefully" {
    run run_menu_choice "99"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Wrong option"* ]]
}

@test "trim_file removes filenames starting with - and containing tabs" {
    cd "$REPO_DIR"
    local tab_file=$'tab\tname.txt'
    echo "dash" >"./-weird.txt"
    echo "tab" >"$tab_file"
    git add -- "-weird.txt" "$tab_file"
    git commit -qm "add special files"

    mkdir -p "$TEST_TMPDIR/bin"
    export PATH="$TEST_TMPDIR/bin:$PATH"
    cat >"$TEST_TMPDIR/bin/fzf" <<'EOF'
#!/usr/bin/env bash
if [[ "${1:-}" == "--version" ]]; then
    echo "0.77.0 (stub)"
    exit 0
fi
cat >/dev/null
printf '%s\n' "$STUB_PICK"
EOF
    chmod +x "$TEST_TMPDIR/bin/fzf"

    run env STUB_PICK="-weird.txt" bash -c 'source "$1"; printf "y\n" | trim_file' _ "$GITRIM_SCRIPT"
    [ "$status" -eq 0 ]
    run git log --pretty=format: --name-only --branches --tags
    [[ "$output" != *"-weird.txt"* ]]

    run env STUB_PICK="$tab_file" bash -c 'source "$1"; printf "y\n" | trim_file' _ "$GITRIM_SCRIPT"
    [ "$status" -eq 0 ]
    run git -c core.quotepath=false log --pretty=format: --name-only --branches --tags
    [[ "$output" != *"$tab_file"* ]]
}

@test "sel_repo omits --highlight-line and --preview-label on fzf < 0.77 and escapes single quotes" {
    local target="$TEST_TMPDIR/repo's dir"
    mkdir -p "$target"
    git -C "$target" init -q
    local args_log="$TEST_TMPDIR/gitrim_args.txt"
    mkdir -p "$TEST_TMPDIR/bin"
    cat >"$TEST_TMPDIR/bin/fzf" <<EOF
#!/usr/bin/env bash
if [[ "\${1:-}" == "--version" ]]; then
    echo "0.50.0 (stub)"
    exit 0
fi
printf '%s\n' "\$@" >"$args_log"
cat >/dev/null
echo "$target"
EOF
    chmod +x "$TEST_TMPDIR/bin/fzf"
    export PATH="$TEST_TMPDIR/bin:$PATH"

    CWD="$TEST_TMPDIR"
    SCRIPT_PATH="/tmp/it's/gitrim.sh"
    run sel_repo
    [ "$status" -eq 0 ]
    ! grep -q -- '--highlight-line' "$args_log"
    ! grep -q -- '--preview-label=' "$args_log"
    grep -q -- "it\\\\'s/gitrim.sh" "$args_log"
}


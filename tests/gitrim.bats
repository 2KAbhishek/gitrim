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

#!/usr/bin/env bash

setup() {
    export TEST_TMPDIR
    TEST_TMPDIR="$(mktemp -d)"
    export REPO_DIR="$TEST_TMPDIR/repo"
    export FZF_DEFAULT_OPTS=""
    export FZF_DEFAULT_OPTS_FILE=""
    export GITRIM_SCRIPT="$BATS_TEST_DIRNAME/../gitrim.sh"

    mkdir -p "$REPO_DIR"
    git -C "$REPO_DIR" init -q
    git -C "$REPO_DIR" config user.email "test@example.com"
    git -C "$REPO_DIR" config user.name "Test User"
    echo "hello" >"$REPO_DIR/a.txt"
    git -C "$REPO_DIR" add a.txt
    git -C "$REPO_DIR" commit -qm "init"

    # shellcheck source=/dev/null
    source "$GITRIM_SCRIPT"
    FZF_VERSION=""
}

teardown() {
    rm -rf "$TEST_TMPDIR"
}

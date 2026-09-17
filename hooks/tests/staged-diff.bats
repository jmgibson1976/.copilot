#!/usr/bin/env bats
# lib/staged_diff.py: the context the commit-message model sees. The guarantee under test is the
# one that was broken: on a big commit the CODE reaches the model, and prose is what gets cut.

setup() {
  BUILDER="$BATS_TEST_DIRNAME/../lib/staged_diff.py"
  REPO="$(mktemp -d)"
  git -C "$REPO" init -q
  git -C "$REPO" config user.email t@example.com
  git -C "$REPO" config user.name t
  # The global config signs commits and points core.hooksPath at THESE hooks; neither may fire here.
  git -C "$REPO" config commit.gpgsign false
  git -C "$REPO" config core.hooksPath "$REPO/.no-hooks"
  git -C "$REPO" commit -q --allow-empty -m init
}

teardown() {
  rm -rf "$REPO"
}

stage() { # path content
  mkdir -p "$REPO/$(dirname "$1")"
  printf '%s\n' "$2" > "$REPO/$1"
  git -C "$REPO" add "$1"
}

big() { # N lines of filler
  python3 -c "import sys; print('\n'.join(f'line {i} of filler text to fill the file' for i in range(int(sys.argv[1]))))" "$1"
}

context() { # budget
  git -C "$REPO" diff --cached --no-ext-diff --no-color | python3 "$BUILDER" --budget "$1"
}

@test "code is sent before prose even though git orders CLAUDE.md first" {
  stage CLAUDE.md "$(big 800)"
  stage app/Actions/SetOwnerIdentities.php "<?php final class SetOwnerIdentities {}"
  stage docs/stores.md "$(big 800)"

  run context 20000
  [ "$status" -eq 0 ]

  code_at=$(printf '%s' "$output" | grep -n 'diff --git a/app/Actions/SetOwnerIdentities.php' | cut -d: -f1)
  claude_at=$(printf '%s' "$output" | grep -n 'diff --git a/CLAUDE.md' | cut -d: -f1)
  [ -n "$code_at" ]
  [ -n "$claude_at" ]
  [ "$code_at" -lt "$claude_at" ]
}

@test "the file list is complete even when the diff is not" {
  stage a.php "<?php // a"
  stage CLAUDE.md "$(big 3000)"
  stage docs/one.md "$(big 3000)"
  stage docs/two.md "$(big 3000)"

  run context 4000
  [ "$status" -eq 0 ]
  printf '%s' "$output" | grep -q '^  A  a.php'
  printf '%s' "$output" | grep -q '^  A  CLAUDE.md'
  printf '%s' "$output" | grep -q '^  A  docs/one.md'
  printf '%s' "$output" | grep -q '^  A  docs/two.md'
  # What was cut is named rather than silently absent.
  printf '%s' "$output" | grep -q 'Not shown for space: '
}

@test "one giant file cannot crowd out the small ones that say what the commit is for" {
  stage app/Big.php "$(big 5000)"
  stage app/Small.php "<?php // the point of the commit"
  stage tests/SmallTest.php "<?php // proves it"

  run context 20000
  [ "$status" -eq 0 ]
  printf '%s' "$output" | grep -q 'the point of the commit'
  printf '%s' "$output" | grep -q 'proves it'
  printf '%s' "$output" | grep -q 'more lines of app/Big.php not shown'
}

@test "lock files and generated output are listed but never sent" {
  stage composer.lock "$(big 200)"
  stage graphify-out/graph.json '{"nodes": 1}'
  stage app/Real.php "<?php // real"

  run context 20000
  [ "$status" -eq 0 ]
  printf '%s' "$output" | grep -q 'composer.lock.*hunks not sent'
  printf '%s' "$output" | grep -q 'graphify-out/graph.json.*hunks not sent'
  ! printf '%s' "$output" | grep -q 'diff --git a/composer.lock'
  ! printf '%s' "$output" | grep -q 'diff --git a/graphify-out/graph.json'
  printf '%s' "$output" | grep -q 'diff --git a/app/Real.php'
}

@test "status letters and line counts are right" {
  stage keep.php "<?php // v1"
  git -C "$REPO" commit -q -m one
  stage keep.php "<?php // v2"
  stage new.php "<?php // new"
  git -C "$REPO" rm -q --cached keep.php >/dev/null 2>&1 || true
  git -C "$REPO" add keep.php

  run context 20000
  [ "$status" -eq 0 ]
  printf '%s' "$output" | grep -q '^  M  keep.php  (+1/-1)'
  printf '%s' "$output" | grep -q '^  A  new.php  (+1/-0)'
}

@test "an empty diff exits non-zero so the hook skips cleanly" {
  run context 20000
  [ "$status" -eq 1 ]
  [ -z "$output" ]
}

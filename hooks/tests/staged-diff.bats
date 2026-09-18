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

# Git C-quotes any path with a non-ASCII byte (`core.quotepath`), a space is bare, and a `"` or `\`
# is quoted regardless of quotepath. The Volt pages are `⚡name.blade.php`, so a commit touching
# only those was parsed as ZERO files and the hook reported "no staged diff found"; in a mixed
# commit they were dropped from the list and their hunks counted against the previous file.

@test "a commit touching only a ⚡ Volt page is parsed, with the path decoded" {
  stage "resources/views/pages/⚡store.blade.php" "<div>store</div>"

  run context 20000
  [ "$status" -eq 0 ]
  printf '%s' "$output" | grep -q '^  A  resources/views/pages/⚡store.blade.php  (+1/-0)'
  printf '%s' "$output" | grep -q '<div>store</div>'
  ! printf '%s' "$output" | grep -q '\\342\\232\\241'
}

@test "a quoted path in a mixed commit is listed and its hunks are not charged to the previous file" {
  stage app/A.php "<?php // a"
  stage "resources/views/pages/⚡store.blade.php" "$(big 50)"

  run context 20000
  [ "$status" -eq 0 ]
  printf '%s' "$output" | grep -q '^  A  app/A.php  (+1/-0)'
  printf '%s' "$output" | grep -q '^  A  resources/views/pages/⚡store.blade.php  (+50/-0)'
  # The ⚡ hunk sits under its own decoded header, after the code file.
  code_at=$(printf '%s' "$output" | grep -n '^diff --git a/app/A.php' | cut -d: -f1)
  volt_at=$(printf '%s' "$output" | grep -n '^diff --git a/resources/views/pages/⚡store.blade.php' | cut -d: -f1)
  [ -n "$code_at" ]
  [ -n "$volt_at" ]
  [ "$code_at" -lt "$volt_at" ]
}

@test "a rename of a quoted path shows old -> new decoded" {
  stage "pages/⚡old.blade.php" "<div>same content so git sees a rename</div>"
  git -C "$REPO" commit -q -m one
  git -C "$REPO" mv "pages/⚡old.blade.php" "pages/⚡new.blade.php"

  run context 20000
  [ "$status" -eq 0 ]
  printf '%s' "$output" | grep -q '^  R  pages/⚡old.blade.php -> pages/⚡new.blade.php'
}

@test "paths with a space, a double quote and a backslash parse in both bare and quoted forms" {
  stage "docs/with space.md" "spaced"
  stage 'app/we"ird.php' "quoted"
  stage 'app/back\slash.php' "backslashed"

  run context 20000
  [ "$status" -eq 0 ]
  printf '%s' "$output" | grep -q '^  A  docs/with space.md  (+1/-0)'
  printf '%s' "$output" | grep -q '^  A  app/we"ird.php  (+1/-0)'
  printf '%s' "$output" | grep -q '^  A  app/back\\slash.php  (+1/-0)'
}

@test "a non-UTF-8 byte in a staged file does not crash the builder" {
  mkdir -p "$REPO/app"
  printf '<?php // caf\xe9\n' > "$REPO/app/Latin.php"
  git -C "$REPO" add app/Latin.php

  run context 20000
  [ "$status" -eq 0 ]
  printf '%s' "$output" | grep -q '^  A  app/Latin.php  (+1/-0)'
}

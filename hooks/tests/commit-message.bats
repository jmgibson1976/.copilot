#!/usr/bin/env bats
# lib/commit-message.sh + lib/copilot-auth.sh: what the hook guarantees about the message it
# writes and about how a failure is reported. No network: the one call that would reach Copilot
# is pointed at an unroutable address with a 1s timeout.

setup() {
  LIB="$BATS_TEST_DIRNAME/../lib"
  # A private config dir so the test never reads (or writes) the real OAuth token.
  export GIT_COPILOT_HOOK_HOME="$(mktemp -d)"
}

teardown() {
  rm -rf "$GIT_COPILOT_HOOK_HOME"
}

@test "sanitize strips the builder's 'Not shown' notes and markdown fences the model echoed" {
  run bash -c "source '$LIB/commit-message.sh'; commit_message_sanitize \"\$(printf '%s\n' \
    '\`\`\`' 'feat: add badges' '' '- Add X' '- Add Y' '' \
    'Not shown for space: BadgeAward, Retailer' '[... 40 more lines of x.php not shown]' \
    'Not shown: docs' '\`\`\`' '' '')\""
  [ "$status" -eq 0 ]
  [ "$output" = $'feat: add badges\n\n- Add X\n- Add Y' ]
}

@test "sanitize leaves a clean message untouched" {
  run bash -c "source '$LIB/commit-message.sh'; commit_message_sanitize \$'fix: a thing\n\n- because'"
  [ "$output" = $'fix: a thing\n\n- because' ]
}

@test "a missing OAuth token is reported by name, not as a generic failure" {
  run bash -c "source '$LIB/copilot-auth.sh'; copilot_chat sys usr gpt-4.1"
  [ "$status" -ne 0 ]
  [[ "$output" == *"no OAuth token"* ]]
  [[ "$output" == *"copilot-login"* ]]
}

@test "a request timeout is reported as a timeout naming the two knobs, never as a login problem" {
  printf 'not-a-real-token' > "$GIT_COPILOT_HOOK_HOME/oauth-token"
  # A cached session skips the token exchange; 10.255.255.1 is unroutable so curl waits it out.
  printf '{"token":"x","expires_at":9999999999}' > "$GIT_COPILOT_HOOK_HOME/session.json"
  run bash -c "COPILOT_BASE_URL=http://10.255.255.1:9 COMMIT_HOOK_TIMEOUT=1 \
    bash -c 'source \"$LIB/copilot-auth.sh\"; copilot_chat sys usr gpt-4.1'"
  [ "$status" -ne 0 ]
  [[ "$output" == *"timed out after 1s"* ]]
  [[ "$output" == *"COMMIT_HOOK_TIMEOUT"* ]]
  [[ "$output" == *"COMMIT_HOOK_DIFF_BUDGET"* ]]
  [[ "$output" != *"copilot-login"* ]]
}

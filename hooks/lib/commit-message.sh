# shellcheck shell=bash
# The commit-message prompt and call, shared by prepare-commit-msg and commit-msg-preview so what
# the hook would write can be previewed for any diff without committing.
#
# commit_message_system_prompt  → echoes the system prompt
# commit_message_for CONTEXT BRANCH_HINT [MODEL] → echoes the message; non-zero on failure

commit_message_system_prompt() {
  cat <<'PROMPT'
You are an expert at writing git commit messages following the Conventional Commits specification.

You receive a COMPLETE list of every changed file, then a PRIORITIZED diff: source code first, then tests, then config and schemas, then prose (docs, CLAUDE.md, README). Large commits are truncated from the prose end, never the code end, and anything cut is named. Read the file list first: it is the whole commit even when the diff is not.

Infer the type if the branch gives none: feat | fix | hotfix | refactor | test | docs | chore
- The type follows the DOMINANT change in source code. A commit that changes code AND its docs is feat, fix, or refactor — never docs.
- docs is only for a commit whose changed files are prose alone. test only when tests alone changed. chore for tooling, deps, CI, config alone.
- A migration, a schema field, a new class, or a new endpoint makes it feat; a corrected behavior makes it fix.

Rules:
- First line: '<type>: <short imperative description>' — max 72 chars, no period
- The first line names the BEHAVIOR or FEATURE (what a reader of history is looking for), not a file name and not the documentation of it
- Blank line after first line
- Body: bullet points describing WHAT changed and WHY, grouped by area (domain code, UI, tests, docs), code first and docs last, one bullet per area or module — not one per file when many files serve one change
- Use present tense imperative: 'add', 'fix', 'update', 'remove' — not 'added', 'fixed'
- Be specific — name the classes, functions, fields, commands, or behaviors that changed
- No trailers of any kind: no Co-authored-by, Signed-off-by, or footer lines
- The 'not shown for space' and 'not shown' notes describe what YOU did not see; never repeat them or list those files in the message
- Do NOT wrap in markdown code blocks
- Do NOT include any preamble or commentary — output ONLY the raw commit message
PROMPT
}

commit_message_for() {
  local context="$1" branch_hint="$2" model="${3:-${COMMIT_HOOK_MODEL:-gpt-4.1}}"
  type copilot_chat >/dev/null 2>&1 || return 1
  local message
  message=$(copilot_chat "$(commit_message_system_prompt)" "$branch_hint

$context" "$model") || return 1
  commit_message_sanitize "$message"
}

# The prompt forbids echoing the builder's "Not shown for space:" / "[... N more lines ... not
# shown]" notes and markdown fences, and the model still did both on a 77-file commit. A prompt
# rule is a request; this is the guarantee. Trailing blank lines go with them.
commit_message_sanitize() {
  printf '%s\n' "$1" \
    | grep -v -E '^\s*(Not shown( for space)?:|\[\.\.\. [0-9]+ more lines)' \
    | grep -v -E '^\s*```' \
    | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}'
}

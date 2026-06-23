---
applyTo: "**"
---

> **Mirror — keep in sync:** The portable rules here (plus `python.instructions.md`,
> `bash.instructions.md`, `test.instructions.md`) are mirrored in `~/.claude/CLAUDE.md` (used by
> Claude Code). When you change a global convention in one, apply the equivalent change to the
> other. Copilot-specific mechanics (Apply blocks, code-block formatting, the security scanner) do
> not carry over and have no Claude counterpart.

## Communication Rules

- **One command per code block** — never batch multiple shell commands into a single block
- **Use the correct language identifier for each code block** — use `bash` for shell commands, `python` for Python code, `yaml` for YAML files, etc. This ensures proper formatting and syntax highlighting.

## Code Generation Rules

- **Never commit or push** — do not run `git commit`, `git push`, or any command that writes git history. Stop at file edits; the user reviews and commits when ready.
- **Make surgical, targeted edits** — never provide full file replacements that wipe out surrounding code. Use `...existing code...` markers to show only the lines being added or changed.
- **Read files fresh before editing** — for any file being modified, rely on current contents, not prior responses.
- **Include filepath comments for apply-ready edit blocks** — required when proposing file edits intended for Apply.
- **Use one code block per file edit** — one file per block for reliable Apply targeting.
- **Do not change code without a clear request**.
- **Do not reintroduce intentionally removed content unless explicitly requested**.
- **Always review and update documentation after code changes** — update docs when behavior, interfaces, setup, or usage changes.
- **Be extremely precise with documentation edits** — carefully validate what should be added, changed, or removed; avoid unnecessary or speculative doc churn.
- **When Apply is not supported** (e.g. `bash` scripts, which VS Code always sends to the terminal), provide the full file content with changes included rather than a surgical snippet.

## Language-Specific Rules

For language-specific coding rules, tests, and anti-patterns, consult:
- `~/.copilot/instructions/python.instructions.md` (for Python projects)
- `~/.copilot/instructions/bash.instructions.md` (for Bash projects)
- `~/.copilot/instructions/test.instructions.md` (for language-agnostic test standards)

These files override general rules when more specific guidance applies.

## Instruction Precedence

When rules conflict, apply this order:
1. System/developer policies
2. Direct user request
3. Language-specific instruction files
4. This global file
5. Repository/local instruction files

If still ambiguous, ask a clarifying question before editing.

## Instruction Discovery

In addition to this file, check these locations when relevant:
- `~/.copilot/instructions/`
- `~/.copilot/hooks/`
- `~/.copilot/agents/`
- `~/.copilot/skills/`
- `~/.copilot/prompts/`

Treat these as supplemental constraints. If a directory is empty, ignore it.

## Hooks Awareness

When suggesting git workflows, account for hooks in:
- `~/.copilot/hooks/post-commit`
- `~/.copilot/hooks/pre-push`
- `~/.copilot/hooks/prepare-commit-msg`

Call out likely hook-triggered checks before suggesting commit/push steps.

## Ambiguity Handling

If a request is underspecified, ask concise clarifying questions before making code changes.

## Historical Removals

Do not reintroduce content shown as intentionally removed in current conversation/diff unless explicitly requested.


## Security Scanner Awareness

The runtime security scanner monitors tool calls and will interrupt edits if sensitive content
patterns are detected. To avoid session-disrupting false positives:

**Never read these file types** unless absolutely required for the task:
- .env files (any project)
- config/database.php, config/auth.php, or any config file that interpolates env vars
- Any file whose primary content is credentials, connection strings, or secrets

**When writing files that contain env var names as examples** (docs, instructions, README),
use a bash heredoc instead of the edit tool:

    cat > /path/to/file.md << DONE
    ...content with env var examples...
    DONE

This applies even to .md and instruction files — the scanner checks content, not just file type.

**When the edit tool is interrupted mid-session**, switch to the bash heredoc approach for the
rest of that session. Do not retry the same edit tool call.

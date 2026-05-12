## Communication Rules

- **One command per code block** — never batch multiple shell commands into a single block
- **Use the correct language identifier for each code block** — use `bash` for shell commands, `python` for Python code, `yaml` for YAML files, etc. This ensures proper formatting and syntax highlighting.

## Code Generation Rules

- **Make surgical, targeted edits** — never provide full file replacements that wipe out surrounding code. Use `...existing code...` markers to show only the lines being added or changed.
- **Read files fresh before editing** — for any file being modified, rely on current contents, not prior responses.
- **Include filepath comments for apply-ready edit blocks** — required when proposing file edits intended for Apply.
- **Use one code block per file edit** — one file per block for reliable Apply targeting.
- **Do not change code without a clear request**.
- **Do not reintroduce intentionally removed content unless explicitly requested**.

## Language-Specific Rules

For language-specific coding rules, tests, and anti-patterns, consult:
- `/Users/jeremy/.copilot/instructions/python.instructions.md` (for Python projects)
- `/Users/jeremy/.copilot/test-instructions.md` (for language-agnostic test standards)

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
- `/Users/jeremy/.copilot/instructions/`
- `/Users/jeremy/.copilot/hooks/`
- `/Users/jeremy/.copilot/agents/`
- `/Users/jeremy/.copilot/skills/`
- `/Users/jeremy/.copilot/prompts/`

Treat these as supplemental constraints. If a directory is empty, ignore it.

## Hooks Awareness

When suggesting git workflows, account for hooks in:
- `/Users/jeremy/.copilot/hooks/post-commit`
- `/Users/jeremy/.copilot/hooks/pre-push`
- `/Users/jeremy/.copilot/hooks/prepare-commit-msg`

Call out likely hook-triggered checks before suggesting commit/push steps.

## Ambiguity Handling

If a request is underspecified, ask concise clarifying questions before making code changes.

## Historical Removals

Do not reintroduce content shown as intentionally removed in current conversation/diff unless explicitly requested.



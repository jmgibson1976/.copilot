---
name: 'Bash Standards'
description: 'Coding conventions for Bash scripts'
applyTo: "**/*.sh,**/hooks/*"
---

# Bash Coding Instructions

## Script Structure
- Always start scripts with `#!/usr/bin/env bash`.
- Set `set -u` to catch unbound variable errors.
- Add a short comment at the top describing what the script does.
- Add `# Set HOOK_DEBUG=1 to enable verbose output` where debug mode is supported.

## Coding Style
- Use `snake_case` for all variable and function names.
- Use `UPPER_SNAKE_CASE` for environment variables and constants.
- Quote all variable expansions: `"$VAR"` not `$VAR`.
- Use `[[ ]]` for conditionals, not `[ ]`.
- Use `$(command)` for command substitution, not backticks.
- Prefer `printf` over `echo` for portable, predictable output.
- Keep lines readable (typically <= 100 chars).
- Indent with 2 spaces.

## Safety Rules
- Always provide default values for optional variables: `"${VAR:-default}"`.
- Guard against empty strings before using variables in conditions or commands.
- Use `|| true` to prevent unintended exits on non-critical command failures.
- Use `2>/dev/null` on commands where failure output is expected and safe to suppress.
- Never use `rm -rf` without a guard confirming the path is non-empty and expected.
- Prefer `mktemp` for temporary files; always clean them up on exit.

## Functions
- Extract repeated logic into named functions.
- Place all function definitions before they are called.
- Use `local` for all variables inside functions to avoid scope leakage.
- Include a brief comment above non-obvious functions.

## Error Handling
- Check exit codes for critical commands explicitly.
- Print warnings to `stderr` using `>&2`, not `stdout`.
- Provide actionable fallback messages when something fails.
- Use early exits (`exit 0`) to skip gracefully rather than deeply nested conditionals.

## Debug Support
- Support a `HOOK_DEBUG` or `SCRIPT_DEBUG` flag for verbose output:
  ```bash
  HOOK_DEBUG="${HOOK_DEBUG:-0}"
  debug() { [[ "$HOOK_DEBUG" == "1" ]] && echo "ℹ️  $*" >&2; }
  ```
- Use `debug` calls liberally at key decision points.

## Portability
- Target macOS (zsh is default shell, but scripts should explicitly use `bash`).
- Do not rely on GNU-specific flags for `sed`, `awk`, or `grep` unless Homebrew versions are confirmed present.
- Prefer `command -v` over `which` for checking command availability.
- Use `python3` explicitly, never `python`.

## Anti-Patterns to Avoid
- ❌ Don't use `set -e` globally — use explicit exit code checks instead.
- ❌ Don't parse `ls` output; use globs or `find` instead.
- ❌ Don't use unquoted variables in conditions or command arguments.
- ❌ Don't hardcode absolute paths that differ across machines; use `$HOME` or dynamic resolution.
- ❌ Don't swallow all stderr with `2>/dev/null` on critical commands where errors matter.
- ❌ Don't write scripts that only work interactively; assume non-interactive execution.

## Testing
- Use `bats` (Bash Automated Testing System) as the default test framework.
- Place test files in a `tests/` directory with a `.bats` extension mirroring the script being tested.
- Name test cases descriptively: `@test "does X when Y"`.
- Use `run` to capture output and exit codes; assert with `[ "$status" -eq 0 ]` and `[[ "$output" == *"expected"* ]]`.
- Mock external commands by creating temporary stub functions or scripts on `$PATH` during test setup.
- Use `setup` and `teardown` functions for per-test initialization and cleanup.
- Always clean up temp files in `teardown` even if the test fails.
- Set `HOOK_DEBUG=0` explicitly in test setup to suppress debug noise unless testing debug output.

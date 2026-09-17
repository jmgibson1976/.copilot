---
applyTo: "**"
---

# Testing Instructions (Language-Agnostic)

## When to Add/Update Tests

- **Always:** New features, bug fixes, behavior changes, refactors that alter logic.
- **Skip:** Formatting-only edits, wording/comment changes, no-op refactors.
- **Ask if unclear:** Whether a change is "behavioral" or "cosmetic."

## Test Quality Standards

- **Deterministic** — no flaky timing, no real network calls, no random seeds without reset.
- **Focused** — one logical assertion per test (or tight cluster of related assertions).
- **Readable** — test name describes the scenario; setup/act/assert is clear.
- **Independent** — tests pass in any order, no shared mutable state.
- **Fast** — unit tests run instantly; integration tests are marked/grouped separately.

## CI Is Part of the Test

- **A test CI does not run is not a gate.** When a repo has CI, wire new suites, runners and their
  required services into it in the same change; a suite nobody runs on push rots silently.
- **Local green ≠ CI green.** Dev machines have services running and different tool versions, so a
  test that quietly reaches real infra passes locally and fails only in CI — or passes in both while
  proving nothing, when the response is empty. Prefer mocking, pin tool versions, and verify against
  the real failure condition: an unreachable host, the other origin, the older linter.
- **Never trust `cmd | tail; echo $?`** — that is the pipeline tail's exit status, not the command's,
  and it reports success for a failing gate.

## Coverage Expectations

- Aim for >80% coverage on core logic; less critical for boilerplate/config.
- Prioritize coverage of error paths and edge cases, not just happy paths.
- Use the project's coverage tool and thresholds; if none exist, track coverage manually.

## Anti-Patterns to Avoid

- ❌ Don't test implementation details; test public behavior and contracts.
- ❌ Don't use overly broad mocks that hide real bugs.
- ❌ Don't skip failing tests; fix them or mark as expected to fail with clear reasoning.
- ❌ Don't leave `TODO` or `SKIP` markers without a linked issue/comment.

## Language-Specific Test Rules

For language-specific test frameworks, patterns, and conventions, consult:
- `~/.copilot/instructions/python.instructions.md` (for Python files)
- `~/.copilot/instructions/bash.instructions.md` (for Bash files)

These override general guidance when more specific tooling applies.

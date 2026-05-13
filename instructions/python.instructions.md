---
name: 'Python Standards'
description: 'Coding conventions for Python files'
applyTo: "**/*.py"
---

# Python Coding Instructions

## Coding Style
- Follow existing style and patterns in the codebase first.
- Use `snake_case` for variables/functions, `PascalCase` for classes, and `UPPER_SNAKE_CASE` for constants.
- Follow the project's formatter/linter settings; if none are defined, keep lines readable (typically <= 100–120 chars).
- Use type annotations for public functions and for non-trivial internal functions.
- Add docstrings for public modules/classes/functions when behavior is not obvious.
- Prefer f-strings for string interpolation.
- Avoid mutable default arguments (use `None` + initialization inside the function).
- Use context managers (`with`) for files, locks, and other managed resources.
- Prefer `pathlib` over `os.path` for filesystem paths.
- Catch specific exceptions; avoid bare `except:`.
- Use logging for diagnostics in libraries/services; use `print` only for intentional CLI/user-facing output.
- Keep functions focused and small when practical.

## Type Checking
- Follow the project's configured type checker and strictness (in VS Code this is often Pylance).
- Review VS Code Problems (`Cmd+Shift+M`) and resolve relevant type issues before commit.
- Add `is not None` guards before operating on `Optional` values.
- Use explicit boolean conversion where strict `bool` is required.
- Avoid introducing `Any` unless required at external boundaries.

## Anti-Patterns to Avoid
- ❌ Don't assume project-specific helpers exist unless present in the repository.
- ❌ Don't hardcode credentials; use the project's approved config/secret mechanism.
- ❌ Don't silently swallow exceptions (`except ...: pass`) without explicit justification.
- ❌ Don't ignore type errors; fix with proper narrowing/guards.
- ❌ Don't rely on `python` alias portability; prefer `python3` on macOS unless the project specifies otherwise.
- ❌ Don't make broad refactors when the request is for a targeted change.

## Testing
- Use `pytest` as the default test framework unless the project specifies otherwise.
- Place tests in a `tests/` directory mirroring the source structure.
- Name test files `test_<module>.py` and test functions `test_<behavior>`.
- Use `pytest` fixtures for shared setup; avoid `setUp`/`tearDown` unless using `unittest`.
- Mock external dependencies with `unittest.mock` or `pytest-mock`; never make real network/disk calls in unit tests.
- Use `pytest.raises` to assert expected exceptions.
- Prefer `parametrize` for testing multiple input/output cases.
- Run tests with `python3 -m pytest` to avoid interpreter alias issues.

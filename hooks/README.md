# Git Hooks (`~/.copilot/hooks`)

Global Git hooks that fire automatically across all repositories.
For project setup and install instructions see the [project README](../README.md).

---

## Hooks Included

- `prepare-commit-msg` — Generates a commit message from the staged diff using GitHub Models API via `gh` auth token.
- `post-commit` — Automatically pushes the current branch after each commit, setting upstream on first push.
- `pre-push` — Auto-creates a draft GitHub PR for the current branch if one does not already exist.

---

## Usage

### Commit Message Generation

Do **not** use `git commit -m "..."` — the `-m` flag bypasses the hook.

Instead use:

```bash
git commit
```

The hook reads your staged diff, calls the GitHub Models API (`gpt-4o-mini`), pre-fills your commit message following [Conventional Commits](https://www.conventionalcommits.org/), and opens your editor to review before confirming.

Branch prefixes are used as type hints:

| Branch prefix | Commit type |
|---------------|-------------|
| `feat/` | `feat` |
| `fix/` | `fix` |
| `hotfix/` | `hotfix` |
| `refactor/` | `refactor` |
| `test/` | `test` |
| `docs/` | `docs` |
| `chore/` | `chore` |

### Auto Push

`post-commit` fires after every `git commit`. On first push to a new branch, upstream tracking is set automatically. No action needed.

### Auto PR Creation

`pre-push` fires on every `git push` to a non-default branch and attempts to create a draft PR using `pr_template.md`.

PR creation is skipped if:
- You are on `main` or `master`
- A PR already exists for the branch
- There are no commits ahead of the base branch

---

## Debug Mode

All hooks support a `HOOK_DEBUG` flag for verbose output:

```bash
HOOK_DEBUG=1 git commit
```

```bash
HOOK_DEBUG=1 git push
```

Useful for diagnosing why a hook skipped or failed without modifying hook files.

---

## PR Template (`pr_template.md`)

The `pre-push` hook loads `pr_template.md` and injects the following values automatically:

- **Type** — matching checkbox pre-checked based on branch prefix
- **Summary** — derived from the branch name slug
- **Changes** — list of files changed against the base branch

To customize PR structure, edit `pr_template.md` directly. Changes are picked up automatically on next push.

To update an existing PR body after editing the template:

```bash
gh pr edit --body "$(cat ~/.copilot/hooks/pr_template.md)"
```

To open an existing PR in your browser:

```bash
gh pr view --web
```

---

## Bypass Hooks

To skip hooks for a single operation:

```bash
git commit --no-verify
git push --no-verify
```

---

## Notes

- Hooks apply globally once `core.hooksPath` is set — no per-project setup needed.
- If `gh` is missing or not authenticated, PR and AI steps are skipped safely.
- `post-commit` skips if no remote is configured.
- `pre-push` does not create PRs from `main` or `master`.

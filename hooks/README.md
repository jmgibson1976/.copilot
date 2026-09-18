# Git Hooks (`~/.copilot/hooks`)

Global Git hooks that fire automatically across all repositories.
For project setup and install instructions see the [project README](../README.md).

---

## Hooks Included

- `prepare-commit-msg` — Generates a commit message from the staged diff using GitHub Copilot (run `copilot-login` once to authorize; model overridable via `COMMIT_HOOK_MODEL`, default `gpt-4.1`). The model gets a complete file list plus a prioritized diff built by `lib/staged_diff.py` (code first, prose last, lock files never; budget `COMMIT_HOOK_DIFF_BUDGET`, default 40000 chars — 100000 took gpt-4.1 past the request timeout on most runs; wait bounded by `COMMIT_HOOK_TIMEOUT`, default 90s). Shared auth lives in `lib/copilot-auth.sh`.
- `post-commit` — Automatically pushes the current branch after each commit, setting upstream on first push.
- `pre-push` — Auto-creates a draft GitHub PR for the current branch, with a Copilot-written Summary/Changes block that refreshes on each subsequent push. Reuses `lib/copilot-auth.sh`.

---

## Usage

### Commit Message Generation

Do **not** use `git commit -m "..."` — the `-m` flag bypasses the hook.

Instead use:

```bash
git commit
```

The hook reads your staged diff, asks GitHub Copilot (`gpt-4.1` by default) for a message following [Conventional Commits](https://www.conventionalcommits.org/), pre-fills it, and opens your editor to review before confirming.

What the model sees is built by `lib/staged_diff.py`, not the raw diff: a **complete** list of every changed file with status and line counts, then the hunks **prioritized** — source code first, then tests, then config and schemas, then prose (`docs/`, `CLAUDE.md`, `README`) — each file capped at a quarter of the budget and anything cut named explicitly. Lock files and generated output (`composer.lock`, `graphify-out/`, `*.min.js`, ...) are listed but never sent. It used to send `head -c 12000` of the raw diff, which git orders by path with uppercase first, so a 50-file feature showed the model `CLAUDE.md` alone and was titled "fix: update CLAUDE.md for clarity and accuracy". The prompt also pins the type to the dominant code change: `docs` only when nothing but prose changed. Paths are decoded from git's C-style quoting (non-ASCII such as the `⚡` Volt pages, spaces, quotes, backslashes), which the first version did not do: a commit touching only `⚡*.blade.php` parsed as zero files and the hook skipped with "no staged diff found", while a mixed commit silently dropped those files from the model's view. The hook now keeps that message for an empty index alone and reports "N staged file(s) but lib/staged_diff.py produced no context" when the builder itself fails. Preview the message for any range without committing: `~/.copilot/hooks/commit-msg-preview [<rev-range>]` (staged changes when no range is given). Tests: `bats tests/`. It no-ops if Copilot auth is missing or fails (the commit proceeds with an empty template) — run `copilot-login` once to authorize.

> **Note:** this uses the unofficial, reverse-engineered Copilot chat API (the same flow VS Code Copilot Chat uses). It may break if GitHub changes the client; bump the constants at the top of `lib/copilot-auth.sh` if so.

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

`pre-push` fires on every `git push` to a non-default branch. On the first push it creates a draft PR from `pr_template.md`; on later pushes it **updates** the existing PR's Copilot-managed Summary/Changes block (see below). The Copilot call and the `gh` create/edit run in the background, so the push itself is never delayed.

PR **creation** is skipped if:
- You are on `main` or `master`
- There are no commits ahead of the base branch

When a PR already exists, the hook **updates** it instead of skipping — but only the region between the `copilot:auto` markers. If Copilot is unavailable, or the PR body has no markers (e.g. created before this feature), the existing description is left untouched.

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

The `pre-push` hook loads `pr_template.md` and fills it automatically:

- **Type** — matching checkbox pre-checked based on branch prefix
- **Summary / Changes** — written by GitHub Copilot from the branch's commit
  messages + changed files, inside the `<!-- copilot:auto:start -->` … `<!-- copilot:auto:end -->`
  markers. This block is **regenerated on every push**; everything outside the
  markers (ticked checkboxes, reviewer notes) is preserved.

PR prose and commit messages both use `gpt-4.1` by default (override via
`PR_HOOK_MODEL` and `COMMIT_HOOK_MODEL` respectively). If Copilot is unavailable, the block falls back to a
branch-name summary + file list so the PR is still created.

To customize PR structure, edit `pr_template.md` directly — but keep the
`copilot:auto` markers, or the Summary/Changes will no longer auto-update.
Template changes are picked up on the next push.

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

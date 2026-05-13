# Global Git Hooks (`~/.copilot/hooks`)

This directory contains global Git hooks shared across all repositories.

## Hooks Included

- `prepare-commit-msg` — Generates a commit message from the staged diff using GitHub Models API via `gh` auth token.
- `post-commit` — Automatically pushes the current branch after each commit, setting upstream on first push.
- `pre-push` — Auto-creates a draft GitHub PR for the current branch if one does not already exist.

---

## Requirements

- `git`
- `gh` (GitHub CLI)
- `curl`
- `python3`
- A GitHub account authenticated via `gh`

---

## macOS Install (Homebrew)

Install Homebrew if not already installed:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

Install dependencies:

```bash
brew install git
```

```bash
brew install gh
```

```bash
brew install python
```

---

## Authenticate GitHub CLI

```bash
gh auth login
```

---

## Enable Hooks Globally

```bash
git config --global core.hooksPath "$HOME/.copilot/hooks"
```

---

## Make Hooks Executable

```bash
chmod +x "$HOME/.copilot/hooks/prepare-commit-msg"
```

```bash
chmod +x "$HOME/.copilot/hooks/post-commit"
```

```bash
chmod +x "$HOME/.copilot/hooks/pre-push"
```

---

## Verify Configuration

```bash
git config --global --get core.hooksPath
```

Expected output: `/Users/jeremy/.copilot/hooks`

---

## Usage

### Commit message generation

Do **not** use `git commit -m "..."` — the `-m` flag bypasses the hook.

Instead use:

```bash
git commit
```

The hook will call the GitHub Models API, pre-fill your commit message, and open your editor so you can review and adjust before confirming.

### Auto-push

`post-commit` fires automatically after every `git commit`. No action needed.
On first push to a new branch it sets the upstream automatically.

### Auto PR creation

`pre-push` fires automatically on every `git push`.
It skips PR creation if:
- You are on `main` or `master`
- A PR already exists for the branch
- There are no commits ahead of the base branch

---

## Debug Mode

All hooks support a `HOOK_DEBUG` flag. Set it to `1` to see verbose output:

```bash
HOOK_DEBUG=1 git commit
```

```bash
HOOK_DEBUG=1 git push
```

This is useful for diagnosing why a hook skipped or failed without modifying the hook files.

---

## PR Template (`pr_template.md`)

The `pre-push` hook loads `pr_template.md` from this directory and uses it as the PR body when creating draft PRs. The following values are injected automatically at PR creation time:

- **Type** — the matching type checkbox is pre-checked based on the branch prefix
- **Summary** — pre-filled from the branch name slug
- **Changes** — populated with the list of files changed against the base branch

To customize what appears in every PR:
- Edit `pr_template.md` directly
- Add, remove, or reorder sections as needed
- The hook will pick up changes automatically on next push

To update an existing PR body after editing the template:

```bash
gh pr edit --body "$(cat ~/.copilot/hooks/pr_template.md)"
```

Or open the PR in your browser:

```bash
gh pr view --web
```

---

## Notes

- Hooks apply globally once `core.hooksPath` is set — no per-project setup needed.
- If `gh` is missing or not authenticated, PR and AI steps are skipped safely.
- `post-commit` skips if no remote is configured.
- `pre-push` does not create PRs from `main` or `master`.
- To disable hooks temporarily for a single commit: `git commit --no-verify`
- To disable hooks temporarily for a single push: `git push --no-verify`

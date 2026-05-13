# Global Git Hooks (`~/.copilot/hooks`)

This directory contains global Git hooks shared across repositories.

## Hooks Included

- `prepare-commit-msg`
  Generates a commit message from the staged diff using GitHub Models via `gh` auth token.
- `post-commit`
  Automatically pushes the current branch after each commit (sets upstream on first push).
- `pre-push`
  Attempts to auto-create a draft GitHub PR for the current branch if one does not already exist.

## Requirements

- `git`
- `gh` (GitHub CLI)
- `curl`
- `python3`
- A GitHub account authenticated in `gh`

## macOS Install (Homebrew)

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

```bash
brew install git
```

```bash
brew install gh
```

```bash
brew install python
```

## Authenticate GitHub CLI

```bash
gh auth login
```

## Enable Hooks Globally

```bash
git config --global core.hooksPath "$HOME/.copilot/hooks"
```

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

## Verify Configuration

```bash
git config --global --get core.hooksPath
```

Expected output:

`/Users/jeremy/.copilot/hooks`

## Notes

- Hooks run for all repositories once `core.hooksPath` is set.
- If `gh` is missing or not authenticated, PR/AI steps are skipped safely.
- `post-commit` may fail on repos without a configured remote.
- `pre-push` does not auto-create PRs from `main`/`master`.
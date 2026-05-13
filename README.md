# ~/.copilot

Global GitHub Copilot instructions and Git hooks for use across all repositories on your machine.

Clone this repo into your home folder and follow the setup steps below.

---

## What's Included

| Path | Purpose |
|------|---------|
| `copilot-instructions.md` | Global Copilot behavior instructions applied to every workspace |
| `instructions/python.instructions.md` | Python-specific coding standards |
| `instructions/bash.instructions.md` | Bash-specific coding standards |
| `test-instructions.md` | Language-agnostic testing standards |
| `hooks/prepare-commit-msg` | Auto-generates commit messages using GitHub Models API |
| `hooks/post-commit` | Auto-pushes branch to remote after every commit |
| `hooks/pre-push` | Auto-creates a draft GitHub PR on push |
| `hooks/pr_template.md` | PR body template with dynamic value injection |

---

## Requirements

- macOS
- `git`
- `gh` (GitHub CLI)
- `curl`
- `python3`
- VS Code with the [GitHub Copilot extension](https://marketplace.visualstudio.com/items?itemName=GitHub.copilot)

---

## Install

### 1. Install Homebrew

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

### 2. Install Dependencies

```bash
brew install git gh python
```

### 3. Authenticate GitHub CLI

```bash
gh auth login
```

Follow the prompts. When asked for preferred protocol, choose **SSH**.

### 4. Clone This Repo

```bash
git clone git@github.com:jmgibson1976/.copilot.git ~/.copilot
```

### 5. Enable Global Git Hooks

```bash
git config --global core.hooksPath "$HOME/.copilot/hooks"
```

### 6. Make Hooks Executable

```bash
chmod +x ~/.copilot/hooks/prepare-commit-msg
chmod +x ~/.copilot/hooks/post-commit
chmod +x ~/.copilot/hooks/pre-push
```

### 7. Add Your SSH Key to macOS Keychain

Avoids passphrase prompts on every push:

```bash
ssh-add --apple-use-keychain ~/.ssh/id_rsa
```

### 8. Configure VS Code

Add the following to your VS Code `settings.json` (`Cmd+Shift+P` → `Open User Settings JSON`):

```json
{
  "github.copilot.chat.codeGeneration.instructions": [
    { "file": "~/.copilot/copilot-instructions.md" }
  ]
}
```

---

## How It Works

### Copilot Instructions

VS Code automatically applies `copilot-instructions.md` and files in `instructions/` to every Copilot interaction based on the `applyTo` patterns defined in each file.

To add your own instruction file, create a new `.md` file in `instructions/` with this frontmatter:

```markdown
---
applyTo: "**/*.ext"
---

# Your instructions here
```

### Git Hooks

Hooks fire automatically on every `git commit` and `git push` across all repositories — no per-project setup needed.

See **[hooks/README.md](hooks/README.md)** for full usage, debug mode, PR template customization, and bypass instructions.

---

## Verify Setup

```bash
git config --global --get core.hooksPath
# Expected: /Users/<you>/.copilot/hooks

gh auth status
# Expected: Logged in to github.com

ls -l ~/.copilot/hooks
# Expected: all three hook files show -rwxr-xr-x
```

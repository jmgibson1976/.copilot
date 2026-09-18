#!/usr/bin/env python3
"""Turn a unified diff into a prioritized, budgeted context block for a commit-message model.

Reads `git diff --cached` on stdin and prints:

  1. FILES — every changed file with status and +/- line counts. Always complete, so the model
     knows the whole shape of the commit even when it cannot see every hunk.
  2. DIFF — per-file hunks, CODE FIRST and prose LAST, each file capped so no single file can
     crowd the rest out, filled until the character budget runs out. Lock files and generated
     output are never sent. Anything cut is named, so the model knows what it did not see.

Why: `head -c N` over a diff that git orders by path (uppercase first) hands the model CLAUDE.md
and docs/ on any sizeable commit and never the code, which is how a 50-file feature was titled
"fix: update CLAUDE.md for clarity and accuracy".

Paths are decoded from git's C-style quoting. Git quotes any path holding a non-ASCII byte
(`core.quotepath`, default on) and ALWAYS quotes one holding a `"`, `\\` or control character, so
the Volt pages (`⚡store.blade.php`) arrive as `diff --git "a/...\342\232\241store.blade.php" "b/..."`.
A header regex that only knew the bare form parsed a ⚡-only commit as zero files (the hook then
reported "no staged diff found") and, in a mixed commit, dropped every ⚡ file from the list and
charged its hunks to the previous file. Stdin is decoded with replacement, never strictly: one
Latin-1 byte in a staged file must not become the same misleading skip.
"""
from __future__ import annotations

import argparse
import re
import sys
from typing import Dict, List

# Each side is either bare (`a/path`) or C-quoted (`"a/pa\\th"`); the quoted form may contain
# escaped quotes, so it is matched as a run of non-quote-non-backslash chars or escape pairs.
DIFF_HEADER = re.compile(
    r'^diff --git (?:"a/((?:[^"\\]|\\.)*)"|a/(.*?)) (?:"b/((?:[^"\\]|\\.)*)"|b/(.*))$'
)
RENAME_FROM = "rename from "

C_ESCAPES = {"a": 7, "b": 8, "f": 12, "n": 10, "r": 13, "t": 9, "v": 11, "\\": 92, '"': 34}


def unquote(token: str) -> str:
    """Decode a git C-quoted path (`"...\\342\\232\\241..."`); a bare token is returned as-is."""
    if len(token) < 2 or token[0] != '"' or token[-1] != '"':
        return token
    raw = bytearray()
    body = token[1:-1]
    i = 0
    while i < len(body):
        ch = body[i]
        if ch != "\\" or i + 1 >= len(body):
            raw.extend(ch.encode("utf-8", errors="replace"))
            i += 1
            continue
        nxt = body[i + 1]
        if nxt in "01234567":
            octal = body[i + 1 : i + 4]
            digits = ""
            for d in octal:
                if d in "01234567":
                    digits += d
                else:
                    break
            raw.append(int(digits, 8) & 0xFF)
            i += 1 + len(digits)
        elif nxt in C_ESCAPES:
            raw.append(C_ESCAPES[nxt])
            i += 2
        else:
            raw.extend(nxt.encode("utf-8", errors="replace"))
            i += 2
    return raw.decode("utf-8", errors="replace")

# Never worth model attention: generated, vendored, or lockstep-with-something-else.
SKIP_PATTERNS = [
    re.compile(p)
    for p in (
        r"(^|/)(package-lock\.json|yarn\.lock|pnpm-lock\.yaml|composer\.lock|Cargo\.lock|go\.sum|poetry\.lock|Gemfile\.lock)$",
        r"(^|/)(vendor|node_modules|dist|build|graphify-out|\.next|coverage|storage/framework)/",
        r"\.(min\.js|min\.css|map|snap|lock)$",
        r"(^|/)public/(build|hot)(/|$)",
    )
]

PROSE_EXT = (".md", ".mdx", ".txt", ".rst", ".adoc")
CONFIG_EXT = (".json", ".yaml", ".yml", ".toml", ".ini", ".env", ".neon", ".xml", ".conf")
CONFIG_NAMES = ("Dockerfile", "Makefile", "Caddyfile", "compose.yaml", "compose.yml")


def priority(path: str) -> int:
    """Lower runs first. 0 code, 1 tests, 2 config/build/schemas, 3 prose, 9 skip."""
    lower = path.lower()
    base = lower.rsplit("/", 1)[-1]

    for pattern in SKIP_PATTERNS:
        if pattern.search(path):
            return 9

    if lower.endswith(PROSE_EXT):
        return 3
    if base in ("claude.md", "readme", "license", "changelog"):
        return 3

    if "/tests/" in f"/{lower}" or "/test/" in f"/{lower}" or base.endswith(("_test.go", ".test.js", ".test.ts", ".bats", "test.php")):
        return 1

    if lower.endswith(CONFIG_EXT) or base in tuple(n.lower() for n in CONFIG_NAMES):
        return 2

    return 0


class FileDiff:
    def __init__(self, path: str) -> None:
        self.path = path
        self.status = "M"
        self.binary = False
        self.lines: List[str] = []
        self.added = 0
        self.removed = 0
        self.old_path = path

    def note_line(self, line: str) -> None:
        if line[:4] in ("--- ", "+++ ") and line[4:5] == '"':
            line = line[:4] + unquote(line[4:].strip())
        self.lines.append(line)
        if line.startswith("new file mode"):
            self.status = "A"
        elif line.startswith("deleted file mode"):
            self.status = "D"
        elif line.startswith(RENAME_FROM):
            self.status = "R"
            self.old_path = unquote(line[len(RENAME_FROM):].strip())
        elif line.startswith("Binary files"):
            self.binary = True
        elif line.startswith("+") and not line.startswith("+++"):
            self.added += 1
        elif line.startswith("-") and not line.startswith("---"):
            self.removed += 1

    def body(self) -> str:
        return "\n".join(self.lines)


def parse(diff_text: str) -> List[FileDiff]:
    files: List[FileDiff] = []
    current = None
    for line in diff_text.splitlines():
        header = DIFF_HEADER.match(line)
        if header:
            quoted_a, bare_a, quoted_b, bare_b = header.groups()
            path_a = unquote(f'"{quoted_a}"') if quoted_a is not None else bare_a
            path_b = unquote(f'"{quoted_b}"') if quoted_b is not None else bare_b
            current = FileDiff(path_b)
            files.append(current)
            # The header is re-emitted decoded so the model reads the same path the FILES list names.
            current.lines.append(f"diff --git a/{path_a} b/{path_b}")
            continue
        if current is not None:
            current.note_line(line)
    return files


def build(diff_text: str, budget: int) -> str:
    files = parse(diff_text)
    if not files:
        return ""

    out: List[str] = []
    out.append("FILES (complete list; status, +added/-removed lines):")
    for f in files:
        label = f.path if f.status != "R" else f"{f.old_path} -> {f.path}"
        detail = "binary" if f.binary else f"+{f.added}/-{f.removed}"
        skipped = "  [generated or lock file: hunks not sent]" if priority(f.path) == 9 else ""
        out.append(f"  {f.status}  {label}  ({detail}){skipped}")

    candidates = [f for f in files if priority(f.path) != 9 and not f.binary]
    # Stable sort: code, tests, config, prose; within a tier keep git's order.
    candidates.sort(key=lambda f: priority(f.path))

    # No file may take more than a quarter of the budget, so a giant refactor of one file cannot
    # hide the ten small files that say what the commit is for.
    per_file_cap = max(2000, budget // 4)
    remaining = budget
    shown: List[str] = []
    truncated: List[str] = []
    omitted: List[str] = []

    for f in candidates:
        if remaining < 400:
            omitted.append(f.path)
            continue
        body = f.body()
        cap = min(per_file_cap, remaining)
        if len(body) > cap:
            cut = body[:cap]
            cut = cut[: cut.rfind("\n")] if "\n" in cut else cut
            hidden = body.count("\n") - cut.count("\n")
            shown.append(f"{cut}\n[... {hidden} more lines of {f.path} not shown]")
            truncated.append(f.path)
            remaining -= len(cut)
        else:
            shown.append(body)
            remaining -= len(body)

    out.append("")
    out.append(
        "DIFF (prioritized: source code first, then tests, then config and schemas, then prose;"
        f" {len(candidates) - len(omitted)} of {len(candidates)} files shown"
        + (f", {len(truncated)} truncated" if truncated else "")
        + "):"
    )
    if omitted:
        out.append("  Not shown for space: " + ", ".join(omitted))
    out.append("")
    out.extend(shown)
    return "\n".join(out)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    parser.add_argument("--budget", type=int, default=60000, help="max characters of hunks to emit")
    args = parser.parse_args()

    # Bytes in, replacement-decoded: a strict decode of one Latin-1 byte would traceback and read
    # as "no staged diff" in the hook.
    text = sys.stdin.buffer.read().decode("utf-8", errors="replace")
    result = build(text, max(1000, args.budget))
    if not result:
        return 1
    sys.stdout.buffer.write(result.encode("utf-8", errors="replace"))
    return 0


if __name__ == "__main__":
    sys.exit(main())

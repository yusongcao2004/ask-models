# ask-models

English · [简体中文](README.zh-CN.md) · [Deutsch](README.de.md)

I use this Bash script to send the same question to Codex CLI, Claude Code or Antigravity in parallel. It prints each reply and keeps a copy of the question, replies and logs on disk.

## Try it offline

From the repository root I can read the help and run the test suite. The tests use local stand-ins for all three tools.

```bash
./bin/ask-models --help
bash tests/run.sh
```

## Installation

I can run the script directly from the checkout. To keep a copy in my local bin directory, I run these commands from the repository root.

```bash
mkdir -p "$HOME/.local/bin"
install -m 755 bin/ask-models "$HOME/.local/bin/ask-models"
"$HOME/.local/bin/ask-models" --help
```

For a live question I need the command for each selected tool installed and signed in. The script looks for `codex`, `claude` and `agy` on my PATH. I can set `ASK_AGY_BIN` to an executable path. Without that override or an `agy` on PATH, the script tries the helper inside the macOS Gemini app.

## Asking a question

I type a question on standard input, pipe it in, or pass its path with `--file`. I use `--from claude` to skip Claude Code and ask the other two. With `--to codex,agy` I select those two directly. Without either option, the script tries all three. I can use `cc` for Claude Code and `gemini` or `antigravity` for Antigravity.

The question must contain some non-whitespace text. A NUL byte is rejected because Antigravity takes its question as a command argument. I leave sensitive material out of the question. Each selected CLI receives it, and the Antigravity prompt also appears in its local process arguments.

Each CLI chooses its own model. I can override it with `ASK_CODEX_MODEL`, `ASK_CLAUDE_MODEL` or `ASK_AGY_MODEL`. I can set Claude's effort with `ASK_CLAUDE_EFFORT`. Each tool starts in a run-specific working directory. The script requests read-only mode for Codex, an empty tool list for Claude and sandbox mode for Antigravity.

I allow 600 seconds for the helpers. I can set a different whole number of seconds with `--timeout` or `ASK_MODELS_TIMEOUT`. At the deadline the script stops unfinished helpers and processes still in their process groups. When a helper exits on its own, the script also stops remaining children in that group. Completed replies are kept.

By default I find each run in a new private directory under `~/.cache/ask-models/`. I can use `--out` with a new or empty directory. The script prints the directory name with the results. An exit code of 0 means at least one helper exited successfully with a nonblank reply. Code 1 means setup failed or no helper answered, 2 means invalid input, and 3 means the script detected a nested consultation.

I use [the optional skill](skill/SKILL.md) with hosts that load a local skills directory. I put the script on PATH and copy the skill file into an `ask-models` subdirectory of the host's skills directory.

I tested the script offline with Bash 3.2 on macOS. Live provider responses, the current CLI options and Linux compatibility are outside that check.

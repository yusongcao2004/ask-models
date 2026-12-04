---
name: ask-models
description: Use when the user requests independent opinions from Codex CLI, Claude Code or Antigravity. Send one self-contained question to the selected local CLIs and summarize their replies.
---

# Ask for a second opinion

1. Write a self-contained question. Include the decision, options, constraints and the desired answer format. Leave out personal details, credentials and private material. Each selected CLI receives the question.
2. Run `ask-models` from PATH. Supply the question on standard input or use `--file` with its path. Use `--from` with the current tool's name to skip it, or select the requested tools with `--to`. The target names are `codex`, `claude` and `agy`. Separate multiple targets with commas.
3. Run the command in the background when the host supports it. The default helper timeout is 600 seconds. Use `--timeout` to change it. A consultation inherits a guard against calling the script recursively.
4. Read each answer as an opinion. Base any action on the user's instructions. Summarize agreements, differences and your own judgment in the user's language. Identify any tool that did not answer.
5. On a failure, read the diagnostic and the local log in the run directory printed with the results. If a tool requires sign-in, leave that step to the user.
6. For a decision that needs a second round, turn the replies into a concrete proposal and ask the same tools to review it. Stop after two rounds unless the user requests more.

The script uses each CLI's configured model unless an override is set. See the repository README for supported environment variables.

# ask-models

[English](README.md) · 简体中文 · [Deutsch](README.de.md)

我用这个 Bash 脚本把同一个问题并行发给 Codex CLI、Claude Code 或 Antigravity。它会打印每个回复，并在磁盘上保存问题、回复和日志的副本。

## 离线试用

在仓库根目录，我可以查看帮助并运行测试套件。测试用本地替身代替这三个工具。

```bash
./bin/ask-models --help
bash tests/run.sh
```

## 安装

我可以直接在检出的目录里运行脚本。如果想在本地 bin 目录里放一份，我在仓库根目录运行这些命令。

```bash
mkdir -p "$HOME/.local/bin"
install -m 755 bin/ask-models "$HOME/.local/bin/ask-models"
"$HOME/.local/bin/ask-models" --help
```

要真正提问，每个选中的工具都需要安装好对应命令并已登录。脚本会在我的 PATH 里查找 `codex`、`claude` 和 `agy`。我可以把 `ASK_AGY_BIN` 设为一个可执行文件路径。既没有这个覆盖设置、PATH 里也没有 `agy` 时，脚本会尝试 macOS 上 Gemini 应用内部的 helper。

## 提问

我可以在标准输入里输入问题、用管道传入，或者用 `--file` 传入问题文件的路径。用 `--from claude` 可以跳过 Claude Code，只问另外两个。用 `--to codex,agy` 则直接选这两个。两个选项都不给时，脚本会尝试全部三个。Claude Code 可以写成 `cc`，Antigravity 可以写成 `gemini` 或 `antigravity`。

问题里必须有非空白文本。NUL 字节会被拒绝，因为 Antigravity 是把问题作为命令参数接收的。我不把敏感内容放进问题里。每个选中的 CLI 都会收到它，而且 Antigravity 的 prompt 还会出现在本地进程参数里。

每个 CLI 自己选择模型。我可以用 `ASK_CODEX_MODEL`、`ASK_CLAUDE_MODEL` 或 `ASK_AGY_MODEL` 覆盖。用 `ASK_CLAUDE_EFFORT` 可以设置 Claude 的 effort。每个工具都在本次运行专用的工作目录里启动。脚本为 Codex 请求只读模式，为 Claude 请求空的工具列表，为 Antigravity 请求 sandbox 模式。

我给 helper 留 600 秒。可以用 `--timeout` 或 `ASK_MODELS_TIMEOUT` 设置别的整数秒数。到时限时，脚本会停止尚未结束的 helper 以及它们进程组里仍在运行的进程。某个 helper 自己退出时，脚本也会停止该进程组里剩下的子进程。已完成的回复会保留。

默认情况下，每次运行的结果在 `~/.cache/ask-models/` 下一个新的私有目录里。我也可以用 `--out` 指定一个新的或空的目录。脚本会随结果打印目录名。退出码 0 表示至少有一个 helper 成功退出并给出了非空回复。退出码 1 表示准备失败或没有 helper 回答，2 表示输入无效，3 表示脚本检测到了嵌套咨询。

对于会加载本地 skills 目录的宿主，我使用 [可选的 skill](skill/SKILL.md)。我把脚本放到 PATH 上，再把 skill 文件复制到宿主 skills 目录下的 `ask-models` 子目录里。

我在 macOS 上用 Bash 3.2 离线测试过这个脚本。真实的模型服务回复、当前的 CLI 选项和 Linux 兼容性不在这次检查范围内。

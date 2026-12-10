#!/bin/bash
# Offline tests. Fake codex / claude / agy programs are put first on PATH,
# so nothing is sent anywhere and no account is needed.
#   bash tests/run.sh
set -eu
HERE="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
ASK="$HERE/../bin/ask-models"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/ask-models-test.XXXXXXXX")"
# macOS keeps its temp folder behind a symlink. Use the real path, because
# ask-models resolves a relative --out directory to its real location.
TMP="$(CDPATH= cd -- "$TMP" && pwd -P)"
trap 'find "$TMP" -depth -delete' EXIT
STUBS="$TMP/stubs"
mkdir -p "$STUBS" "$TMP/home"
export HOME="$TMP/home" ARG_LOG_DIR="$TMP"

# codex: writes its answer to the file given after -o, like the real "codex exec".
cat > "$STUBS/codex" <<'EOF'
#!/bin/bash
printf '%s\0' "$@" > "$ARG_LOG_DIR/codex.args"
out=""
while [ $# -gt 0 ]; do [ "$1" = "-o" ] && out="$2"; shift; done
cat > "$ARG_LOG_DIR/codex.prompt"
[ "${FAKE_CODEX:-ok}" = "fail" ] && { echo "boom" >&2; exit 1; }
echo "codex-answer" > "$out"
EOF
# claude: prints its answer on stdout.
cat > "$STUBS/claude" <<'EOF'
#!/bin/bash
printf '%s\0' "$@" > "$ARG_LOG_DIR/claude.args"
cat > "$ARG_LOG_DIR/claude.prompt"
case "${FAKE_CLAUDE:-ok}" in
  nologin) echo "Not logged in. Please run /login" >&2; exit 1 ;;
  unrelated) echo "OAuth service unavailable" >&2; exit 1 ;;
  status124) echo "tool returned early" >&2; exit 124 ;;
  blank) printf ' \n\t'; exit 0 ;;
  bytes) printf '\377'; exit 0 ;;
esac
echo "claude-answer"
EOF
# agy: prints its answer on stdout, or hangs when asked to.
cat > "$STUBS/agy" <<'EOF'
#!/bin/bash
printf '%s\0' "$@" > "$ARG_LOG_DIR/agy.args"
printf '%s' "${!#}" > "$ARG_LOG_DIR/agy.prompt"
case "${FAKE_AGY:-ok}" in
  hang|own-timeout)
    ( trap '' TERM; : > "$CHILD_PID_FILE.ready"; exec -a "$CHILD_PID_FILE" sleep 15 ) &
    child=$!
    while [ ! -f "$CHILD_PID_FILE.ready" ]; do sleep 0.1; done
    printf '%s\n' "$child" > "$CHILD_PID_FILE"
    [ "$FAKE_AGY" = own-timeout ] && exit 124
    wait "$child"
    ;;
esac
echo "agy-answer"
EOF
chmod +x "$STUBS"/*
export PATH="$STUBS:/usr/bin:/bin"
unset ASK_MODELS_ACTIVE ASK_AGY_BIN ASK_CODEX_MODEL ASK_CLAUDE_MODEL ASK_CLAUDE_EFFORT
unset ASK_AGY_MODEL ASK_MODELS_TIMEOUT FAKE_CODEX FAKE_CLAUDE FAKE_AGY
set +e

PASS=0; FAIL=0
check() { # name, expected exit code, actual exit code, [text that must appear], [text that must not appear]
  local ok=1
  [ "$2" = "$3" ] || ok=0
  [ -n "${4:-}" ] && { grep -q -- "$4" "$TMP/out" || ok=0; }
  [ -n "${5:-}" ] && { grep -q -- "$5" "$TMP/out" && ok=0; }
  if [ $ok = 1 ]; then PASS=$((PASS + 1)); echo "ok    $1"
  else FAIL=$((FAIL + 1)); echo "FAIL  $1 (exit $3, wanted $2)"; sed 's/^/      /' "$TMP/out"; fi
}
run() { "$@" > "$TMP/out" 2>&1; echo $?; }
echo "what do you think?" > "$TMP/q.txt"

rc=$(run /bin/bash "$ASK" --help);                                              check "help lists output and timeout options" 0 "$rc" "--out DIR.*--timeout SECONDS"
rc=$(run /bin/bash "$ASK" --nope);                                              check "unknown option" 2 "$rc" "unknown option"
rc=$(run /bin/bash "$ASK" --to nobody --file "$TMP/q.txt");                     check "unknown target" 2 "$rc" "unknown target"
rc=$(run /bin/bash "$ASK" --to claude --from claude --file "$TMP/q.txt");       check "nobody left to ask" 2 "$rc" "nobody left"
: > "$TMP/empty.txt"
rc=$(run /bin/bash "$ASK" --out "$TMP/o0" --file "$TMP/empty.txt");             check "empty prompt" 2 "$rc" "empty prompt"
rc=$(ASK_MODELS_ACTIVE=1 run /bin/bash "$ASK" --file "$TMP/q.txt");             check "nesting refused" 3 "$rc" "nesting is refused"

for opt in --to --from --file --out --timeout; do
  rc=$(run /bin/bash "$ASK" "$opt")
  check "missing value for $opt" 2 "$rc" "$opt requires a value"
done
rc=$(run /bin/bash "$ASK" --file --to agy)
check "a flag cannot consume the next flag" 2 "$rc" "--file requires a value"
rc=$(run /bin/bash "$ASK" --out "$TMP/empty-value" --file "" < "$TMP/q.txt")
check "an explicit empty filename is refused" 2 "$rc" "--file requires a value"
rc=$(run /bin/bash "$ASK" --out "$TMP/caller" --from typo --file "$TMP/q.txt")
check "unknown caller is refused" 2 "$rc" "unknown caller"
for duration in 0 -1 1.5 invalid 999999999999999999999999; do
  rc=$(run /bin/bash "$ASK" --out "$TMP/bad-timeout" --to agy --timeout "$duration" --file "$TMP/q.txt")
  check "invalid timeout $duration" 2 "$rc" "positive whole number"
done
rc=$(ASK_MODELS_TIMEOUT=invalid run /bin/bash "$ASK" --out "$TMP/env-timeout" --file "$TMP/q.txt")
check "invalid timeout from environment" 2 "$rc" "positive whole number"
for list in ',agy' 'agy,' 'agy, ,codex'; do
  rc=$(run /bin/bash "$ASK" --out "$TMP/empty-target" --to "$list" --file "$TMP/q.txt")
  check "empty target in $list" 2 "$rc" "empty target"
done
mkdir "$TMP/glob"
: > "$TMP/glob/codex"
rc=$(cd "$TMP/glob" && run /bin/bash "$ASK" --out "$TMP/pattern" --to '*' --file "$TMP/q.txt")
check "target pattern cannot select a filename" 2 "$rc" "unknown target"
rc=$(run /bin/bash "$ASK" --out "$TMP/aliases" --from cc --to 'claude, gemini agy' --timeout 008 --file "$TMP/q.txt")
check "caller alias, spaces and decimal timeout" 0 "$rc" "agy-answer" "claude-answer"
[ "$(grep -c '^agy-answer$' "$TMP/out")" = 1 ]
check "aliases of one tool ask it once" 0 $?

rc=$(run /bin/bash "$ASK" --out "$TMP/o1" --file "$TMP/q.txt");                 check "all three answer" 0 "$rc" "agy-answer"
grep -q "codex-answer" "$TMP/out" && grep -q "claude-answer" "$TMP/out";        check "all three answers printed" 0 $? ""
grep -q "what do you think?" "$TMP/o1/prompt.txt" && grep -q "Do not edit or create files" "$TMP/o1/prompt.txt"
                                                                                check "prompt has rules and question" 0 $? ""

# Check the actual provider arguments, including the empty tool list for Claude.
printf '%s\0' exec -s read-only --skip-git-repo-check --ephemeral -o "$TMP/o1/codex.md" - > "$TMP/expected"
cmp -s "$TMP/expected" "$TMP/codex.args"; check "Codex uses its own default model" 0 $?
printf '%s\0' -p --no-session-persistence --tools "" > "$TMP/expected"
cmp -s "$TMP/expected" "$TMP/claude.args"; check "Claude uses its own default model and effort" 0 $?
{ printf '%s\0' --sandbox --print-timeout 600s -p; cat "$TMP/o1/prompt.txt"; printf '\0'; } > "$TMP/expected"
cmp -s "$TMP/expected" "$TMP/agy.args"; check "Antigravity uses its own default model" 0 $?
grep -q 'Codex CLI (CLI default)' "$TMP/out"; check "default label does not guess the configured model" 0 $?

rc=$(run /bin/bash "$ASK" --out "$TMP/missing" --file "$TMP/no such question")
check "missing file returns an input error" 1 "$rc"
rc=$(run /bin/bash "$ASK" --out "$TMP/read-error" < "$TMP")
check "unreadable stdin returns an input error" 1 "$rc"
# Fit the question exactly inside a small file limit. Adding the preamble exceeds it.
( trap '' XFSZ; ulimit -f 1 && printf 'q%4096s' x > "$TMP/full-question" ) 2>/dev/null
rc=$(trap '' XFSZ; ulimit -f 1 && run /bin/bash "$ASK" --out "$TMP/full" --to codex --file "$TMP/full-question")
check "a partial prompt write is an error" 1 "$rc" "could not write the consultation prompt"
[ ! -e "$TMP/full/codex.rc" ]; check "a truncated prompt never reaches a helper" 0 $?
printf ' \t\r\n' > "$TMP/blank-question"
rc=$(run /bin/bash "$ASK" --out "$TMP/blank-out" --file "$TMP/blank-question")
check "a whitespace-only question is refused" 2 "$rc" "empty prompt"
printf 'before\0after' > "$TMP/nul-question"
rc=$(run /bin/bash "$ASK" --out "$TMP/nul-out" --file "$TMP/nul-question")
check "a NUL byte is refused before a helper starts" 2 "$rc" "NUL byte"
[ ! -e "$TMP/nul-out/agy.md" ]; check "no reply files for a binary question" 0 $?

# The same non-UTF-8 byte and trailing newlines must reach all three tools.
printf '%s\377\n\n' 'literal $() *' > "$TMP/-n"
mkdir "$TMP/empty run"
rc=$(cd "$TMP" && PATH="stubs:/usr/bin:/bin" ASK_AGY_BIN=./stubs/agy \
     ASK_CODEX_MODEL='first *' ASK_CLAUDE_MODEL='second *' ASK_CLAUDE_EFFORT='effort *' ASK_AGY_MODEL='third *' \
     run /bin/bash "$ASK" --out "empty run" --file -n)
check "relative paths, empty output directory and dash-prefixed input" 0 "$rc" "agy-answer"
cmp -s "$TMP/-n" "$TMP/empty run/question.txt" && cmp -s "$TMP/empty run/prompt.txt" "$TMP/agy.prompt" &&
  cmp -s "$TMP/agy.prompt" "$TMP/codex.prompt" && cmp -s "$TMP/agy.prompt" "$TMP/claude.prompt"
check "all tools receive identical question bytes" 0 $?
printf '%s\0' exec -s read-only --skip-git-repo-check --ephemeral -m 'first *' -o "$TMP/empty run/codex.md" - > "$TMP/expected"
cmp -s "$TMP/expected" "$TMP/codex.args"; check "Codex model stays one argument" 0 $?
printf '%s\0' -p --no-session-persistence --tools "" --model 'second *' --effort 'effort *' > "$TMP/expected"
cmp -s "$TMP/expected" "$TMP/claude.args"; check "Claude overrides stay separate arguments" 0 $?
{ printf '%s\0' --sandbox --print-timeout 600s --model 'third *' -p; cat "$TMP/empty run/prompt.txt"; printf '\0'; } > "$TMP/expected"
cmp -s "$TMP/expected" "$TMP/agy.args"; check "Antigravity model stays one argument" 0 $?

rc=$(run /bin/bash "$ASK" --out "$TMP/o1" --file "$TMP/o1/question.txt")
check "refusing to overwrite an earlier run" 1 "$rc" "output directory must be empty"
cmp -s "$TMP/q.txt" "$TMP/o1/question.txt"; check "previous question survives" 0 $?
mkdir "$TMP/hidden"
ln -s "$TMP/q.txt" "$TMP/hidden/.private"
rc=$(run /bin/bash "$ASK" --out "$TMP/hidden" --file "$TMP/q.txt")
check "hidden entries also count as existing data" 1 "$rc" "output directory must be empty"

rc=$(umask 000; run /bin/bash "$ASK" --to codex --file "$TMP/q.txt")
check "default output works without a pre-existing cache" 0 "$rc" "codex-answer"
for saved in "$HOME"/.cache/ask-models/run.*; do
  [ "$(LC_ALL=C ls -ld "$saved" | cut -c1-10)" = drwx------ ] &&
  [ "$(LC_ALL=C ls -l "$saved/question.txt" | cut -c1-10)" = -rw------- ]
  check "private cache permissions under a permissive umask" 0 $?
done
rc=$(unset HOME; run /bin/bash "$ASK" --to codex --file "$TMP/q.txt")
check "missing home has an actionable error" 1 "$rc" "supply --out"
rc=$(ASK_AGY_BIN=./missing-command run /bin/bash "$ASK" --out "$TMP/missing-cli" --to agy --file "$TMP/q.txt")
check "a missing executable returns failure with a diagnostic" 1 "$rc" "missing-command"
rc=$(FAKE_CLAUDE=blank run /bin/bash "$ASK" --out "$TMP/blank-answer" --to claude --file "$TMP/q.txt")
check "a whitespace-only answer is a failure" 1 "$rc" "NO ANSWER"
rc=$(FAKE_CLAUDE=bytes run /bin/bash "$ASK" --out "$TMP/bytes-answer" --to claude --file "$TMP/q.txt")
check "non-UTF-8 answer without a final newline" 0 "$rc"
rc=$(FAKE_CLAUDE=unrelated run /bin/bash "$ASK" --out "$TMP/auth-error" --to claude --file "$TMP/q.txt")
check "an OAuth service error keeps its diagnostic" 1 "$rc" "service unavailable" "sign-in problem"
rc=$(FAKE_CLAUDE=status124 run /bin/bash "$ASK" --out "$TMP/provider-error" --to claude --file "$TMP/q.txt")
check "a helper's own exit 124 keeps its diagnostic" 1 "$rc" "tool returned early" "timed out after"
rc=$(run /bin/bash -c '"$@" >&-' _ "$ASK" --out "$TMP/display-error" --to codex --file "$TMP/q.txt")
check "a failed answer write returns an error" 1 "$rc"

rc=$(run /bin/bash "$ASK" --out "$TMP/o2" --from claude --file "$TMP/q.txt");   check "--from skips the caller" 0 "$rc" "codex-answer" "claude-answer"
rc=$(run /bin/bash "$ASK" --out "$TMP/o3" --to gemini < "$TMP/q.txt");          check "stdin prompt and alias" 0 "$rc" "agy-answer" "codex-answer"

rc=$(FAKE_CLAUDE=nologin run /bin/bash "$ASK" --out "$TMP/o4" --to claude,codex --file "$TMP/q.txt")
                                                                                check "one not signed in, other answers" 0 "$rc" "sign-in problem"
rc=$(FAKE_CLAUDE=nologin run /bin/bash "$ASK" --out "$TMP/o5" --to claude --file "$TMP/q.txt")
                                                                                check "no answers at all exits 1" 1 "$rc" "sign-in problem"
rc=$(FAKE_CODEX=fail run /bin/bash "$ASK" --out "$TMP/o6" --to codex --file "$TMP/q.txt")
                                                                                check "tool error shows log tail" 1 "$rc" "boom"
child_stopped() {
  local child attempt
  [ -s "$1" ] && read -r child < "$1" || return 1
  case "$child" in ''|*[!0-9]*) return 1 ;; esac
  for ((attempt=0; attempt<10; attempt++)); do
    kill -0 "$child" 2>/dev/null || return 0
    sleep 0.1
  done
  # A zombie has exited, even if its new parent has yet to reap it.
  case "$(ps -o stat= -p "$child" 2>/dev/null)" in *Z*) return 0 ;; esac
  kill -0 "$child" 2>/dev/null || return 0
  # Only clean up a live fixture if its unique argv still matches the PID.
  if [ "$(ps -ww -o command= -p "$child" 2>/dev/null)" = "$1 15" ]; then
    kill -KILL "$child" 2>/dev/null
  fi
  return 1
}

start=$SECONDS
rc=$(FAKE_AGY=hang CHILD_PID_FILE="$TMP/timeout-child" run /bin/bash "$ASK" --out "$TMP/o7" --to agy,codex --timeout 2 --file "$TMP/q.txt")
                                                                                check "timeout keeps the other answer" 0 "$rc" "codex-answer" "agy-answer"
[ $((SECONDS - start)) -lt 12 ];                                                check "timeout returns promptly" 0 $? ""
grep -q "timed out after 2s" "$TMP/o7/agy.log";                                 check "timeout is logged" 0 $? ""
[ "$(cat "$TMP/o7/agy.rc")" = 124 ];                                            check "timeout saves failure status" 0 $? ""
child_stopped "$TMP/timeout-child";                                             check "timeout stops a child ignoring TERM" 0 $? ""

rc=$(FAKE_AGY=own-timeout CHILD_PID_FILE="$TMP/early-child" run /bin/bash "$ASK" \
  --out "$TMP/early-exit" --to agy,codex --timeout 5 --file "$TMP/q.txt")
check "helper's own timeout keeps the finished answer" 0 "$rc" "codex-answer" "agy-answer"
[ "$(cat "$TMP/early-exit/agy.rc")" = 124 ];                                    check "helper's own timeout status is preserved" 0 $? ""
child_stopped "$TMP/early-child";                                               check "early exit stops a child ignoring TERM" 0 $? ""

FAKE_AGY=hang CHILD_PID_FILE="$TMP/term-child" /bin/bash "$ASK" --out "$TMP/interrupted" \
  --to agy --timeout 5 --file "$TMP/q.txt" > "$TMP/out" 2>&1 &
launcher=$!
for ((attempt=0; attempt<30; attempt++)); do
  [ -s "$TMP/term-child" ] && break
  sleep 0.1
done
kill -TERM "$launcher" 2>/dev/null
wait "$launcher";                                                               check "TERM returns signal status" 143 $? ""
child_stopped "$TMP/term-child";                                                check "TERM stops the helper's child" 0 $? ""

echo
echo "$PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]

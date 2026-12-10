# ask-models

[English](README.md) · [简体中文](README.zh-CN.md) · Deutsch

Ich nutze dieses Bash-Skript, um dieselbe Frage parallel an Codex CLI, Claude Code oder Antigravity zu schicken. Es gibt jede Antwort aus und legt eine Kopie der Frage, der Antworten und der Logs auf der Festplatte ab.

## Offline ausprobieren

Im Wurzelverzeichnis des Repositorys kann ich die Hilfe lesen und die Testsuite ausführen. Die Tests verwenden lokale Platzhalter für alle drei Tools.

```bash
./bin/ask-models --help
bash tests/run.sh
```

## Installation

Ich kann das Skript direkt aus dem Checkout starten. Um eine Kopie in meinem lokalen bin-Verzeichnis zu haben, führe ich diese Befehle im Wurzelverzeichnis des Repositorys aus.

```bash
mkdir -p "$HOME/.local/bin"
install -m 755 bin/ask-models "$HOME/.local/bin/ask-models"
"$HOME/.local/bin/ask-models" --help
```

Für eine echte Frage muss der Befehl jedes ausgewählten Tools installiert und angemeldet sein. Das Skript sucht `codex`, `claude` und `agy` in meinem PATH. Ich kann `ASK_AGY_BIN` auf den Pfad einer ausführbaren Datei setzen. Ohne diese Überschreibung und ohne `agy` im PATH versucht das Skript den Helper in der macOS-App von Gemini.

## Eine Frage stellen

Ich tippe die Frage über die Standardeingabe, leite sie per Pipe hinein oder übergebe ihren Pfad mit `--file`. Mit `--from claude` lasse ich Claude Code aus und frage die anderen beiden. Mit `--to codex,agy` wähle ich diese beiden direkt aus. Ohne eine dieser Optionen versucht das Skript alle drei. Für Claude Code kann ich `cc` verwenden und für Antigravity `gemini` oder `antigravity`.

Die Frage muss Text enthalten, der kein Leerraum ist. Ein NUL-Byte wird abgelehnt, weil Antigravity die Frage als Kommandozeilenargument erhält. Sensibles Material lasse ich aus der Frage heraus. Jede ausgewählte CLI erhält sie, und der Prompt für Antigravity erscheint außerdem in dessen lokalen Prozessargumenten.

Jede CLI wählt ihr eigenes Modell. Ich kann es mit `ASK_CODEX_MODEL`, `ASK_CLAUDE_MODEL` oder `ASK_AGY_MODEL` überschreiben. Den Effort von Claude kann ich mit `ASK_CLAUDE_EFFORT` setzen. Jedes Tool startet in einem eigenen Arbeitsverzeichnis für den jeweiligen Lauf. Das Skript fordert für Codex den Read-only-Modus an, für Claude eine leere Tool-Liste und für Antigravity den Sandbox-Modus.

Ich lasse den Helpern 600 Sekunden. Mit `--timeout` oder `ASK_MODELS_TIMEOUT` kann ich eine andere ganze Zahl von Sekunden festlegen. Bei Ablauf der Frist beendet das Skript unfertige Helper und Prozesse, die noch in deren Prozessgruppen laufen. Wenn ein Helper von selbst endet, beendet das Skript auch die übrigen Kindprozesse dieser Gruppe. Fertige Antworten bleiben erhalten.

Standardmäßig finde ich jeden Lauf in einem neuen privaten Verzeichnis unter `~/.cache/ask-models/`. Mit `--out` kann ich ein neues oder leeres Verzeichnis angeben. Das Skript gibt den Verzeichnisnamen zusammen mit den Ergebnissen aus. Exit-Code 0 bedeutet, dass mindestens ein Helper erfolgreich mit einer nicht leeren Antwort beendet wurde. Code 1 bedeutet, dass die Einrichtung fehlgeschlagen ist oder kein Helper geantwortet hat, 2 bedeutet ungültige Eingabe und 3 bedeutet, dass das Skript eine verschachtelte Befragung erkannt hat.

[Den optionalen Skill](skill/SKILL.md) nutze ich mit Hosts, die ein lokales Skills-Verzeichnis laden. Ich lege das Skript in den PATH und kopiere die Skill-Datei in ein Unterverzeichnis `ask-models` im Skills-Verzeichnis des Hosts.

Ich habe das Skript offline mit Bash 3.2 unter macOS getestet. Echte Antworten der Anbieter, die aktuellen CLI-Optionen und die Kompatibilität mit Linux liegen außerhalb dieser Prüfung.

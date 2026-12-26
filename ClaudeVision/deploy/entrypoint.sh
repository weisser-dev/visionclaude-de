#!/bin/sh
# Keep one tmux session "vc" with Claude Code + the visionclaude channel running.
# Attach:  docker exec -it visionclaude tmux attach -t vc   (detach: Ctrl-b d)
set -eu
# Model: the one picked in the app (written by the channel server), else settings.json ("sonnet").
MODEL_FILE=/home/claude/.claude/channels/visionclaude/model
CMD='while true; do m=$(cat '"$MODEL_FILE"' 2>/dev/null | tr -cd "a-z"); claude ${m:+--model "$m"} --dangerously-load-development-channels server:visionclaude --allowedTools "mcp__visionclaude__*"; echo "claude exited, restarting in 5s (Ctrl-C to stop)"; sleep 5; done'
tmux new-session -d -s vc -x 200 -y 50 "$CMD"
while tmux has-session -t vc 2>/dev/null; do sleep 10; done

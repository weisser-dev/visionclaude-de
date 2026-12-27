#!/bin/sh
# Keep one tmux session "vc" with Claude Code + the visionclaude channel running.
# Attach:  docker exec -it visionclaude tmux attach -t vc   (detach: Ctrl-b d)
set -eu
# Model: the one picked in the app (written by the channel server), else settings.json ("sonnet").
MODEL_FILE=/home/claude/.claude/channels/visionclaude/model
CMD='while true; do m=$(cat '"$MODEL_FILE"' 2>/dev/null | tr -cd "a-z"); claude ${m:+--model "$m"} --dangerously-load-development-channels server:visionclaude --allowedTools "mcp__visionclaude__*"; echo "claude exited, restarting in 5s (Ctrl-C to stop)"; sleep 5; done'
tmux new-session -d -s vc -x 200 -y 50 "$CMD"
# Claude Code asks to confirm development channels on every start. With
# VISIONCLAUDE_AUTO_CONFIRM_DEV_CHANNEL=1 this answers that one dialog, and only if it lists
# nothing but our own channel and the accept option is selected. Also covers Claude restarts.
confirm_dev_channel() {
  screen=$(tmux capture-pane -p -t vc 2>/dev/null) || return 0
  echo "$screen" | grep -q 'WARNING: Loading development channels' || return 0
  echo "$screen" | grep -qE 'Channels: server:visionclaude[[:space:]]*$' || return 0
  echo "$screen" | grep -qE '❯ 1\. I am using this for local development' || return 0
  tmux send-keys -t vc Enter
  echo "confirmed the development-channel warning for server:visionclaude"
}

while tmux has-session -t vc 2>/dev/null; do
  if [ "${VISIONCLAUDE_AUTO_CONFIRM_DEV_CHANNEL:-0}" = "1" ]; then confirm_dev_channel; fi
  sleep 5
done

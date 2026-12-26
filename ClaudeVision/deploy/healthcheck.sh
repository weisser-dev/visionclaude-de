#!/bin/sh
# Docker HEALTHCHECK: healthy only when the channel server answers. If Claude Code is still
# waiting at the "Loading development channels" warning, say so in the health log, so
# `docker ps` / dashboards show "unhealthy" with the reason.
if curl -fsS -m 3 http://127.0.0.1:18790/health >/dev/null 2>&1; then
  exit 0
fi
if tmux capture-pane -p -t vc 2>/dev/null | grep -q "Loading development channels"; then
  echo "Wartet auf Bestätigung der Development-Channel-Warnung: docker exec -it visionclaude tmux attach -t vc, Enter, Ctrl-b d"
  exit 1
fi
if tmux capture-pane -p -t vc 2>/dev/null | grep -qiE "trust this folder|/login|Select login method"; then
  echo "Wartet auf Eingabe in Claude Code (Login oder Ordnervertrauen): docker exec -it visionclaude tmux attach -t vc"
  exit 1
fi
echo "Channel-Server antwortet nicht auf :18790/health"
exit 1

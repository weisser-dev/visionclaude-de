# VisionClaude channel mode: a Claude Code session in tmux with the visionclaude
# channel MCP server (WebSocket + dashboard on :18790) attached.
FROM node:22-bookworm-slim

RUN apt-get update \
 && apt-get install -y --no-install-recommends tmux git ca-certificates curl unzip procps less \
 && rm -rf /var/lib/apt/lists/*

ENV BUN_INSTALL=/usr/local
RUN curl -fsSL https://bun.sh/install | bash \
 && npm install -g @anthropic-ai/claude-code \
 && npm cache clean --force

# node image already ships uid 1000 "node"; rename it for clarity
RUN usermod -l claude -d /home/claude -m node && groupmod -n claude node

COPY --chown=claude:claude channel /app/channel
RUN cd /app/channel && su claude -c "bun install --no-summary --frozen-lockfile || bun install --no-summary"

COPY --chown=claude:claude deploy/workspace /visionclaude
COPY deploy/entrypoint.sh /usr/local/bin/entrypoint.sh

USER claude
WORKDIR /visionclaude
ENV VISIONCLAUDE_NO_BROWSER=1 TERM=xterm-256color
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

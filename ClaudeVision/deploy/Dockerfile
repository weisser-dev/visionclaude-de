# VisionClaude channel mode: a Claude Code session in tmux with the visionclaude
# channel MCP server (WebSocket + dashboard on :18790) attached.
FROM node:22-bookworm-slim

RUN apt-get update \
 && apt-get install -y --no-install-recommends tmux git ca-certificates curl unzip procps less \
 && rm -rf /var/lib/apt/lists/*

# Pinned: a rebuild must not pull new versions (the dialog text the entrypoint matches may change).
ARG CLAUDE_CODE_VERSION=2.1.358
ARG BUN_VERSION=1.5.0
RUN npm install -g "bun@${BUN_VERSION}" "@anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}" \
 && npm cache clean --force

# node image already ships uid 1000 "node"; rename it for clarity
RUN usermod -l claude -d /home/claude -m node && groupmod -n claude node

COPY --chown=claude:claude channel /app/channel
RUN cd /app/channel && su claude -c "bun install --no-summary --frozen-lockfile || bun install --no-summary"

COPY --chown=claude:claude deploy/workspace /visionclaude
COPY deploy/entrypoint.sh /usr/local/bin/entrypoint.sh
COPY deploy/healthcheck.sh /usr/local/bin/healthcheck.sh

USER claude
WORKDIR /visionclaude
ENV VISIONCLAUDE_NO_BROWSER=1 TERM=xterm-256color
# unhealthy (with reason) while Claude Code waits for the dev-channel confirmation
HEALTHCHECK --interval=60s --timeout=10s --start-period=90s --retries=2 CMD ["/usr/local/bin/healthcheck.sh"]
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

# VisionClaude in Docker (Linux-Server, Channel-Modus)

Lässt den Channel-Server samt Claude Code dauerhaft auf einem Linux-Server laufen (z. B. einem
Docker-LXC unter Proxmox), statt auf dem Mac. Das iPhone verbindet sich über LAN oder Tailscale.

```
iPhone ──ws(s)──▶ [Caddy :443, optional] ──▶ visionclaude-Container :18790
                                              └─ tmux "vc": claude --dangerously-load-development-channels server:visionclaude
                                                 └─ bun /app/channel/server.ts (MCP-Channel + WebSocket)
```

## Einrichten

```bash
mkdir -p /opt/visionclaude && cd /opt/visionclaude
# channel/ und deploy/ aus diesem Repo hierher kopieren, dann:
cp deploy/docker-compose.visionclaude.yml .
mkdir -p data/home && chown -R 1000:1000 data && chmod 700 data/home
docker compose -f docker-compose.visionclaude.yml up -d --build
docker exec -it visionclaude tmux attach -t vc
```

Im tmux einmalig: Claude-Konto anmelden (Link im Browser öffnen, Code einfügen), dem Ordner
`/visionclaude` vertrauen und die Warnung zum Development-Channel bestätigen. Mit `Ctrl-b d` abkoppeln.

Token für die App:

```bash
docker exec visionclaude cat /home/claude/.claude/channels/visionclaude/.channel-token
```

## Neustarts

- `restart: unless-stopped` startet den Container nach Absturz oder Docker-Neustart neu;
  beendet sich Claude Code, startet das Startskript es nach 5 s neu.
- **Bei jedem Start** fragt Claude Code nach der Warnung zum Development-Channel. Bis sie bestätigt
  ist, lauscht Port 18790 nicht. Eine offizielle Einstellung dagegen gibt es nicht.
  - Automatisch: `VISIONCLAUDE_AUTO_CONFIRM_DEV_CHANNEL=1` setzen. Das Startskript drückt dann Enter,
    aber nur bei dieser Warnung, nur wenn ausschließlich `server:visionclaude` gelistet ist. Die
    Schutzabfrage entfällt damit auch für Änderungen am Channel-Code: nur eigenen, geprüften Code bauen.
  - Von Hand (Standard): `tmux attach`, Enter, `Ctrl-b d`.
- Der Docker-Healthcheck meldet den Container dann als `unhealthy` und nennt den Grund
  (sichtbar in `docker ps` und in Dashboards, die den Health-Status zeigen):
  `docker inspect visionclaude --format '{{.State.Health.Status}}: {{range .State.Health.Log}}{{.Output}}{{end}}'`

## Sprache

- Die App schickt mit jeder Nachricht `lang` (z. B. `de-DE`, einstellbar unter
  Einstellungen → Stimme & Sprache → Sprache; Standard ist die Gerätesprache).
- Der Server reicht das als `lang`-Attribut an Claude weiter und weist Claude an, in dieser
  Sprache zu antworten. Fehlt `lang`, gilt `VISIONCLAUDE_LANGUAGE` (in der Compose-Datei `de-DE`).
- Spracherkennung (Apple Speech) und Apple-Sprachausgabe laufen in der gewählten Sprache;
  ElevenLabs Flash v2.5 ist mehrsprachig.

## Modell

In der App unter Einstellungen → Claude-Modell (Sonnet, Opus, Haiku). Der Server tippt `/model <name>`
in die laufende Claude-Code-Sitzung im tmux und speichert die Wahl in
`~/.claude/channels/visionclaude/model`; das Startskript übergibt sie nach Neustarts an `claude --model`.
Ohne gespeicherte Wahl gilt `"model": "sonnet"` aus `deploy/workspace/.claude/settings.json`.

## Hostname mit TLS (optional)

Steht ein Reverse-Proxy mit Zertifikat davor, in der App **Port 443** eintragen: Dann nutzt sie
`https`/`wss` und lässt den Port in der URL weg. Beispiel für Caddy (Container im Host-Netz,
Caddy in Docker mit `extra_hosts: host.docker.internal:host-gateway`):

```caddy
vision.example.lan {
    @app path /ws /upload /message /files/* /health
    handle @app {
        reverse_proxy host.docker.internal:18790
    }
    handle {
        # Dashboard: eigene Zugangskontrolle davor setzen (Basic Auth, Forward Auth, ...)
        reverse_proxy host.docker.internal:18790
    }
}
```

`/ws`, `/upload`, `/message` und `/files/*` prüfen den Channel-Token selbst. `/token` liefert
den Token nur an Anfragen von `127.0.0.1` (echte Absenderadresse, nicht der Host-Header) und
damit nie über den Proxy.

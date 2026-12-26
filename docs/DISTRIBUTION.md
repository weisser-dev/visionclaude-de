# Idee: VisionClaude v2 im App Store und als npm-Paket

Stand: Entwurf auf dem Branch `idea/appstore-npm`, nichts davon ist veröffentlicht.

## Ziel

Heute muss jeder die iOS-App selbst mit Xcode bauen und signieren und den Channel-Server von Hand einrichten.
Künftig soll es so laufen:

1. **App aus dem App Store laden** (Preisidee 0,99 €), ohne Xcode und ohne eigenes Apple-Developer-Konto.
2. **Den Server per `npx visionclaude-v2 setup` einrichten**, auf dem eigenen Mac oder PC oder auf einem Heimserver.
3. **Verbinden:** im LAN direkt, von unterwegs über Tailscale (`npx visionclaude-v2 tailscale --apply`, TLS über
   MagicDNS).

Wichtig: Einen Rechner mit Claude Code braucht trotzdem jeder. Der App Store spart den Xcode-Build, nicht den
Server. Eine eigene VM ist aber nicht nötig, der eigene Rechner reicht. Ein zentraler Server für alle kommt nicht
in Frage: Jede Person meldet sich mit ihrem eigenen Claude-Konto an, und über den Channel kann Claude Werkzeuge
auf diesem Rechner benutzen. Das darf nicht für Fremde laufen.

## npm-Paket (Entwurf in `packages/visionclaude-cli`)

- `visionclaude-v2` mit den Befehlen `setup`, `start`, `token`, `status` und `tailscale`, ohne Abhängigkeiten
  (Node 18+).
- Beim Packen (`prepack`) wird `ClaudeVision/channel` mitgeliefert. `setup` kopiert den Server nach
  `~/.visionclaude`, führt `bun install` aus und legt einen Claude-Code-Arbeitsordner an: `.mcp.json` mit
  `VISIONCLAUDE_LANGUAGE` und `settings.json` mit Modell und Freigaben.
- Die Rückfrage „Loading development channels“ muss der Nutzer bei jedem Start selbst bestätigen. Das bleibt
  so; ohne Rückfrage geht es erst, wenn der Channel über `--channels` als freigegebenes Plugin läuft.
- Offen:
  - Veröffentlichen mit `npm publish` braucht ein npm-Konto.
  - Optional: das Paket auch als Claude-Code-Plugin anbieten (`.claude-plugin/` liegt im Channel bereits).
  - Ein Dienst, der den Server im Hintergrund startet: launchd auf dem Mac, systemd unter Linux, siehe
    die Idee mit tmux und LaunchAgent im Fork LuisCardoso14.
  - Windows testen.

## App Store

### Was dafür nötig ist

- **Apple Developer Program** (99 $/Jahr) und für eine kostenpflichtige App den Vertrag „Paid Apps“ samt
  Steuer- und Bankdaten. Im Small Business Program behält Apple 15 % ein; bei 0,99 € bleiben nach Steuern
  etwa 0,70 €.
- **Eigene Bundle-ID** (heute `dev.weisser.visionclaude`), Datenschutzangaben (Kamera, Mikrofon,
  Spracherkennung, lokales Netzwerk), Datenschutzerklärung als URL.
- **App Review:** Die App funktioniert nur mit einem eigenen Server. Apple braucht dafür einen Testzugang:
  einen öffentlich erreichbaren Demo-Server mit Token und eine kurze Anleitung in den Review Notes. Sinnvoll ist
  außerdem ein Demo-Modus ohne Server, damit die App beim ersten Start nicht leer ist.

### Risiken, vorher klären

1. **Name und Marke:** „Claude“ ist eine Marke von Anthropic. Ein App-Name mit „Claude“ kann im Review
   abgelehnt werden (Guideline 5.2.1, geistiges Eigentum) oder Ärger mit Anthropic geben. Sicherer ist ein
   eigener Name, etwa „Vision Channel“ oder „Lens Link“, mit der Beschreibung „works with Claude Code“. Die
   Markenrichtlinien von Anthropic vor dem Einreichen lesen.
2. **Meta Wearables Device Access Toolkit:** Im Entwicklermodus geht es ohne App-ID. Für eine öffentliche
   App braucht man eine registrierte App im Meta Wearables Developer Center (Meta App ID und Client Token,
   über `META_APP_ID`/`CLIENT_TOKEN` in den Build-Settings). Ob Meta die Veröffentlichung im App Store
   schon erlaubt oder freigeben muss, ist zu prüfen: Das Toolkit war lange eine Developer Preview.
3. **Abhängigkeit von Claude Code Channels:** Channels sind eine Research Preview. Ändert Anthropic das
   Protokoll oder die Rückfrage, müssen App und Server nachziehen. Eine kostenpflichtige App verspricht mehr
   Stabilität, als eine Preview garantiert.
4. **Fremde Beiträge:** Der Code stammt von vielen Autoren (MIT). Für den Verkauf ist das erlaubt; die
   Lizenzhinweise gehören in die App, etwa in einen Bereich „Über“.

### Alternative ohne Review-Risiko

- **TestFlight (öffentlicher Link):** bis zu 10.000 Tester, kostenlos, ohne Xcode für die Nutzer. Builds laufen
  aber nach 90 Tagen ab.
- **Unsigned IPA per GitHub Actions** zum Sideloaden (AltStore, Sideloadly). Viele Forks machen das bereits.

## Vorschlag für die Reihenfolge

1. npm-Paket fertigstellen und mit `npx` auf Mac, Linux und Windows testen.
2. CI: iOS-Build und `bun build` bei jedem Push (Workflow aus einem Fork übernehmen).
3. TestFlight-Beta mit eigenem App-Namen.
4. Erst danach App Store (kostenpflichtig oder kostenlos mit freiwilligem Trinkgeld per In-App-Kauf).

# Changelog

## [1.4.0] - 2026-12-27

### Added
- iOS: the app says why it cannot connect (missing or rejected token, wrong address, server down, not in the network)
  on the main screen and in Settings.
- iOS: "Connecting …" while it tries; tap the button again to cancel.
- CI builds the iOS app.

### Changed
- iOS: Settings stays open after Connect until the connection stands.
- iOS: "Test Connection" also checks the channel token.
- iOS: no more silent retries when only a new setting can help.

## [1.3.0] - 2026-12-27

### Added
- Docker: `VISIONCLAUDE_AUTO_CONFIRM_DEV_CHANNEL=1` answers the development-channel warning on start (off by default).

### Changed
- Docker: Claude Code and Bun are installed in pinned versions.
- Clone commands and project links point to this repository.

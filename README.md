# Omarch Panic

Omarch Panic is an unofficial, English-language Omarchy Quattro arcade game celebrating the Omacom Foundation's [$10M funding milestone](https://omarchy.org/news/2026/08/omacom-foundation-funding-hits-10m/). Across ten patron-themed rounds, draw territory, capture minor enemies and items inside completed enclosures, and claim at least 80% of the board to advance.

The game uses original generated portrait art presented as respectful, stylized likenesses. It has no affiliation with or endorsement by Omarchy, Omacom, the people depicted, or their organizations.

![Omarch Panic gameplay](preview.webp)

## Requirements

- Omarchy Quattro with shell plugin support.
- No extra runtime packages, services, accounts, or network access are required.

## Install and launch

Install:

```bash
omarchy plugin add https://github.com/mrai125kr/omarch-panic.git --enable
```

Launch by clicking `OP` in the Omarchy bar, or summon the overlay directly over IPC:

```bash
omarchy-shell shell summon io.github.mrai.omarch-panic '{}'
```

The game opens as a resizable 1200×750 window by default and preserves its centered 16:10 playfield when resized.

## Controls

Arrows move; hold Space and move to claim; release Space to retract; press Space during retraction to stop and resume; Escape pauses.

- Arrows move.
- Hold Space and move to claim territory.
- Release Space to retract the active trail at 1.5× speed.
- Press Space during retraction to stop and resume drawing.
- Keep holding Space through a completed enclosure to chain the next claim without another press; change only the arrow direction to recover when a claimed edge blocks the route.
- Escape pauses and resumes play; on other screens it closes the current surface.

Closing a trail preserves the unclaimed area containing the boss and claims every other enclosed area. Minors caught in newly claimed territory disappear, while captured `+10`, `SLOW`, `FREEZE`, and `SPEED` items add time or temporarily alter movement. Claim at least 80% of the interior to clear the round.

Each round features a diagonally moving boss, minor enemies, and boss-fired projectile patterns. Contact with the boss or a minor, or a projectile striking the player or active trail, costs one life. DHH's portrait marks the logical player position without covering the trail.

## Update and remove

Update:

```bash
omarchy plugin update io.github.mrai.omarch-panic
```

Remove:

```bash
omarchy plugin remove io.github.mrai.omarch-panic
```

## Development and verification

Validate the plugin contract:

```bash
omarchy plugin validate .
```

Run the QML test suite and linter on Omarchy:

```bash
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  /usr/lib/qt6/bin/qmltestrunner -input tests -import . -o -,txt
/usr/lib/qt6/bin/qmllint -I /usr/share/omarchy/shell \
  BarWidget.qml OmarchPanic.qml src/*.qml
```

## Privacy and security

Omarch Panic runs completely offline after installation. Like all Omarchy shell plugins, its QML executes inside the unsandboxed `omarchy-shell` process, so install it only after reviewing and trusting the source.

At runtime the plugin performs no process execution, network access, privilege elevation, telemetry, or user-file operations. It does not persist campaign progress. Portraits and audio are bundled locally, and missing assets never trigger a download.

The presentation follows the active Omarchy theme's background, accent, foreground, and urgent roles. Readable dark-purple Omarchy colors are used only as fallbacks when an active role is unavailable or lacks sufficient contrast.

## License

Source code and original project assets are available under the [MIT License](LICENSE).

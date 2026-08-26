# Omarch Panic

Omarch Panic is an unofficial, English-language Omarchy Quattro arcade game celebrating the Omacom Foundation's [$10M funding milestone](https://omarchy.org/news/2026/08/omacom-foundation-funding-hits-10m/). Across ten patron-themed rounds, draw territory, capture enemies inside completed enclosures, and claim at least 95% of the board to advance.

The game uses original generated portrait art presented as respectful, stylized likenesses. It has no affiliation with or endorsement by Omarchy, Omacom, the people depicted, or their organizations.

![Omarch Panic gameplay](preview.webp)

## Install and launch

Install:

```bash
omarchy plugin add https://github.com/mrai/omarch-panic.git --enable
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
- Keep holding Space through a completed enclosure to chain the next claim without another press.
- Escape pauses and resumes play; on other screens it closes the current surface.

Closing a trail claims every enclosed region except the largest remaining unclaimed region. Primary enemies caught in newly claimed territory are captured. Claim at least 95% of the interior to clear the round. Touching a primary enemy, an active trail struck by a primary enemy, or a boundary spark costs one life.

## Update and remove

Update:

```bash
omarchy plugin update io.github.mrai.omarch-panic
```

Remove:

```bash
omarchy plugin remove io.github.mrai.omarch-panic
```

## Privacy and security

Omarch Panic runs completely offline after installation. Like all Omarchy shell plugins, its QML executes inside the unsandboxed `omarchy-shell` process, so install it only after reviewing and trusting the source.

At runtime the plugin performs no process execution, network access, privilege elevation, telemetry, or user-file operations. It does not persist campaign progress. Portraits and audio are bundled locally, and missing assets never trigger a download.

The presentation follows the active Omarchy theme's background, accent, foreground, and urgent roles. Readable dark-purple Omarchy colors are used only as fallbacks when an active role is unavailable or lacks sufficient contrast.

## License

Source code and original project assets are available under the [MIT License](LICENSE).

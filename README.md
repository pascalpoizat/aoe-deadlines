# AoE Deadlines

A macOS widget for the **Notification Center** (the panel that opens when you swipe left
from the right edge of the trackpad) showing the time left before your
**Anywhere on Earth** (AoE, UTC−12) deadlines, along with the matching time in your own time zone.

- 3 sizes: small (3 deadlines), medium (3), large (7)
- Colors: orange under 7 days, red under 24 hours
- Past deadlines disappear automatically
- macOS 14 (Sonoma) or later, Apple Silicon and Intel

Download page: https://pascalpoizat.github.io/aoe-deadlines/

## Installation

### Option 1: download the app

1. Download [`AoE-Deadlines.zip`](https://github.com/pascalpoizat/aoe-deadlines/releases/latest/download/AoE-Deadlines.zip)
   (latest [release](https://github.com/pascalpoizat/aoe-deadlines/releases)).
2. Unzip it and move **AoE Deadlines.app** to your **Applications** folder.
3. The app is not signed by an identified Apple developer, so macOS blocks it on first
   launch. **Right-click → Open**, or go to
   **System Settings → Privacy & Security → Open Anyway**.
   Alternatively, in Terminal:
   ```sh
   xattr -dr com.apple.quarantine "/Applications/AoE Deadlines.app"
   ```

### Option 2: build from source

Only Apple's Command Line Tools are needed (no Xcode):

```sh
xcode-select --install          # once
git clone https://github.com/pascalpoizat/aoe-deadlines.git
cd aoe-deadlines
./build.sh --install            # builds, installs and launches the app
```

## Usage

1. In the **AoE Deadlines** app, add your deadlines: name, date as announced (AoE),
   time (23:59 by default). Use the pencil to change a deadline (e.g. when it is
   extended), the trash to delete it. Upcoming deadlines are listed soonest first, then
   past ones most recent first; **Delete all past** clears the latter. You can then close
   the window, which quits the app.
2. Swipe left from the right edge of the trackpad → **Edit Widgets** → search for
   "AoE" → pick a size.

The widget works without the app running; the app is only used to manage the list.
Deadlines are stored in `~/Library/Application Support/AoEDeadlines/deadlines.json`.

## Development

| File | Role |
|---|---|
| `Shared/Deadline.swift` | model, AoE computation, JSON storage |
| `Widget/AoEWidget.swift` | the widget (WidgetKit) |
| `App/AoEApp.swift` | the companion app to manage deadlines (SwiftUI) |
| `build.sh` | build without Xcode (`--install`, `--zip`) |

`./build.sh --install` replaces the copy in `/Applications` if there is one (e.g. installed
from the release zip), otherwise installs in `~/Applications`, so there is always a single copy.

To publish a version: `git tag v1.1 && git push origin v1.1`. The GitHub Actions workflow
builds the universal app and attaches it to a new release.

## How this project was made

This project was developed with [Claude Code](https://claude.com/claude-code)
(Anthropic, model Claude Opus 5.5) through conversational prompting. The author described
the goal and successive changes in natural language; Claude wrote the code, the build
script, the release workflow, the download page and this README. The author reviewed,
tested the app on their own Mac and made the design and release decisions.

All the code in this repository was written with Claude, including the commits of
v1.0 and v1.1, which do not carry the trailer. Later commits carry a
`Co-Authored-By: Claude …` trailer.

## License

MIT

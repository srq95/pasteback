<p align="center"><img src="docs/assets/icon.png" width="128" alt="PasteBack icon"></p>

# PasteBack

A clipboard history for macOS that works like Windows' **Win+V**. Press
**Ctrl+Cmd+V** to open a list of recent copies at the mouse cursor, then pick
one to paste it into the app you're using.

**[Website](https://srq95.github.io/pasteback/)** ·
**[Download](https://github.com/srq95/pasteback/releases/latest/download/PasteBack.dmg)**

<p align="center"><img src="docs/screenshots/preview.jpg" alt="The PasteBack panel with a preview of a copied image beside it"></p>

> **Status:** v0.3.1. PasteBack updates itself (since v0.2.0).

## Features

- **Ctrl+Cmd+V** opens your recent copies right where you are: text (with
  formatting), images and files from Finder
- **↩** pastes into the app you're using, **⇧↩** pastes as plain text,
  **⌘1–⌘9** paste instantly
- **⌘P** pins an item: pinned items stay at the top and survive Clear History
- The panel opens at your typing cursor, with an arrow pointing at it, or at
  the mouse in apps that don't share the cursor's position (Settings > General)
- **⌫** deletes an item (**⌘⌫** while searching); deleted text is also erased from disk
- Shows which app each copy came from
- Liquid Glass look on macOS 26 and later, or a calmer Classic look
- Pause saving from the menu bar, for example while handling passwords
- Skips passwords that password managers mark as concealed; history stays
  on your Mac and out of backups
- Skips copies made in private browsing windows (Safari, Chrome and Firefox;
  Safari and Chrome need macOS 26 or later; can be turned off)
- Type to search; ⌘Y previews an item in full
- Exclude apps (password managers are suggested), and forget history
  automatically on shutdown, on quit, or after a day, week or month
- Light: under 30 MB of memory and no CPU while idle

## Screenshots

| Search | Menu bar | Light mode |
|---|---|---|
| ![Searching the clipboard](docs/screenshots/search.jpg) | ![The menu bar dropdown](docs/screenshots/menu.jpg) | ![The panel in light mode](docs/screenshots/panel-light.jpg) |

| Privacy settings | Shortcut settings |
|---|---|
| ![Privacy settings](docs/screenshots/settings-privacy.jpg) | ![Shortcut settings](docs/screenshots/settings-shortcuts.jpg) |

Screenshots are made with `scripts/screenshots.sh` using sample data.

## Install

1. Download **[PasteBack.dmg](https://github.com/srq95/pasteback/releases/latest/download/PasteBack.dmg)**
   (always the latest version).
2. Open it and drag **PasteBack** into **Applications**.
3. Open PasteBack. Because it's free and not notarized by Apple (that needs
   a paid developer account), macOS blocks it the first time:
   - Open **System Settings → Privacy & Security**, scroll down, and click
     **Open Anyway** next to the message about PasteBack.
   - Or skip the warning with one command in Terminal:
     ```sh
     xattr -dr com.apple.quarantine /Applications/PasteBack.app
     ```
4. When you first paste, allow **Accessibility** access so PasteBack can
   press ⌘V for you. You only need to do this once; it stays after updates.

Press **⌃⌘V** to open your clipboard history.

**Or with [Homebrew](https://brew.sh):**

```sh
brew trust srq95/tap          # once: Homebrew asks before using a personal tap
brew install --cask srq95/tap/pasteback
```

## Requirements

- macOS 14 or later
- To build: Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen)
  (`brew install xcodegen`)

## Building

```sh
brew install xcodegen
cp Config/Local.xcconfig.example Config/Local.xcconfig   # then set your team ID
xcodegen generate
open PasteBack.xcodeproj                                 # or build from the terminal:
xcodebuild -scheme PasteBack -destination 'platform=macOS' -derivedDataPath build.noindex test
scripts/make-dmg.sh                                      # builds dist/PasteBack-<version>.dmg
```

The Xcode project is generated from `project.yml` and isn't committed.
Signing with your own "Apple Development" certificate (free with an Apple ID)
keeps macOS permissions working across rebuilds.

## Permissions

PasteBack asks for **Accessibility** access, which it needs to paste into other
apps. You may also need to allow it under **Privacy & Security → Paste from
Other Apps** so it can read the clipboard in the background. History stays on
your Mac and is never sent anywhere.

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)

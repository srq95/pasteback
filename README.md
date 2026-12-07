# PasteBack

A clipboard history for macOS that works like Windows' **Win+V**. Press
**Ctrl+Cmd+V** to open a list of recent copies at the mouse cursor, then pick
one to paste it into the app you're using.

> **Status:** working. Steps 1–5 and part A of [the plan](docs/plan.md) are done.

## Features

- **Ctrl+Cmd+V** opens your recent copies at the mouse pointer: text (with
  formatting), images and files from Finder
- **↩** pastes into the app you're using, **⇧↩** pastes as plain text,
  **⌘1–⌘9** paste instantly
- **⌘P** pins an item: pinned items stay at the top and survive Clear History
- **⌘⌫** deletes an item; deleted text is also erased from disk
- Shows which app each copy came from
- Liquid Glass look on macOS 26 and later, or a calmer Classic look
- Pause recording from the menu bar, for example while handling passwords
- Skips passwords that password managers mark as concealed; history stays
  on your Mac and out of backups
- Type to search; ⌘Y previews an item in full
- Exclude apps (password managers are suggested), and forget history
  automatically on shutdown, on quit, or after a day, week or month
- Light: under 30 MB of memory and no CPU while idle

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

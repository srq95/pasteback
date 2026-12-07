# PasteBack

A clipboard history for macOS that works like Windows' **Win+V**. Press
**Ctrl+Cmd+V** to open a list of recent copies at the mouse cursor, then pick
one to paste it into the app you're using.

> **Status:** early development (step 4 of 6: pastes from the Ctrl+Cmd+V panel). See [docs/plan.md](docs/plan.md).

## Planned features

- Keeps the last 25 copies (configurable): text, images and files
- Panel at the mouse cursor; arrow keys and Enter, or a click, to paste
- Pin, delete, clear all; Shift+Enter pastes as plain text
- Skips passwords that password managers mark as concealed
- Lives in the menu bar, with no Dock icon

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
xcodebuild -scheme PasteBack -destination 'platform=macOS' -derivedDataPath build test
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

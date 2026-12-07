# PasteBack: notes for working on this repo

A Win+V-style clipboard history for macOS (menu bar app, Swift 6 / SwiftUI +
AppKit, macOS 14+). Plan and decisions: `docs/plan.md`. Users read `README.md`.

## Where things are

- `PasteBack/`: the app. `ClipboardWatcher` (polls the pasteboard, skips
  concealed/excluded copies), `HistoryStore` (SwiftData, images as PNG files,
  secure wipe on delete), `Panel/` (the ⌃⌘V panel, search, preview),
  `MenuBarView`, `SettingsView` (custom equal-width tabs), `ShortcutRecorder`,
  `Forget.swift` (auto-forget on quit / shutdown / age), `MenuBarIcon` (drawn
  in code), `Paster` (sends ⌘V; needs Accessibility), `SettingsWindow`
  (Settings window, freed when closed; relaunching opens it),
  `MemoryRelief`. "Save memory when idle" frees the panel 5 minutes after
  last use (`defaults write io.github.srq95.pasteback idleReleaseSeconds`
  shortens that for testing).
- `PasteBackTests/`: Swift Testing. Write a failing test first, then the fix.
  `ScreenshotTests` only runs through `scripts/screenshots.sh`.
- `docs/`: GitHub Pages site (`index.html`, `site.css`, `site.js`),
  `screenshots/`, `plan.md`. Live at https://srq95.github.io/pasteback/.
- `scripts/`: `make-dmg.sh` (release DMG), `make-icon.swift` (app icon),
  `screenshots.sh`.

## Build, test, run

```sh
xcodegen generate                      # project.yml → PasteBack.xcodeproj (not committed)
xcodebuild -project PasteBack.xcodeproj -scheme PasteBack -destination 'platform=macOS' \
  -derivedDataPath build.noindex test  # build.noindex: Spotlight skips it, so test
                                       # builds don't show up in Launchpad
```

To try a change, build Release and install it to `/Applications/PasteBack.app`
(quit the running copy first). Signing uses `Config/Local.xcconfig`
(untracked; holds the developer's team ID).

## Releasing

1. Bump `MARKETING_VERSION` (and `CURRENT_PROJECT_VERSION`) in `project.yml`.
2. `scripts/make-dmg.sh` → `dist/PasteBack-X.Y.Z.dmg` and `dist/PasteBack.dmg`,
   universal, signed with the self-made "PasteBack Release" certificate from
   the login keychain (keeps the developer's email out of the signature and
   keeps users' Accessibility permission across updates). Not notarized.
3. Merge the version bump through a PR, then
   `gh release create vX.Y.Z dist/PasteBack-X.Y.Z.dmg dist/PasteBack.dmg`.
   The website and README link to `releases/latest/download/PasteBack.dmg`,
   so they need no edits.
4. Update `Casks/pasteback.rb` (version, sha256) in
   https://github.com/srq95/homebrew-tap, also through a PR.

## Conventions

- Commits carry only the author's details: no AI co-author trailers.
- `main` is protected: no direct pushes. Work on a branch, push it once the
  batch is done, open a pull request; the owner merges. There's no CI.
- UI text: plain, user-facing words ("save copies", not "record").
- Never put real clipboard contents, the desktop, or personal data in
  screenshots or logs.

## Next

Sparkle automatic updates (plan step C3).

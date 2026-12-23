# PasteBack: notes for working on this repo

A Win+V-style clipboard history for macOS (menu bar app, Swift 6 / SwiftUI +
AppKit, macOS 14+). Plan and decisions: `docs/plan.md`. Users read `README.md`.

## Where things are

- `PasteBack/`: the app. `ClipboardWatcher` (polls the pasteboard, skips
  concealed/excluded copies), `HistoryStore` (SwiftData, images as PNG files,
  secure wipe on delete), `Panel/` (the ⌃⌘V panel, search, preview),
  `MenuBarView`, `SettingsView` (tab bar and window
  fitting), `SettingsTabs`, `SettingsRow` (the shared rows and their rules: use
  these for every new setting), `ShortcutRecorder`,
  `Forget.swift` (auto-forget on quit / shutdown / age), `MenuBarIcon` (drawn
  in code), `Paster` (sends ⌘V; needs Accessibility), `CaretLocator` (typing cursor
  position through Accessibility; positions only, 0.12 s limit, falls back to
  the text field, then the mouse), `SettingsWindow`
  (Settings window, freed when closed; relaunching opens it),
  `MemoryRelief`, `Updates` (Sparkle; feed override `updateFeedURL` for
  testing). "Save memory when idle" frees the panel 5 minutes after
  last use (`defaults write io.github.srq95.pasteback idleReleaseSeconds`
  shortens that for testing).
- `PasteBackTests/`: Swift Testing. Write a failing test first, then the fix.
  `ScreenshotTests` only runs through `scripts/screenshots.sh`.
- `docs/`: GitHub Pages site (`index.html`, `site.css`, `site.js`),
  `screenshots/`, `plan.md`. Live at https://srq95.github.io/pasteback/.
- `scripts/`: `make-dmg.sh` (release DMG), `make-icon.swift` (app icon),
  `screenshots.sh`, `stats.sh` (download and update-check counts, with the change since the
  last run; snapshots in `stats/`, not in git).

## Build, test, run

```sh
xcodegen generate                      # project.yml → PasteBack.xcodeproj (not committed)
xcodebuild -project PasteBack.xcodeproj -scheme PasteBack -destination 'platform=macOS' \
  -parallel-testing-enabled NO \
  -derivedDataPath build.noindex test  # build.noindex: Spotlight skips it, so test
                                       # builds don't show up in Launchpad
```

Test (Debug) builds are a separate app, "PasteBack Dev"
(`io.github.srq95.pasteback.dev`), with their own history and settings, so
macOS never starts one in place of the installed app.

Keep parallel testing off: tests that open panels take keyboard focus from
each other, and the history panel closes when it loses focus.

To try a change, build Release and install it to `/Applications/PasteBack.app`
(quit the running copy first). Signing uses `Config/Local.xcconfig`
(untracked; holds the developer's team ID).

## Releasing

1. Bump `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml`.
   The build number must go up every release: Sparkle compares it.
2. `scripts/make-dmg.sh` → `dist/PasteBack-X.Y.Z.dmg`, `dist/PasteBack.dmg`
   and `dist/appcast.xml`. Universal, every part signed with the self-made
   "PasteBack Release" certificate (no email in the signature; users keep
   their Accessibility permission across updates). Not notarized, so the app
   carries `disable-library-validation`, or it couldn't load Sparkle (a known
   trade-off, see `docs/plan.md`; remove it once signed with a team ID). The
   update is signed with the Sparkle key in the login keychain (account
   "pasteback"); losing it means no more automatic updates for existing users.
3. Merge the version bump through a PR, then
   `gh release create vX.Y.Z dist/PasteBack-X.Y.Z.dmg dist/PasteBack.dmg dist/appcast.xml`.
   Apps fetch `releases/latest/download/appcast.xml` once a day.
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

## Testing an update

`VERSION=0.2.1 BUILD=3 DOWNLOAD_BASE=http://127.0.0.1:8766 scripts/make-dmg.sh`,
serve `dist/` on that port, `defaults write io.github.srq95.pasteback
updateFeedURL http://127.0.0.1:8766/appcast.xml`, then Check for Updates.
Afterwards delete that setting and reinstall the real version.

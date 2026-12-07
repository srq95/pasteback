#!/bin/zsh
# Takes the README and website screenshots into docs/screenshots.
# Needs Screen Recording permission for this terminal (System Settings >
# Privacy & Security > Screen & System Audio Recording). Uses sample data on a
# drawn backdrop: your clipboard and desktop never appear.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$PWD/docs/screenshots"
mkdir -p "$OUT"
rm -f "$OUT"/*.request(N)

# The test lays out each shot and writes NAME.request with the area to
# capture; this loop captures it (the test process itself isn't allowed to).
(
  while true; do
    for request in "$OUT"/*.request(N); do
      name=${request:t:r}
      screencapture -x -t png -R "$(cat "$request")" "$OUT/$name.png"
      rm -f "$request"
    done
    sleep 0.1
  done
) &
CAPTURER=$!
trap 'kill $CAPTURER 2>/dev/null' EXIT

TEST_RUNNER_PASTEBACK_SCREENSHOTS="$OUT" xcodebuild test -project PasteBack.xcodeproj -scheme PasteBack \
  -destination 'platform=macOS' -derivedDataPath build.noindex \
  -only-testing:PasteBackTests/ScreenshotTests -quiet
# JPEG at high quality: a fraction of the size, which matters on the website.
for png in "$OUT"/*.png(N); do
  sips -s format jpeg -s formatOptions 82 "$png" --out "${png:r}.jpg" >/dev/null && rm "$png"
done
echo "Screenshots in $OUT:"
ls "$OUT"

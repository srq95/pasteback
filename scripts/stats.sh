#!/bin/zsh
# How many people download and use PasteBack, from GitHub's counts.
#
# GitHub only keeps running totals, so each run saves a snapshot to
# stats/downloads.csv (not in git) and shows the change since the last run
# and since the last run on an earlier day. Counts can't say who: GitHub
# doesn't record that, and Homebrew reports nothing for personal taps.
#
#   Installer downloads  the website button, Homebrew installs and manual
#                        downloads (all fetch the same DMG)
#   Update checks        every installed PasteBack 0.2.0 or later fetches the
#                        update feed once a day: about one check per active
#                        user per day
#
# Usage: scripts/stats.sh
set -euo pipefail
cd "$(dirname "$0")/.."
REPO=srq95/pasteback
FILE=stats/downloads.csv
mkdir -p stats
[[ -f $FILE ]] || echo "time,installers,update_checks" > $FILE

totals=$(gh api "repos/$REPO/releases" --paginate --jq '.[].assets[] | "\(.name) \(.download_count)"')
installers=$(print -r -- "$totals" | awk '$1 ~ /\.dmg$/ {s += $2} END {print s + 0}')
checks=$(print -r -- "$totals" | awk '$1 == "appcast.xml" {s += $2} END {print s + 0}')
now=$(date "+%Y-%m-%d %H:%M")
today=${now% *}

change() { (( $1 > 0 )) && print -n "+$1" || print -n "$1"; }
compare() { # label, previous line of the CSV
  local when=${2%%,*} rest=${2#*,}
  print "  since $1 ($when): installers $(change $(( installers - ${rest%%,*} ))), update checks $(change $(( checks - ${rest#*,} )))"
}

last=$(tail -n +2 $FILE | tail -1)
before_today=$(tail -n +2 $FILE | awk -F, -v d="$today" 'substr($1, 1, 10) < d' | tail -1)
print "$now,$installers,$checks" >> $FILE

print "PasteBack, $now"
print "  installer downloads: $installers in total"
print "  update checks:       $checks in total"
if [[ -n $last ]]; then compare "the last run" "$last"; fi
if [[ -n $before_today && $before_today != "$last" ]]; then compare "the previous day" "$before_today"; fi
[[ -n $last ]] || print "  first run: from the next run on, this shows what changed"

print "Visits per day (GitHub shows them about two days late):"
gh api "repos/$REPO/traffic/views" --jq '.views[-5:][] | "  \(.timestamp[:10])  project page \(.count) views, \(.uniques) unique"'

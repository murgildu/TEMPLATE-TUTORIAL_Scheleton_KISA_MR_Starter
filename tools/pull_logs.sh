#!/usr/bin/env bash
# Copies the app's log files from a connected Quest into ./logs_from_headset/
# and lists the sessions they hold. Also copies the record of saved anchors.
#
# The app writes them to user://logs/ (see Project Settings > Debug > File
# Logging). On Android that folder is private to the app, so this uses
# `run-as`, which only works for debug builds.
#
# mr_starter.log is always the latest session. When the app starts again the
# engine renames that file to mr_starter<date>T<time>.log, so the time in a
# file name is when the session was put aside, not when it began.
#
# Usage: tools/pull_logs.sh
set -euo pipefail

PACKAGE="eus.ehu.murgildu.mrstarter"
LATEST="mr_starter.log"
OUT_DIR="$(cd "$(dirname "$0")/.." && pwd)/logs_from_headset"

mkdir -p "$OUT_DIR"

files=$(adb shell run-as "$PACKAGE" find . -name '*.log' | tr -d '\r')
if [ -z "$files" ]; then
	echo "No log files found. Has the app been started on this headset?"
	exit 1
fi

for file in $files; do
	adb exec-out run-as "$PACKAGE" cat "$file" > "$OUT_DIR/$(basename "$file")"
done

# The app's record of saved anchors, if it has written one.
if adb shell run-as "$PACKAGE" ls files/anchors.json > /dev/null 2>&1; then
	adb exec-out run-as "$PACKAGE" cat files/anchors.json > "$OUT_DIR/anchors.json"
	echo "Copied the anchor record to $OUT_DIR/anchors.json"
	echo
fi

# Prints when the session in a log file began, read from its "started" entry.
session_start() {
	local entry day
	entry=$(grep -m1 '\[app\] .* started' "$1" || true)
	day=$(printf '%s' "$entry" | grep -o '"date":"[0-9-]*"' | cut -d'"' -f4 || true)
	printf '%-10s %s' "$day" "${entry:0:8}"
}

echo "Sessions in $OUT_DIR, oldest first:"
echo
printf '  %-19s  %s\n' "Began" "File"
for path in "$OUT_DIR"/mr_starter?*.log "$OUT_DIR/$LATEST"; do
	[ -f "$path" ] || continue
	name=$(basename "$path")
	note=""
	[ "$name" = "$LATEST" ] && note="   <- latest session"
	printf '  %-19s  %s%s\n' "$(session_start "$path")" "$name" "$note"
done
echo
echo "To see what happened without the button stream:"
echo "  grep -v ' DEBUG ' \"$OUT_DIR/$LATEST\""

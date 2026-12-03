#!/usr/bin/env bash
# Copies the app's log files from a connected Quest into ./logs_from_headset/.
#
# The app writes them to user://logs/ (see Project Settings > Debug > File
# Logging). On Android that folder is private to the app, so this uses
# `run-as`, which only works for debug builds.
#
# Usage: tools/pull_logs.sh
set -euo pipefail

PACKAGE="eus.ehu.murgildu.mrstarter"
OUT_DIR="$(cd "$(dirname "$0")/.." && pwd)/logs_from_headset"

mkdir -p "$OUT_DIR"

files=$(adb shell run-as "$PACKAGE" find . -name '*.log' | tr -d '\r')
if [ -z "$files" ]; then
	echo "No log files found. Has the app been started on this headset?"
	exit 1
fi

for file in $files; do
	adb exec-out run-as "$PACKAGE" cat "$file" > "$OUT_DIR/$(basename "$file")"
	echo "Copied $(basename "$file")"
done

echo "Logs are in $OUT_DIR"

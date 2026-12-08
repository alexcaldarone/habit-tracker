#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app_dir="${1:-$PWD/dist}/Propositi.app"
swift build -c release
binary_dir="$(swift build -c release --show-bin-path)"
mkdir -p "$app_dir/Contents/MacOS" "$app_dir/Contents/Resources"
install -m 755 "$binary_dir/Propositi" "$app_dir/Contents/MacOS/Propositi"
install -m 644 Resources/Info.plist "$app_dir/Contents/Info.plist"
if [[ -e .git ]]; then
    plutil -insert PropositiGitCommit -string "$(git rev-parse HEAD)" "$app_dir/Contents/Info.plist"
fi
install -m 644 Resources/AppIcon.icns "$app_dir/Contents/Resources/AppIcon.icns"
codesign --force --sign - --identifier com.alexcaldarone.Propositi "$app_dir"
codesign --verify --strict "$app_dir"
printf '%s\n' "$app_dir"

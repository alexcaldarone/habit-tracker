#!/bin/bash
set -euo pipefail

if (( $# > 1 )); then
    echo "Usage: $0 [applications-directory]" >&2
    exit 2
fi
applications_dir=$(cd "${1:-/Applications}" && pwd -P)
cd "$(dirname "$0")/.."
origin=$(git remote get-url origin)
source_dir=$(mktemp -d "${TMPDIR:-/tmp}/propositi-source.XXXXXXXX")
trap 'rm -rf "$source_dir"' EXIT
stage=$(mktemp -d "$applications_dir/.propositi-update.XXXXXXXX")
trap 'rm -rf "$source_dir" "$stage"' EXIT

git clone --quiet --depth 1 --single-branch --branch main -- "$origin" "$source_dir"
revision=$(git -C "$source_dir" rev-parse --short HEAD)
printf 'Building main at %s...\n' "$revision"
"$source_dir/Scripts/build-app.sh" "$stage"

installed="$applications_dir/Propositi.app"
swift Scripts/install-built-app.swift "$stage/Propositi.app" "$installed"
echo "Installed main at $revision in $installed"
open "$installed"

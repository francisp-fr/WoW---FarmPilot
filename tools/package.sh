#!/bin/sh
# Archive installable : contient directement le dossier de l'add-on.
set -eu
cd "$(dirname "$0")/.."
version=$(sed -n 's/^## Version: //p' FarmPilotProbe/FarmPilotProbe.toc)
mkdir -p dist
archive="dist/FarmPilotProbe-$version.zip"
rm -f "$archive"
zip -qrX "$archive" FarmPilotProbe -x '*.DS_Store'
echo "$archive"

#!/bin/bash
# Build the playable zip (open the unzipped folder in Godot 4.7). Output: dist/ASCENDANT_build.zip
cd "$(dirname "$0")/../.."
mkdir -p ascendant/dist; rm -f ascendant/dist/ASCENDANT_build.zip
zip -rq ascendant/dist/ASCENDANT_build.zip ascendant -x "ascendant/.godot/*" "ascendant/captures/*" "ascendant/tmp/*" "ascendant/dist/*" "ascendant/docs/wip/*"
ls -la ascendant/dist/ASCENDANT_build.zip

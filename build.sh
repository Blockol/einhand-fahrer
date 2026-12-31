#!/bin/sh
# Baut die Browserversion nach docs/ (GitHub Pages). GODOT zeigt auf die Godot-4.7-Programmdatei.
set -e
cd "$(dirname "$0")"
mkdir -p docs && touch docs/.gdignore docs/.nojekyll
"${GODOT:-godot}" --headless --audio-driver Dummy --path . --import
"${GODOT:-godot}" --headless --audio-driver Dummy --path . -s tools/bake.gd
"${GODOT:-godot}" --headless --audio-driver Dummy --path . --import
"${GODOT:-godot}" --headless --audio-driver Dummy --path . --export-release Web docs/index.html
cp web/*.js web/shader.json.gz web/peerjs-LICENSE.txt fonts/OFL.txt docs/
sh tools/radio.sh docs

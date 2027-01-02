#!/bin/sh
# Baut die Browserversion nach build/web (Entwicklungsversion, nicht öffentlich). GODOT zeigt auf die Godot-4.7-Programmdatei.
set -e
cd "$(dirname "$0")"
mkdir -p build/web && touch build/.gdignore
"${GODOT:-godot}" --headless --audio-driver Dummy --path . --import
"${GODOT:-godot}" --headless --audio-driver Dummy --path . -s tools/bake.gd
"${GODOT:-godot}" --headless --audio-driver Dummy --path . --import
# Mehrspielerprüfung: Host und zwei Gäste über eine schlechte Leitung, acht Teile gleichzeitig. Bei Abweichungen wird nicht gebaut.
log=$(mktemp -d)
for part in 1 2 3 4 5 6 7 8; do
	timeout 280 "${GODOT:-godot}" --headless --audio-driver Dummy --path . -s tests/coop_test.gd -- 1 40 25 0.03 72 60 $part > "$log/$part" 2>&1 &
done
wait || true
for part in 1 2 3 4 5 6 7 8; do
	if ! grep -q "MEHRSPIELER OK" "$log/$part"; then
		grep -E "MEHRSPIELER|^  - |ERROR" "$log/$part" || tail -5 "$log/$part"
		echo "Abgebrochen: Die Spieler laufen nicht gleich."
		exit 1
	fi
done
rm -r "$log"
"${GODOT:-godot}" --headless --audio-driver Dummy --path . --export-release Web build/web/index.html
cp web/*.js web/icon* web/shader.json.gz web/peerjs-LICENSE.txt fonts/OFL.txt build/web/
sh tools/radio.sh build/web

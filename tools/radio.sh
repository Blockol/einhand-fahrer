#!/bin/sh
# Legt die Radiosongs als einzelne Dateien neben die Browserversion: sh tools/radio.sh <zielordner>
set -e
cd "$(dirname "$0")/.."
mkdir -p "$1/radio"
names=""
for f in radio/*.ogg radio/*.mp3 radio/*.wav; do
	[ -e "$f" ] || continue
	n=$(basename "${f%.*}")
	o="$1/radio/$n.mp3"
	[ "$o" -nt "$f" ] || ffmpeg -loglevel error -y -i "$f" -map_metadata -1 -vn -b:a 128k "$o"
	[ "$n" = kassette ] || names="$names,\"$n\""
done
printf '[%s]' "${names#,}" > "$1/radio/liste.json"

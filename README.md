# Einhand-Fahrer

Ein Auto, eine Hand, eine endlose Straße. Atmosphärisches Fahrspiel mit gemaltem Look für den Browser, gebaut mit Godot 4.7.

**Spielen:** https://blockol.github.io/einhand-fahrer/

Allein fahren oder einen Raum erstellen: Dann sitzen bis zu vier Leute im selben Auto, jeder mit einer eigenen Hand.

- `scripts/`: Spiel in GDScript
- `art/`: gemalte Oberflächen und Pflanzen, erzeugt aus Texturen und Modellen von [Poly Haven](https://polyhaven.com) (CC0)
- `models/`: vorberechnete Formen. Autos entstehen in Blender (`tools/blender/cars.py`), der Rest im Code; `tools/bake.gd` legt beides ab
- `web/shader.js`: übersetzt die Grafikprogramme schon während des Ladens. Nach Änderungen an Materialien oder Shadern `shader.json.gz` mit `node tools/shader.js <url> web/shader.json.gz` neu aufzeichnen
- `web/net.js`: Räume über WebRTC mit [PeerJS](https://peerjs.com) (MIT-Lizenz)
- `sounds/`: Geräusche, alle CC0 (gemeinfrei), Quellen in `sounds/QUELLEN.txt`
- `radio/`: Musik als .ogg oder .mp3 hier ablegen, dann `build.sh` ausführen (braucht ffmpeg). `web/radio.js` spielt sie direkt im Browser. `kassette.wav` läuft vor jedem Song. Die Musik ist nicht frei lizenziert, alle Rechte liegen beim Urheber
- `tools/blender/cabin.py`, `forest.py`: erzeugen die Innenraum-Oberflächen und die Bäume im grünen Wald
- `tools/sakura.py`: malt die Kirschbäume (`art/sakura.webp`) aus den Laubbäumen des grünen Waldes
- `tests/`: Testfahrten ohne Fenster. `coop_test.gd` spielt Host und zwei Gäste über eine nachgestellte schlechte Leitung und vergleicht alles; `build.sh` baut nur, wenn die Spieler gleich laufen
- Schrift: Montserrat (SIL Open Font License)

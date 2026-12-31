# Einhand-Fahrer

Ein Auto, eine Hand, eine endlose Straße. Low-Poly-Fahrspiel für den Browser, gebaut mit Godot 4.7.

**Spielen:** https://blockol.github.io/einhand-fahrer/

Allein fahren oder einen Raum erstellen: Dann sitzen bis zu vier Leute im selben Auto, jeder mit einer eigenen Hand.

- `scripts/`: Spiel in GDScript, alle Modelle und Töne entstehen im Code
- `web/net.js`: Räume über WebRTC mit [PeerJS](https://peerjs.com) (MIT-Lizenz)
- `radio/`: eigene Musik als .ogg oder .mp3 hier ablegen, dann `build.sh` ausführen
- `tests/`: Testfahrten ohne Fenster
- Schrift: Montserrat (SIL Open Font License)

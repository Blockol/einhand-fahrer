# Einhand-Fahrer: Regeln für Änderungen

- **Mehrspieler bleibt synchron:** Der Host rechnet, Gäste sagen voraus. Jede neue Spielgröße in `scripts/coop.gd` übertragen, aus `run_seed` und Strecke ableiten oder mit gutem Grund in `tests/coop_test.gd` unter `LOCAL` eintragen. Zufall, der alle betrifft, nur beim Host oder mit `track._rng`.
- **Neue Funktion, neuer Testabschnitt:** Was im Auto oder an der Straße passiert, in `tests/coop_test.gd` ergänzen (`_drive` oder `_things`).
- `build.sh` lässt den Mehrspielertest vor jedem Export laufen und bricht bei Abweichungen ab. Nicht umgehen.
- Vor größeren Veröffentlichungen auch andere Leitungen prüfen: `godot --headless --audio-driver Dummy --path . -s tests/coop_test.gd -- <seed> <ms> <schwankung> <verlust> <fps host> <fps gast> <teil 1|2|…|8>`, etwa `2 0 0 0 60 60`, `3 120 60 0.05 144 60`, `4 40 25 0.03 30 144`.
- Ändert sich das Nachrichtenformat unverträglich, den Raum-Präfix in `web/net.js` erhöhen.
- Nach Änderungen an Formen: `tools/bake.gd` ergänzen. Nach Änderungen an Shadern oder Materialien: `web/shader.json.gz` neu aufzeichnen (siehe README).
- Lenkung, Kurvenhalt, Schäden und Sakura: `tests/steer_test.gd`. Nach Änderungen an `_drive`, `_crash` oder den Blüten laufen lassen.
- Aufträge des alten Kauzes: `tests/jobs_test.gd -- <seed>` spielt Eier, vertauschte Maus und Freddys Rennen bis zur Belohnung durch. Nach Änderungen am Verkehr oder an `scripts/jobs.gd` laufen lassen.

- Gleisstrecke, Aquädukt, Aussicht, Umsehen und Straßenabschnitte: `tests/rails_test.gd -- <seed>`. Mit 60 km/h muss man hinüberkommen. Nach Änderungen an `_balance`, `Perils.sway` oder `track.gd` laufen lassen.
- Ereignisse: `tests/events_test.gd -- <seed> <teil 1|2|3>`, die Teile gleichzeitig starten. Testfahrten, die nicht auf den Gleisen landen sollen, mit `jumps.off_rails` oder `jumps.straight` beginnen.
- Ausbauteile (Stufen, Driften, Windschatten, Sprungfedern, Fahrwerk): `tests/upgrades_test.gd -- <seed>`, im Mehrspieler Teil 5.
- Flugstrecke: `tests/sky_test.gd -- <seed>`, im Mehrspieler Teil 6. Sie taucht erst auf, wenn `track.sky_from` gesetzt ist (Kauf der Flügel), und muss mit einer Hand zu schaffen sein. Nach Änderungen an `_soar`, `soar.gd` oder Gabelungen laufen lassen.
- Dieser Ordner ist die Entwicklungsversion (Zweig `entwicklung`): eigener Spielstand, eigener Raum-Präfix, Bau nach `build/web`. Nichts davon nach `main` oder `docs/` bringen, bevor der Nutzer es sagt.

- Offene Gebiete mit Aufträgen (Kitze, Schafe, Knochen, Hirsch, Jagd), Gewehr und hinten Abgelegtes: `tests/wild_test.gd -- <seed>`. Anhalter: `tests/rider_test.gd -- <seed>`. Mehrspieler dazu: Teil 7. Neue Befehle von Gästen auch in `counts` in `_guest_command` (scripts/coop.gd) eintragen, sonst verwirft der Host sie.
- Etappen, Wetten, Reifen, Lack und Deko: `tests/extras_test.gd -- <seed>`. Lackfarben stehen in `Parts.PAINTS`, Etappenziele plant `track.gd` über `_last_empty` ein.
- Besondere Strecken (Pass, Staumauer, Eissee, Flussbett, Küstendamm, Bergwerk, Dorf, Hängebrücke): alles in `scripts/places.gd`, gesetzt von `track.gd` `_add_place`, Gabelungsschilder über `ROADS`. Test: `tests/places_test.gd -- <seed>`, Mehrspieler Teil 8. Neue Felder in `Track.Path` auch in `copy()` eintragen.

## Ruckler durch Shader
- Jedes neue Material muss in `_warm_up()` (scripts/game.gd) wirklich im Bild sein: nah und fern von Lampen, Tag und Nacht, einzeln und mehrfach. Sonst übersetzt der Browser den Shader mitten im Spiel (0,1 bis 0,4 s Hänger).
- Materialien statisch festhalten. Mit dem letzten Objekt wirft Godot sonst den Shader weg und übersetzt ihn beim nächsten Mal neu.

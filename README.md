# TonBlick

Kleine Mac-App nur für die Menüleiste. Sobald der Mac Ton abspielt (Musik, Video im Browser, Anruf),
bewegt sich ihr Symbol: Eine Schallplatte dreht sich, eine Schallwelle schwingt, oder ein echter Pegel
tanzt zur Musik.

*A small macOS menu bar app (German UI): its icon moves while your Mac plays audio, and a click shows
cover, title and playback controls. MIT licensed.*

## Was TonBlick kann

- **Symbol in der Menüleiste**: Schallplatte, Schallwelle, echter Pegel (neun Balken, Bass links, Höhen rechts)
  oder Stereo-Pegel (links und rechts in Grün, Gelb und Rot, mit Spitzenmarke). Wahlweise in einer dunklen
  Kapsel mit Cover und durchlaufendem Titel.
- **Linksklick**: Cover, Titel, Künstler und Stand des laufenden Stücks, Stereo-Pegel, dazu Zurück,
  Pause/Weiter und Vor.
- **Rechtsklick**: Einstellungen, „Über TonBlick“, Beenden.
- **Einstellungen**: Symbol, Tempo, Kapsel, Cover und Titel, ohne Ton still zeigen oder ausblenden,
  Start beim Anmelden, Schriftgröße.

Ist das Symbol ohne Ton ausgeblendet, öffnet ein erneutes Öffnen von TonBlick (Ordner „Programme“) die Einstellungen.

## Installieren

Voraussetzung: macOS 14 (Sonoma) oder neuer, Mac mit Apple-Chip.

1. Unter [Releases](../../releases) die neueste `TonBlick-x.y.z.zip` laden und entpacken.
2. `TonBlick.app` in den Ordner „Programme“ ziehen.
3. **Erster Start:** Die App ist nicht von Apple beglaubigt (kein Entwicklerkonto). macOS meldet darum,
   sie könne nicht geprüft werden. Dann einmal *Systemeinstellungen → Datenschutz & Sicherheit* öffnen und
   bei TonBlick auf **„Trotzdem öffnen“** klicken. Alternativ im Terminal:
   `xattr -dr com.apple.quarantine /Applications/TonBlick.app`
4. Für den echten Pegel fragt macOS einmal nach der Freigabe **„Bildschirm- und Systemaudioaufnahme“**.
   TonBlick hört nur mit, um den Pegel zu zeichnen. Es wird nichts aufgenommen, gespeichert oder verschickt.

## Selbst bauen

Es reichen die Command Line Tools (`xcode-select --install`), Xcode ist nicht nötig.

```sh
git clone https://github.com/JensBBB/TonBlick.git
cd TonBlick
./build.sh            # baut build/TonBlick.app
./build.sh install    # zusätzlich nach /Applications kopieren und starten
```

Ohne eigenes Zertifikat wird ad hoc signiert. Dann fragt macOS nach jedem Neubau erneut nach der Audio-Freigabe.
`setup-signing.sh` legt dafür ein eigenes, lokales Zertifikat an.

Die gemeinsamen Oberflächen-Bausteine liegen als Kopie in `Vendor/Baukasten`. Mehr zum Aufbau in
[docs/ENTWICKLUNG.md](docs/ENTWICKLUNG.md).

## Lizenz

[MIT](LICENSE)

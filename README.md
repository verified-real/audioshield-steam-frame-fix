# Audioshield on the Steam Frame (standalone)

Unofficial fix that lets **Audioshield** (Steam app 412740) run directly on the Steam Frame, without a PC. Without it, the game hangs while loading.

*Deutsche Anleitung weiter unten.*

## Requirements

- Steam Frame with Audioshield installed, game build 4391036
- A way to run a command on the headset: a terminal in desktop mode, or SSH with developer mode on

## Install

1. Close Audioshield.
2. On the headset, download the script and run it:

   ```bash
   curl -L -o ~/Downloads/audioshield-frame-fix.sh https://github.com/verified-real/audioshield-steam-frame-fix/releases/latest/download/audioshield-frame-fix.sh
   bash ~/Downloads/audioshield-frame-fix.sh
   ```

   You can also download it from the [Releases page](https://github.com/verified-real/audioshield-steam-frame-fix/releases/latest) on a PC and copy it to the headset.
3. Start Audioshield from Steam as usual. Loading takes about 25 seconds.

| Option | What it does |
|---|---|
| *(none)* | Applies the fix and keeps the original files with the ending `.original` |
| `--check` | Shows the current state, changes nothing |
| `--undo` | Puts the original files back |
| `--music` | Lets "My Music" in the game show the headset's `~/Music` folder |

The script needs no root and downloads nothing itself. If it does not recognise a game file, it stops without changing anything. After a game update or "Verify integrity of game files", run it again.

## What was wrong

1. **Hang while loading.** `bassflac.dll` and `basswma.dll`, the add-ons for FLAC and WMA, are packed with Petite and unpack themselves at start-up with self-modifying code. FEX, the x86 emulator on the headset, gets this wrong. `basswma.dll` then opens an error window that you cannot see in VR, and the game waits for a click forever. The script builds unpacked versions from your own files.
2. **Hang before the song menu.** If the game loads quickly, it switches to the song menu too early and the switch gets lost, most likely because the previous scene change is still running. The script changes 26 bytes in `Assembly-CSharp.dll` so that the game always waits 10 seconds before the switch.

If the picture stands still, close the SteamVR menu. The game pauses on purpose while it is open.

## Tested

One Steam Frame, Proton 11.0-3 (ARM64), December 2026. Songs load and play at a steady 72 frames per second. MP3 and FLAC decode to exactly the same audio as with the original files in a separate test program. FLAC inside the game and WMA are not tested yet.

## Please note

Use at your own risk. Not affiliated with Audiosurf, LLC, Un4seen Developments or Valve. The script contains no game files. Please share only this script and README, not the repaired files, because those belong to their makers.

The script and this README are released under the [MIT License](LICENSE).

---

# Audioshield auf der Steam Frame (ohne PC)

Inoffizielle Reparatur, mit der **Audioshield** direkt auf der Steam Frame läuft. Ohne sie bleibt das Spiel beim Laden hängen.

## Voraussetzungen

- Steam Frame mit installiertem Audioshield, Spielversion Build 4391036
- Eine Möglichkeit, auf der Brille einen Befehl auszuführen: ein Terminal im Desktop-Modus oder SSH bei eingeschaltetem Entwicklermodus

## Einspielen

1. Audioshield beenden.
2. Auf der Brille das Skript laden und ausführen:

   ```bash
   curl -L -o ~/Downloads/audioshield-frame-fix.sh https://github.com/verified-real/audioshield-steam-frame-fix/releases/latest/download/audioshield-frame-fix.sh
   bash ~/Downloads/audioshield-frame-fix.sh
   ```

   Du kannst es auch am PC von der [Release-Seite](https://github.com/verified-real/audioshield-steam-frame-fix/releases/latest) laden und auf die Brille kopieren.
3. Audioshield wie gewohnt über Steam starten. Das Laden dauert etwa 25 Sekunden.

| Zusatz | Wirkung |
|---|---|
| *(keiner)* | Spielt die Reparatur ein, die Originale bleiben mit der Endung `.original` liegen |
| `--check` | Zeigt den Zustand, ändert nichts |
| `--undo` | Stellt die Originaldateien wieder her |
| `--music` | Zeigt im Spiel unter „My Music“ den Ordner `~/Music` der Brille |

Das Skript braucht keine Root-Rechte und lädt selbst nichts herunter. Erkennt es eine Spieldatei nicht, bricht es ohne Änderung ab. Nach einem Spiel-Update oder „Dateien auf Fehler überprüfen“ einfach noch einmal ausführen.

## Was kaputt war

1. **Hänger beim Laden.** `bassflac.dll` und `basswma.dll`, die Zusätze für FLAC und WMA, sind mit Petite gepackt und entpacken sich beim Start selbst. FEX, die x86-Übersetzung der Brille, macht dabei Fehler. `basswma.dll` öffnet dann ein Fehlerfenster, das man in VR nicht sieht, und das Spiel wartet endlos auf einen Klick. Das Skript baut aus den eigenen Dateien entpackte Fassungen.
2. **Hänger vor dem Songmenü.** Lädt das Spiel schnell, wechselt es zu früh ins Songmenü und der Wechsel geht verloren, vermutlich weil der vorige Szenenwechsel noch läuft. Das Skript ändert 26 Bytes in `Assembly-CSharp.dll`, damit das Spiel vorher immer 10 Sekunden wartet.

Steht das Bild still, das SteamVR-Menü schließen. Das Spiel pausiert absichtlich, solange es offen ist.

## Getestet

Auf einer Steam Frame mit Proton 11.0-3 (ARM64), Dezember 2026. Songs laden und laufen mit stabilen 72 Bildern pro Sekunde. MP3 und FLAC ergeben in einem eigenen Testprogramm genau denselben Ton wie mit den Originaldateien. FLAC im Spiel selbst und WMA sind noch nicht getestet.

## Bitte beachten

Nutzung auf eigenes Risiko. Kein Bezug zu Audiosurf, LLC, Un4seen Developments oder Valve. Das Skript enthält keine Spieldateien. Bitte nur Skript und README weitergeben, nicht die reparierten Dateien, denn die gehören ihren Herstellern.

Skript und README stehen unter der [MIT-Lizenz](LICENSE).

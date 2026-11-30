# Aufnahme-Rahmen

Ein orangefarbener Rahmen auf deinem Bildschirm, mit dem du **genau den Ausschnitt filmst, den du brauchst**, und zwar im richtigen Format:

- **9:16** für TikTok, Shorts und Reels (Video 1080 × 1920)
- **16:9** für YouTube (Video 1920 × 1080)
- **Frei** für einen beliebigen Ausschnitt

![Aufnahme-Rahmen in Aktion: Maus über der Leiste, dann mit dem Stift etwas einkreisen](bilder/demo.gif)

Das Werkzeug ist für Creator gedacht, die Bildschirm-B-Roll filmen und nicht erst OBS einrichten oder hinterher im Schnittprogramm zuschneiden wollen. Es ist eine einzige PowerShell-Datei. Du brauchst nur Windows und ffmpeg und musst nichts installieren.

*English summary: a single-file Windows screen recorder that shows an orange frame for exactly the area you record (9:16, 16:9 or free). It adds zoom-to-mouse, drawing tools, mic and system audio, a webcam corner and 60 fps. Requires only Windows PowerShell 5.1 and ffmpeg. The UI is in German.*

## Was es kann

| Funktion | So geht's |
|---|---|
| Rahmen in 9:16, 16:9 oder frei | Format in der Leiste wählen, an Ecken und Kanten ziehen |
| Aufnehmen / Stopp | **Alt+A** oder roter Knopf, vorher zählt 3-2-1 herunter, die Zeit läuft in der Leiste |
| Zoom auf die Maus (1,5× / 2× / 3×) | **Alt+Z**, der Zoom gleitet weich mit der Maus |
| Stift, Rahmen, Pfeil zum Zeigen | **Alt+S**, **Alt+R**, **Alt+P**, Löschen mit **Alt+L** |
| Farbe für Stift, Rahmen, Pfeil und Maus-Ring | 6 Farbtupfer in der Leiste (Orange, Rot, Gelb, Grün, Blau, Weiß) oder das Farbrad daneben für jede beliebige Farbe (auch per Hex/RGB), die Wahl bleibt gespeichert |
| Private Stellen verpixeln | **Alt+V**, dann einen Kasten über Passwörter, E-Mails oder Namen ziehen. Er ist nur für dich schraffiert zu sehen und wird im fertigen Video verpixelt, ab dem Moment, in dem du ihn ziehst. Rechte Maus auf den Kasten nimmt ihn wieder weg. Kästen, die vor der Aufnahme stehen, gelten ab der ersten Sekunde |
| Maus hervorheben (Ring + Klick-Welle) | **Alt+M** |
| Auf ein Fenster einrasten | **Alt+W**, der Rahmen springt nach 3 s auf das Fenster unter der Maus |
| Mikro, PC-Ton | Zeilen „Mikro“ (Gerät wählen) und „PC-Ton“ (Schalter), beides landet auf einer Tonspur |
| Kamera klein in der Ecke | Zeile „Kamera“, rechts oder links unten, mit orangem Rand |
| 60 Bilder/s, „Sparsam“ für lange Aufnahmen, Abdunkeln außerhalb | Schalter in der Leiste |
| Größe ändern | Mausrad auf der Leiste |
| Rahmen verschieben (auch während der Aufnahme) | Kopfzeile der Leiste ziehen |
| Nach dem Stopp | Vorschau-Karte unten rechts: Video abspielen, mit den orangen Griffen vorne und hinten kürzen („Anfang hier“ / „Ende hier“), Notiz, „Behalten“ oder „Wegwerfen“ |

Die Bedienung sitzt in einer dunklen Leiste neben dem Rahmen. Jede Zeile ist beschriftet und zeigt ihr Tastenkürzel, damit man auch unter Zeitdruck sofort den richtigen Knopf findet. Außerhalb des Rahmens wird der Bildschirm leicht abgedunkelt, damit man sieht, was ins Video kommt. Rahmen und Leiste erscheinen **nie** im Video. Gemaltes und der Maus-Ring erscheinen dagegen schon. Die Einstellungen bleiben in `einstellungen.json` neben dem Skript gespeichert.

![Die Leiste neben dem Rahmen: Format, Aufnehmen, Zeigen-Werkzeuge mit Tastenkürzeln, Ton und Bild als Schalter](bilder/leiste.png)

## So funktioniert es

- Das Bild kommt direkt von der Grafikkarte (ffmpeg `ddagrab`) und erreicht echte 30 oder 60 Bilder pro Sekunde. Klappt das nicht, nimmt das Werkzeug `gdigrab`.
- Die Rohaufnahme ist verlustfrei, mit NVIDIA NVENC oder sonst x264.
- Nach dem Stopp schneidet ffmpeg den Ausschnitt heraus, rechnet den Zoom ein, legt die Kamera in die Ecke und mischt Mikro und PC-Ton. Alle Spuren tragen die echte Uhrzeit und werden danach zusammengelegt.
- Den PC-Ton nimmt eine kleine eingebaute WASAPI-Aufnahme auf. Ein virtuelles Audiogerät brauchst du nicht.

## Voraussetzungen

- Windows 10 oder 11 mit Windows PowerShell 5.1 (ist dabei)
- [ffmpeg](https://ffmpeg.org/download.html) im `PATH` (`ffmpeg` und `ffprobe`). Version 6 oder neuer wird empfohlen, wegen `ddagrab`.
- Optional eine NVIDIA-Grafikkarte, dann geht die Aufnahme schneller

## Start

Doppelklick auf `Aufnahme-Rahmen starten.cmd`. Oder in PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\aufnahme-rahmen.ps1
```

Fertige Videos landen in `Videos\Aufnahme-Rahmen`. Nach jeder Aufnahme fragt das Werkzeug kurz nach einer Notiz und bietet „Behalten“ oder „Wegwerfen“ an. Weggeworfene Videos kommen in den Papierkorb.

### Optional: direkt hochladen

Mit `-Adresse` schickt das Werkzeug jedes fertige Video per HTTP-POST an deinen eigenen Dienst, zum Beispiel an eine Medienablage oder einen Webhook:

```powershell
.\aufnahme-rahmen.ps1 -Adresse 'http://localhost:5000/upload'
```

Der Inhalt ist das Video selbst (`application/octet-stream`). Dateiname und Notiz hängen als `?name=…&notiz=…` an der Adresse. Eine lokale Kopie bleibt immer erhalten. Drückst du in der Vorschau-Karte **Esc**, wird nichts hochgeladen und das Video bleibt nur auf deinem Rechner.

## Grenzen

- Zoom vergrößert das aufgenommene Bild, bei 3× wird es weicher. Für scharfen Zoom ziehst du den Rahmen kleiner.
- Der Rahmen filmt immer den Bildschirm, auf dem die Aufnahme begann.
- Das Mikro kann gegenüber dem PC-Ton etwa 0,2 s nachlaufen.
- Gefilmt wird zuerst der **ganze Bildschirm** als Rohaufnahme, ohne Verpixelung. Sie liegt nur kurz im Unterordner `roh` und wird gelöscht, sobald das fertige Video steht. Bricht die Fertigstellung mit einem Fehler ab, bleibt sie dort liegen. Dann den Ordner `roh` von Hand leeren, wenn Privates darauf zu sehen war.
- Zensur-Kästen bleiben an ihrer Stelle auf dem Bildschirm. Scrollst du die private Stelle weg, wandert der Kasten nicht mit.
- Bisher nur auf einem Rechner getestet (Windows 11, NVIDIA, Ultrawide-Monitor 3440 × 1440).

## Lizenz

MIT, siehe [LICENSE](LICENSE).

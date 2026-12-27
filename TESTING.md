# Testen und abnehmen

## Automatisiert

Den manuellen Workflow **GymCam für iPhone bauen** starten. Er verwendet das gemeinsame Scheme. Auf einem Mac mit dem festgelegten Xcode lässt sich derselbe Ablauf im Projektordner mit `bash scripts/build-ios.sh` starten. Bei erneutem Lauf das bestehende Verzeichnis `build/Tests.xcresult` zuvor umbenennen. Im Artefakt **GymCam-Protokolle** stehen Buildlog und, soweit erzeugt, Testergebnisbündel und Zusammenfassung. Ein leeres Testergebnis gilt als Fehler.

- **GymCamTests** prüft Timerfristen, langsame Speicherung, Aufnahmezahl, Pause/Fortsetzen, Abbruch während des Speicherns, Fehler, Einstellungen/Preset-Roundtrip, zwei Mock-Kameras, Format-Fallback, EV-/ISO-Grenzen, Exportplanung, Beschnitt und tatsächliche Core-Image-Pixel eines synthetischen Testbilds.
- **GymCamUITests** startet isolierte Debug-Einstellungen mit `--ui-testing`. Es prüft Formatwahl, Kamerawechsel, Speicherstatus des Mocks, Preset-Auswahl, Rücksetzen, Timer-/Intervallbedienung und den verweigerten Kamerazugriff. Die simulierten Kameras erzeugen keine echten Fotos.
- **Gerätepaket** muss einen erfolgreichen separaten Release-Build für iphoneos durchlaufen. Der Validator öffnet die IPA, verlangt das iPhone-Bundle unter Payload, prüft die Binärdatei mit lipo und vtool und verwirft Simulatorprodukte.

Den tatsächlich erreichten Prüfstand führt [STATUS.md](STATUS.md).

## Abnahme auf dem eigenen iPhone

Gerät, iOS-Version, Buildnummer, Objektiv, tatsächlich angezeigten Modus und Ergebnis je Zeile festhalten. Alle Gerätetests sind bei Auslieferung des Quellstands offen.

| Prüfung | Durchführung und Erfolgskriterium |
|---|---|
| Installation und Rechte | Per USB installieren. Kamerazugriff ablehnen, Hinweis prüfen, in iOS erlauben und zurückkehren. Fotos-Hinzufügen erst ablehnen, erneut erlauben und aufnehmen. Erfolgsmeldung erst nach Speicherung. |
| Formate | Für jedes vorhandene Objektiv Modusliste und Auflösungen notieren. Natural, RAW, RAW + Natural, Standard und verfügbares ProRAW aufnehmen. Bei fehlendem RAW muss der Hinweis schon vor dem Auslösen sichtbar sein. |
| Export | HEIF und JPEG einzeln wählen. Hoch-, Quer- und Frontaufnahme in Fotos öffnen. Je ein Original exportieren und Typ, Pixelmaße, Zeit, ISO, Belichtungszeit und Profil prüfen. Beim Paar identischen Dateistamm und ein lesbares DNG kontrollieren. |
| EV und Fokus | Auf nahes und fernes Motiv tippen. Bei konstantem Licht 0, −0,3, −0,7 und −1 EV aufnehmen. Sucher und gespeicherte Dateien müssen plausibel reagieren. In Pro auf manuelle ISO/Zeit wechseln, EV-Sperre prüfen und anschließend Auto wiederherstellen. |
| Timer | 3 Sekunden, dann eigenen Wert 8 wählen. Countdown aus Posingdistanz beobachten. Einen Lauf abbrechen. Nur der durchgelaufene Timer darf speichern. |
| Intervall | 10 s Vorlauf, 3 s Abstand, 5 Fotos. Countdown pausieren, nach 10 s fortsetzen. Fotoanzahl in Fotos kontrollieren. Mit RAW + Natural wiederholen. Bei zu langsamer Ausgabe Verzögerungsanzeige und fehlende Überlappungen prüfen. |
| Fortlaufend und Serie | Fortlaufendes Intervall nach fünf Aufnahmen abbrechen. Serie mit kleinem Abstand und fester Anzahl aufnehmen. DNG-Paare als ein Auslöseereignis zählen. Prüfen, ob danach die gewöhnliche Displaysperre wieder greift. |
| Unterbrechung | Während eines Countdowns sperren oder App wechseln. Bei Rückkehr keine heimlich weiterlaufende Serie. Erneut fotografieren. Nach einem Anruf und bei knappem Speicher auf verständliche Statusmeldung achten. Bei Wärme die Serie normal beenden und abkühlen lassen. |
| Presets | Progress mit festem Standpunkt, Objektiv, WB, ISO/Zeit, Ausschnitt und Look speichern. App beenden und neu starten. Werte, letzte Einstellungen, Timer und gewählte Startvorlage prüfen. |
| Fernbedienung | Lautstärketaste und verfügbaren Bluetooth-Auslöser separat ausprobieren. Ein kurzes Drücken darf genau eine Einzelaufnahme bzw. einen Serienstart erzeugen. Zubehörmodell und iOS-Version aufschreiben. |
| Aktualisierung | Mit gleicher effektiver Bundle-ID überinstallieren. Preset und Fotos prüfen. Automatische oder manuelle Erneuerung vor Tag sieben testen. |

## Fotografischer Vergleich

1. Stativ, Abstand, Höhe, Körperposition und Lichtrichtung markieren. Gleichbleibendes Kunstlicht, neutralgraue Fläche und ein fein strukturiertes Tuch neben dem Motiv helfen beim Vergleich. Für Bewegung und Haltung eine reproduzierbare Pose wählen.
2. Mit derselben physischen Hauptkamera je drei Bilder aufnehmen: Apple Kamera, LibreCam, GymCam Natural mit neutraler Entwicklung und 0 EV, GymCam RAW sowie Gym-Preset. In LibreCam Modus und Entwicklungswerte protokollieren. Für RAW dieselbe externe Entwicklung samt Decoder und Einstellungen festhalten. Ein DNG bekommt seine sichtbare Tonkurve erst beim Anzeigen.
3. Jeweils Sucherwirkung notieren oder einen Screenshot vor der Aufnahme erstellen. Brennweite, ISO, Zeit, Beleuchtung und gegebenenfalls Helligkeit der Grau-Referenz vergleichen. Die Gym-Vorgabe von −0,3 EV zusätzlich mit einer gleich hell belichteten Variante kontrollieren, damit geringere Helligkeit allein das Ergebnis nicht erklärt.
4. Bei gleicher Displayhelligkeit und SDR-Darstellung zunächst in gleicher Ausgabegröße, dann mit derselben Vergrößerung ansehen. Bilder zufällig benennen. Erst danach die Dateinamen auflösen.
5. **Messbar protokollieren:** Abmessungen, Dateityp, ISO/Zeit, Dateigröße, abgeschnittene Spitzlichter, Streuung in einer einheitlichen Schattenfläche und Details am Testtuch. Ohne kalibrierte Messreihe lässt sich daraus kein Sensor-Dynamikumfang in Blendenstufen ableiten.
6. **Persönlich bewerten:** Je 1–5 Punkte für natürliche Schatten, Muskelkonturen, Hautstruktur, vorhandene Adern, Farben, wahrgenommenes Rauschen und Schärfe sowie Nähe zum Suchereindruck. Pro Kriterium eine Beobachtung ergänzen. Das bevorzugte Ergebnis bei mindestens zwei Lichtbedingungen überprüfen.

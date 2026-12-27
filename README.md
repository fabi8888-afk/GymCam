# GymCam

Native iPhone-Kamera für Posingserien und vergleichbare Fortschrittsfotos. GymCam bevorzugt im Modus **Natural** Bayer-RAW und entwickelt daraus ein SDR-Foto. Die Zeile unter dem Modus zeigt den tatsächlich vorgesehenen Aufnahmeweg für das gewählte Objektiv. Beim ersten Start ist die Hauptkamera mit −0,3 EV eingestellt.

**Unter Windows installieren:** Die geprüfte Geräte-IPA aus dem [erfolgreichen Build](https://github.com/fabi8888-afk/GymCam/actions/runs/52107114560) mit Sideloadly signieren. Im lokalen Projekt liegt sie unter `build/GymCam.ipa`. Version 1.0.0 hat alle elf Simulator-Tests bestanden. Die Kamera-Abnahme am physischen iPhone steht aus. [Installation und wöchentliche Erneuerung](INSTALLATION_WINDOWS.md) · [Prüfstand](STATUS.md)

## Kurzbedienung

1. Kamerazugriff erlauben. Einen Bereich im Sucher antippen und nach oben oder unten ziehen. Über die EV-Anzeige lässt sich die Korrektur auf null stellen.
2. Auslöser drücken. Beim ersten Foto den Zugriff zum Hinzufügen in Fotos erlauben. Die Bestätigung erscheint nach dem Speichern. Das Vorschaubild links öffnet die letzte Miniatur dieser Sitzung.
3. Für eine Posingserie **Intervall** wählen. Die Vorgabe von zehn Sekunden Vorlauf, drei Sekunden Abstand und zehn Bildern lässt sich ändern. **Fertig** und dann den Auslöser drücken. Pause friert den Countdown ein. Das Quadrat beendet die Serie. Eine laufende Aufnahme darf fertig speichern.
4. Über den Modus oben links auf **RAW + Natural** wechseln, um DNG und fertiges Bild zu erhalten. Beide erscheinen als einzelne Fotos mit gleichem Dateistamm. Für reines DNG **RAW** wählen.
5. Unter **Pro** können Fokus, Belichtung, Weißabgleich und Entwicklung angepasst werden. Bei manueller ISO und Zeit ist die Kamera-EV-Korrektur gesperrt. Der Entwicklungs-EV-Regler verändert ausschließlich das entwickelte Bild.
6. Unter **Presets** eine Vorlage anwenden oder eigene Werte benennen. Für **Progress** Kamera, Ausschnitt und Belichtung einrichten und bei der Vorlage **Aktuelle Werte übernehmen** wählen. Das Menü der Vorlage erlaubt Duplizieren, Löschen und die Wahl als Startvorgabe.

## Projekt

iPhone ab iOS 17. Hardware-Auslöseereignisse ab iOS 17.2, abhängig vom Zubehör. Keine externen Swift-Pakete, Konten oder Server in der App. Für die spätere Erneuerung der kostenlosen Signierung wird der Windows-PC gebraucht.

- [Kamerafunktionen und Grenzen](CAMERA_CAPABILITIES.md)
- [Architektur](ARCHITECTURE.md)
- [Automatische und praktische Tests](TESTING.md)
- [Fehlerbehebung](TROUBLESHOOTING.md) · [Änderungen](CHANGELOG.md) · [Lizenz](LICENSE)

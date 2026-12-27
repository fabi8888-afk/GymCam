# GymCam · Entwicklungs- und Abnahmestand

**Stand 27. Dezember 2026.** Der ursprünglich unterbrochene Entwicklungsstand wurde fortgesetzt. App-Einstieg, Kameraberechtigungen, alle fünf Aufnahmemodi, RAW-Entwicklung, Fotos-Speicherung, Zeitsteuerung, Presets und Bedienoberfläche sind im Xcode-Projekt verbunden. Der bisherige lokale Zwischenstand ist separat gesichert.

## Was zur Übergabe gehört

- Die [Kurzbedienung](README.md) führt vom Start zur Einzelaufnahme oder Posingserie. [Windows-Installation](INSTALLATION_WINDOWS.md) behandelt Build, USB, Signierung, Erneuerung und Update.
- [Kamerafähigkeiten](CAMERA_CAPABILITIES.md) nennt die verwendeten Decoderparameter, Format-Fallbacks, verbleibende Verarbeitung und Grenzen der Vorschau. Die konkrete RAW-Unterstützung ist geräte- und konfigurationsabhängig.
- [Architektur](ARCHITECTURE.md) beschreibt die Trennung von SwiftUI, Kamera-Queue, Aufnahmesteuerung und Entwicklungs-Actor. [TESTING.md](TESTING.md) enthält Abnahmeschritte und den fotografischen Vergleich.
- Im [GitHub-Zielrepository](https://github.com/fabi8888-afk/GymCam) ist ein öffentlicher Standardrunner vorgesehen. Der Workflow ist manuell, ohne Signiergeheimnisse und mit dreitägiger Aufbewahrung konfiguriert.

## Prüfung und offene Abnahme

| Prüfung | Ergebnis |
|---|---|
| Swift-Syntax unter Windows | Alle 13 App- und Testquelldateien mit Tree-sitter Swift geparst. Keine Syntaxbefunde. Dies umfasst keine SDK-Typprüfung. |
| Build-Hilfen auf Windows | Simulatorwahl mit zwei Laufzeiten und Ablehnung einer fehlenden passenden Laufzeit geprüft. IPA-Prüfer mit defekter Verzeichnisstruktur und Simulator-Metadaten ausgeführt. Beide ungültigen Pakete wurden abgewiesen. |
| Projektressourcen | Projekt-Scheme, Berechtigungsdateien und 1024-Pixel-RGB-Icon im früheren Zwischenstand geprüft. Beide neuen Signal-Assets als lesbare Mono-WAV-Dateien mit 22.050 Hz geprüft. |
| macOS-Build und XCTest | Ergebnis des autorisierten GitHub-Actions-Laufs steht aus. |
| Installierbare App | Noch keine geprüfte Geräte-IPA. Anschließend Signierung auf dem Windows-PC und Installation auf dem iPhone erforderlich. |
| Physisches iPhone | Offen. Vorrang haben Bayer-/ProRAW-Erkennung je Objektiv, Natural-Bildqualität, EV, Orientierung, RAW-Paare und längere Serien mit tatsächlich verfügbarem Intervall. |

Die fotografische Qualität und das Verhalten von Drittanbieter-Fernauslösern lassen sich erst bei der Geräteabnahme beurteilen. Die MIT-Lizenz wurde als Projektlizenz gewählt.

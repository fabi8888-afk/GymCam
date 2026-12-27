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
| Erster Simulatorlauf | App, Unit- und UI-Testtargets mit Xcode 26.6 kompiliert. 7 von 7 Unit-Tests erfolgreich, 2 von 4 UI-Tests erfolgreich. Die fehlgeschlagenen UI-Prüfungen betrafen den Bezeichner des Kamerarechtehinweises und die Auswahl der Timer-Vorgabe. Beide Stellen wurden korrigiert. [Erstes Xcode-Protokoll](https://github.com/fabi8888-afk/GymCam/actions/runs/52104893748) |
| Erneute Prüfung | Erfolgreich für Commit `1c6c654` mit Xcode 26.6. iPhone-17-Simulator mit iOS 26.5. **7 Unit-Tests und 4 UI-Tests bestanden**, keine Fehler und keine übersprungenen Tests. [Vollständiger GitHub-Lauf](https://github.com/fabi8888-afk/GymCam/actions/runs/52107114560) |
| iPhone-Build | Release 1.0.0 (1), Mindestversion iOS 17.0, Bundle-ID `de.gymcam.camera`. Separater iphoneos-Build erfolgreich. Die Pipeline prüfte ARM64 und Mach-O-Plattform IOS im IPA-Archiv und stellte es als Artefakt bereit. |
| Windows-Auslieferung | Lokaler Download unter `build/GymCam.ipa`, 2.238.212 Bytes, SHA-256 `886edcb38f1e2d0455b036c518b8dfcc713cd249443d8585aeb20ab160259db3`. ZIP-Integrität, Payload-Struktur, Bundle-ID, ARM64 und iPhone-Plattform auf Windows erneut geprüft. Das Paket muss für das eigene Gerät signiert werden. Echte Protokolle und Testbündel liegen lokal unter `build/reports/`. |
| Physisches iPhone | Offen. Vorrang haben Bayer-/ProRAW-Erkennung je Objektiv, Natural-Bildqualität, EV, Orientierung, RAW-Paare und längere Serien mit tatsächlich verfügbarem Intervall. |

Die fotografische Qualität und das Verhalten von Drittanbieter-Fernauslösern lassen sich erst bei der Geräteabnahme beurteilen. Die MIT-Lizenz wurde als Projektlizenz gewählt.

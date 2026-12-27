# Architektur

| Eigentümer | Aufgabe und Grenze |
|---|---|
| GymCamApp / AppModel | Der MainActor verwaltet Lebenszyklus, gesicherte Einstellungen, Presets, Countdown und Bildserien. Ein Worker besitzt die Auslösesequenz bis zum Ende. Die UI beobachtet AppModel und CameraModel. |
| CaptureSequence | Reine Swift-Zustandsmaschine. Zeitpunkte kommen von außen. Anspruch auf genau eine Aufnahme über claimIfDue, Abschluss mit saved oder failed. Pause verschiebt die Frist. Ein Abbruch während der Aufnahme wartet auf das Speicherergebnis. |
| CameraModel | Vermittelt Berechtigungen, Gerätezustand, Rotation, Session und das injizierbare PhotoSaving-Protokoll. In Debug-UI-Tests stellt es eine simulierte Bayer-Hauptkamera und eine Frontkamera ohne RAW bereit. |
| CameraSession | Serielle DispatchQueue für blockierende Session-Operationen und Gerätekonfiguration mit lockForConfiguration. Pro Foto bleibt ein Delegate bis zum terminalen Callback am Leben. Die Swift-Continuation liefert CapturedFile. |
| PhotoPipeline | Actor mit wiederverwendbarem CIContext. Dekodiert, filtert und encodiert bei Bedarf. Der neutrale Standard-Pfad übernimmt die Kameradatei. Alle Ressourcen eines Auslösens werden gemeinsam in einer PhotoKit-Transaktion geschrieben. Nach deren Erfolg wird eine kleine Miniatur erzeugt. |
| CameraStore | Versionierte lokale UserDefaults-Schlüssel mit Codable-JSON für Einstellungen und Vorlagen. Fehlende oder unlesbare Daten fallen auf Startwerte zurück. Beim Laden einer Vorlage gelten die Grenzen der aktuellen Kamera. |
| CameraScreen / Panels | SwiftUI für Bedienung und Formulare. UIViewRepresentable stellt das AVFoundation-Vorschaulayer bereit. Es rechnet Bildschirmkoordinaten für Fokus und Belichtungsmessung um. |

**Ressourcenverbrauch.** Eine lange RAW-Verarbeitung verzögert den nächsten Bildstart. Es gibt keine Liste nachzuholender Fotos. Vor jeder echten Aufnahme wird der freie Speicher geprüft. Bei ernstem/kritischem thermischen Zustand endet die Serie. Die App stellt den vorherigen Idle-Timer-Wert beim Abschluss wieder her. Beim Hintergrundwechsel stoppt sie neue Auslösungen. Eine bereits veranlasste Aufnahme kann speichern, solange iOS der App Ausführungszeit gibt. Eine Serie startet nach Unterbrechungen nicht selbsttätig erneut.

**Persistenz und Privatheit.** Fotos werden lokal über die Hinzufügeberechtigung gespeichert. Die App liest die Bibliothek nicht aus. Eine vom Nutzer aktivierte iCloud-Fotos-Synchronisierung folgt den iOS-Einstellungen. Gerätebuild und spätere Signierung sind getrennte Schritte, damit im Repository keine Apple-Anmeldedaten oder Signierzertifikate liegen.

**Projektpflege.** Swift-Dateien unter GymCam/App, Core, Hardware und UI sowie in Tests und UITests werden durch die Xcode-Projektgruppen aufgenommen. Für zusätzliche Bildressourcen den Asset-Katalog erweitern. Änderungen der Mindestversion, Bundle-ID oder Zielnamen auch im Paketprüfer und in der Installationsanleitung berücksichtigen.

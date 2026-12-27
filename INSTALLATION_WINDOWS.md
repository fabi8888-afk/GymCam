# GymCam mit Windows bauen und installieren

Du brauchst ein iPhone mit iOS 17 oder neuer, ein Datenkabel, einen Windows-PC und Internet für Build und Signierung. Die Kamera selbst funktioniert offline. **Auf dem Entwicklungs-PC ist die geprüfte Datei bereits unter `build/GymCam.ipa` gespeichert. Damit direkt bei Abschnitt 3 beginnen.** Wer diese Anleitung auf GitHub liest, kann das Artefakt aus dem [bestätigten Gerätebuild](https://github.com/fabi8888-afk/GymCam/actions/runs/52107114560) beziehen oder nach Ablauf der Aufbewahrung Abschnitt 2 verwenden.

## 1. Projekt zu GitHub bringen

Für den Besitzer von [fabi8888-afk/GymCam](https://github.com/fabi8888-afk/GymCam) entfällt dieser Abschnitt, sobald der Quellcode dort sichtbar ist. Der Workflow überspringt den macOS-Job in privaten Repositories, damit ausschließlich der kostenlose öffentliche Standardrunner zum Einsatz kommt.

1. Auf [GitHub](https://github.com/signup) ein kostenloses Konto erstellen und die E-Mail-Adresse bestätigen.
2. [GitHub Desktop](https://desktop.github.com/download/) für Windows installieren und bei GitHub anmelden.
3. In Desktop **File → New repository** wählen, als Namen **GymCam** eingeben und als Speicherort einen neuen, leeren Ordner außerhalb des bisherigen Projektordners wählen. **Create repository** klicken.
4. **Repository → Show in Explorer** öffnen. Das gelieferte Quellcode-ZIP in einen anderen Ordner entpacken. Dessen Inhalt einschließlich **.github**, **.gitignore**, **GymCam.xcodeproj**, **GymCam**, **Config**, **scripts**, **Tests** und **UITests** in den neu erstellten Repository-Ordner kopieren. Der Workflow muss direkt unter `.github/workflows/build-ios.yml` liegen. In Windows bei Bedarf **Ansicht → Anzeigen → Ausgeblendete Elemente** aktivieren. Sicherungsarchive gehören nicht in das Repository.
5. In Desktop die Dateiliste prüfen, als Zusammenfassung „GymCam importieren“ eingeben und **Commit to main** wählen. Mit **Publish repository** veröffentlichen. Das Häkchen **Keep this code private** bestimmt die Sichtbarkeit. Öffentlich bedeutet, dass jeder den Quellcode sehen kann. In das Repository gehören keine Fotos, Apple-Zugangsdaten oder Provisioning-Profile.

**Kostenentscheidung vor dem ersten Lauf.** Standardrunner für öffentliche Repositories sind kostenlos. Private Standardrunner nutzen das gemeinsame monatliche Rechenguthaben. Die recherchierten GitHub-Free-Werte sind 12 USD enthaltenes Rechenguthaben, 0,062 USD je macOS-Minute und 500 MB Artefaktspeicher. Ein 45-Minuten-Lauf entspricht bei diesem Preis bis zu 2,79 USD an Rechenverbrauch vor Verrechnung des Guthabens. Im eigenen Konto unter **Settings → Billing and licensing** Guthaben, Verbrauch und gegebenenfalls ein Ausgabenlimit mit Nutzungsstopp prüfen. Der Workflow wird manuell gestartet, verwendet den Standardrunner, benötigt keinen Paketcache und bewahrt Artefakte drei Tage auf. [GitHub-Abrechnung](https://docs.github.com/en/billing/concepts/product-billing/github-actions) · [Runnerpreise](https://docs.github.com/en/billing/reference/actions-runner-pricing)

## 2. Die iPhone-Datei bauen

1. Das Repository auf github.com öffnen. Unter **Actions** gegebenenfalls Workflows aktivieren.
2. Links **GymCam für iPhone bauen** auswählen. **Run workflow** öffnen, Branch **main** wählen, als Standardrunner **Intel** (auf diesem Runner wurde Version 1.0.0 geprüft) oder **Apple Silicon** wählen und **Run workflow** bestätigen. Den neu erschienenen Lauf öffnen und auf **build** klicken. Ein gelber Punkt bedeutet, dass der Job wartet oder läuft. Die Runnerwahl betrifft den Build-Rechner. Der erzeugte Gerätebuild ist in beiden Fällen auf ARM64 konfiguriert.
3. Der Job prüft das Projekt, baut für den Simulator, führt beide Testtargets aus und baut anschließend separat für ein echtes iPhone. Erst nach Prüfung des Gerätepakets wird die IPA veröffentlicht.
4. Beim grünen Häkchen auf die Übersicht des Laufs zurückgehen. Unter **Artifacts** das Archiv **GymCam-iPhone** herunterladen und in Windows **Alle extrahieren** wählen. Darin liegt **GymCam.ipa**. Diese innere Datei unverändert lassen. Eine IPA ist ein ZIP-Container mit `Payload/GymCam.app`. Die Simulator-App ist ein anderes Buildprodukt.
5. Bei rotem Kreuz den ersten fehlerhaften Schritt öffnen und **GymCam-Protokolle** herunterladen. Details stehen in der [Fehlerbehebung](TROUBLESHOOTING.md). Den erfolgreich heruntergeladenen Gerätebuild für spätere Erneuerungen aufbewahren.

## 3. Sideloadly einrichten

1. Die Windows-Version ausschließlich von [Sideloadly](https://sideloadly.io/) beziehen. Auf der Downloadseite die dort für das eigene Windows angebotenen Apple-Komponenten installieren. Sideloadly verweist für Windows auf die klassischen **iTunes- und iCloud-Versionen von Apple**. Bei einem Konflikt mit Store-Versionen den dort verlinkten Windows-Hinweisen folgen. Nach Treiberinstallation Windows bei Bedarf neu starten.
2. Das entsperrte iPhone per USB-Datenkabel verbinden. **Diesem Computer vertrauen** bestätigen und den Gerätecode am iPhone eingeben. Prüfen, ob das Telefon in iTunes und dann in Sideloadly erscheint.
3. In Sideloadly das richtige Gerät wählen, **GymCam.ipa** auf das IPA-Feld ziehen und den eigenen Apple Account eingeben. Für das erste Setup USB verwenden. Den normalen Modus für Apple-ID-Signierung wählen. Keine zusätzlichen Erweiterungen oder Berechtigungen einschalten.
4. **Start** anklicken. Passwörter und gegebenenfalls Zwei-Faktor-Bestätigung ausschließlich im dafür vorgesehenen Anmeldevorgang eingeben. Apple-Zugangsdaten werden für den GitHub-Build nicht gebraucht.
5. Auf dem iPhone bei Aufforderung unter **Einstellungen → Datenschutz & Sicherheit → Entwicklermodus** aktivieren. Neustarten, entsperren und bestätigen. Wenn der Eintrag zunächst fehlt, zuerst einen Entwicklungsbuild mit verbundenem Gerät installieren. Unter **Einstellungen → Allgemein → VPN und Geräteverwaltung** gegebenenfalls dem eigenen Entwicklerprofil vertrauen.
6. GymCam öffnen, Kamera erlauben und bei der ersten Aufnahme **Hinzufügen** für Fotos zulassen. Einen ersten Test im Modus Standard machen und das Ergebnis direkt in Fotos öffnen. [Sideloadly-FAQ](https://sideloadly.io/faq)

## 4. Erneuern und aktualisieren

Kostenlose persönliche Provisionierung läuft gewöhnlich nach sieben Tagen ab. Beim kostenlosen Konto gelten laut Anbieter typischerweise drei gleichzeitig installierte sideloaded Apps pro Gerät und bis zu zehn registrierte App-IDs je Siebentageszeitraum. Erweiterungen können weitere IDs brauchen. Bezahlte Programmkonten erlauben längere Profile und zusätzliche Capabilities. GymCam verwendet nur einen App-Bundle und benötigt weder Push noch iCloud-Entitlements. [Apple-Kontomodelle](https://developer.apple.com/help/account/basics/about-your-developer-account) · [Sideloadly-FAQ](https://sideloadly.io/faq)

- **Manuell:** Vor Ablauf den gleichen Gerätebuild in Sideloadly mit demselben Konto und derselben effektiven Bundle-ID erneut über die vorhandene App installieren. Ein neuer GitHub-Build ist dafür entbehrlich.
- **Automatisch:** In Sideloadly für die App die automatische Auffrischung einschalten und den Sideloadly-Daemon unter Windows laufen lassen. PC muss wach, online und das Gerät erreichbar sein. Für WLAN zunächst per USB koppeln, in iTunes die WLAN-Synchronisierung für das Gerät aktivieren und synchronisieren. Danach beide Geräte im selben Netzwerk lassen. Bei einer fehlgeschlagenen Erneuerung wieder USB verwenden. Den Erfolg vor Ablauf einmal kontrollieren.
- **Update:** Geänderte Projektdateien in Desktop committen, **Push origin** wählen und den Workflow erneut starten. Die neue IPA mit denselben Konto- und Bundle-ID-Einstellungen über die alte Version installieren. Im Projekt lautet die ID `de.gymcam.camera`. Falls Sideloadly sie anpasst, dieselbe Anpassung wiederverwenden.
- **Daten:** Bei einem Update unter derselben App-Identität bleiben lokale Einstellungen normalerweise erhalten. Wer GymCam löscht oder die effektive ID wechselt, kann lokale Presets verlieren. Bereits in Fotos gesicherte Aufnahmen verwaltet iOS unabhängig. Beim Ablauf der Signierung zuerst überinstallieren.

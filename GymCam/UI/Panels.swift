import SwiftUI
import AVFoundation

struct FormatPanel: View {
    @ObservedObject var model: AppModel
    @ObservedObject var camera: CameraModel
    var body: some View {
        SheetFrame(title: "Aufnahmeformat") {
            Form {
                Section("Modus") {
                    ForEach(PhotoMode.allCases, id: \.self) { mode in
                        Button {
                            model.settings.mode = mode
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(mode.label)
                                    Text(camera.caps.formatLabel(mode, format: model.settings.format)).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if model.settings.mode == mode { Image(systemName: "checkmark") }
                            }
                        }.accessibilityIdentifier("format-" + mode.rawValue)
                    }
                }
                Section("Ausgabe") {
                    ChoicePicker(title: "Dateityp", selection: $model.settings.format, choices: ExportFormat.allCases)
                    Toggle("DNG bei Natural behalten", isOn: $model.settings.keepDNG)
                    Toggle("Entwicklung zu RAW / ProRAW", isOn: $model.settings.rawPreview)
                    Text("ProRAW enthält Apples rechnerische Bildverarbeitung. Ohne passendes RAW-Format speichert GymCam eine Standardaufnahme.").font(.footnote)
                }
                Section("Aktive Kamera") {
                    Text(camera.caps.resolutions.joined(separator: " · "))
                    LabeledContent("Bayer-RAW", value: camera.caps.bayer ? "Verfügbar" : "Fehlt")
                    LabeledContent("Apple ProRAW", value: camera.caps.proRAW ? "Verfügbar" : "Fehlt")
                }
            }
        }
    }
}

struct CameraSettings: View {
    @ObservedObject var model: AppModel
    @ObservedObject var camera: CameraModel
    @State private var confirm = false
    var body: some View {
        SheetFrame(title: "Einstellungen") {
            Form {
                Section("Sucher") { Toggle("Drittelraster", isOn: $model.settings.grid) }
                Section("Speicherung") {
                    ChoicePicker(title: "Seitenverhältnis", selection: $model.settings.aspect, choices: FrameAspect.allCases)
                    AdjustSlider(title: "Exportqualität", value: $model.settings.quality, range: 0.1...1)
                    Text(camera.caps.formatLabel(model.settings.mode, format: model.settings.format))
                }
                Section("Signale") {
                    Toggle("Countdown-Töne", isOn: $model.settings.countdownSound)
                    Toggle("Ton nach Speicherung", isOn: $model.settings.successSound)
                    Toggle("Leuchtrahmen zur Aufnahme", isOn: $model.settings.visualSignal)
                    Toggle("Haptik", isOn: $model.settings.haptics)
                }
                Button("Einstellungen zurücksetzen", role: .destructive) { confirm = true }
                    .confirmationDialog("Werkseinstellungen laden?", isPresented: $confirm) {
                        Button("Zurücksetzen", role: .destructive) { model.resetSettings() }
                    }
            }
        }
    }
}

struct TimingPanel: View {
    @ObservedObject var model: AppModel
    var body: some View {
        SheetFrame(title: "Zeitsteuerung") {
            Form {
                Picker("Auslösung", selection: $model.settings.drive) {
                    ForEach(DriveMode.allCases, id: \.self) { Text($0.uiTitle).tag($0) }
                }.pickerStyle(.segmented)
                switch model.settings.drive {
                case .single: Text("Der Auslöser nimmt ein Foto auf.")
                case .timer:
                    NumberChoice(title: "Selbstauslöser", unit: "s", value: $model.settings.timer,
                                 steps: [0,1,3,5,10,15,20,30,45,60], limits: 0...3600)
                case .interval:
                    NumberChoice(title: "Startverzögerung", unit: "s", value: $model.settings.delay,
                                 steps: [0,3,5,10,15,30], limits: 0...3600)
                    NumberChoice(title: "Fotoabstand", unit: "s", value: $model.settings.spacing,
                                 steps: [1,2,3,5,7,10,15,20,30], limits: 1...3600)
                    Toggle("Bis zum Abbruch", isOn: $model.settings.unlimited)
                    if !model.settings.unlimited {
                        NumberChoice(title: "Anzahl", unit: "Fotos", value: $model.settings.count,
                                     steps: [3,5,10,15,20,30,50], limits: 1...9999)
                    }
                case .burst:
                    NumberChoice(title: "Anzahl", unit: "Fotos", value: $model.settings.burstCount,
                                 steps: [3,5,10,15,20,30,50], limits: 1...9999)
                    AdjustSlider(title: "Mindestabstand (s)", value: $model.settings.burstSpacing, range: 0.1...10, step: 0.1)
                }
            }
        }
    }
}

private struct NumberChoice: View {
    let title: String
    let unit: String
    @Binding var value: Int
    let steps: [Int]
    let limits: ClosedRange<Int>
    var body: some View {
        Section(title) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 63))]) {
                ForEach(steps, id: \.self) { n in
                    Button("\(n) \(unit)") { value = n }
                        .buttonStyle(.bordered)
                        .tint(n == value ? CameraTheme.accent : .secondary)
                        .accessibilityAddTraits(n == value ? .isSelected : [])
                        .accessibilityIdentifier("choice-\(title)-\(n)")
                }
            }
            HStack {
                Text("Eigener Wert")
                TextField(unit, value: Binding(get: { value }, set: { value = min(limits.upperBound, max(limits.lowerBound, $0)) }), format: .number)
                    .keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    .accessibilityLabel(title)
                Text(unit).foregroundStyle(.secondary)
            }
        }
    }
}

struct ExposurePanel: View {
    @ObservedObject var model: AppModel
    @ObservedObject var camera: CameraModel
    var body: some View {
        SheetFrame(title: "Belichtungskorrektur") {
            Form {
                if model.settings.controls.exposure == .auto {
                    AdjustSlider(title: "Kamera-EV", value: $model.settings.controls.ev, range: camera.caps.evRange, step: 0.1, display: evLabel)
                    Button("Auf 0 EV setzen") { model.settings.controls.ev = 0.0.cameraBounded(to: camera.caps.evRange) }
                } else { Text("Für die EV-Korrektur im Pro-Bereich die automatische Belichtung wählen.") }
            }
        }
    }
}

struct ProfessionalPanel: View {
    @ObservedObject var model: AppModel
    @ObservedObject var camera: CameraModel
    var body: some View {
        SheetFrame(title: "Pro-Einstellungen") {
            Form {
                Section("Belichtung") {
                    ChoicePicker(title: "Steuerung", selection: $model.settings.controls.exposure, choices: camera.caps.exposureModes)
                    if model.settings.controls.exposure == .manual {
                        AdjustSlider(title: "ISO", value: $model.settings.controls.iso, range: camera.caps.isoRange, logarithmic: true)
                        AdjustSlider(title: "Verschlusszeit", value: $model.settings.controls.shutter, range: camera.caps.shutterRange,
                                     logarithmic: true, display: shutterLabel)
                    } else if let device = camera.activeDevice {
                        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                            Text("ISO \(Int(device.iso)) · \(shutterLabel(device.exposureDuration.seconds))").monospacedDigit()
                        }
                    }
                }
                Section("Fokus") {
                    ChoicePicker(title: "Fokus", selection: $model.settings.controls.focus, choices: camera.caps.focusModes)
                    if model.settings.controls.focus == .manual {
                        AdjustSlider(title: "Linsenposition", value: $model.settings.controls.lensPosition, range: 0...1)
                    }
                }
                Section("Weißabgleich") {
                    ChoicePicker(title: "Steuerung", selection: $model.settings.controls.balance, choices: camera.caps.balanceModes)
                    if model.settings.controls.balance == .manual {
                        AdjustSlider(title: "Kelvin", value: $model.settings.controls.kelvin, range: 2500...10000, step: 25)
                    }
                }
                LookControls(look: $model.settings.look)
            }
        }
    }
}

private struct LookControls: View {
    @Binding var look: ImageLook
    var body: some View {
        Section("Bildentwicklung") {
            AdjustSlider(title: "Entwicklungs-EV", value: $look.exposure, range: -2...2, step: 0.1)
            AdjustSlider(title: "Kontrast", value: $look.contrast, range: 0.7...1.3)
            AdjustSlider(title: "Lichter", value: $look.highlights, range: -0.5...0.5)
            AdjustSlider(title: "Schatten", value: $look.shadows, range: -0.5...0.5)
            AdjustSlider(title: "Weißpunkt", value: $look.whitePoint, range: -0.2...0.2)
            AdjustSlider(title: "Schwarzpunkt", value: $look.blackPoint, range: -0.2...0.2)
            AdjustSlider(title: "Lokaler Kontrast", value: $look.clarity, range: 0...0.5)
            AdjustSlider(title: "Schärfe", value: $look.sharpness, range: 0...1)
            AdjustSlider(title: "Entrauschung", value: $look.noise, range: 0...1)
            AdjustSlider(title: "Sättigung", value: $look.saturation, range: 0...1.5)
            AdjustSlider(title: "Farbtemperaturversatz (K)", value: $look.temperature, range: -2000...2000, step: 50)
            Button("Entwicklung zurücksetzen") { look = ImageLook() }
        }
    }
}

struct PresetPanel: View {
    @ObservedObject var model: AppModel
    @State private var name = ""
    @State private var confirm = false
    var body: some View {
        SheetFrame(title: "Presets") {
            Form {
                Section("Gespeicherte Einstellungen") {
                    ForEach(model.presets) { preset in
                        HStack {
                            Button { model.applyPreset(preset) } label: {
                                Label(preset.name, systemImage: model.settings.activePresetID == preset.id ? "checkmark.circle.fill" : "circle")
                            }.accessibilityIdentifier("preset-" + preset.name)
                            Spacer()
                            if model.settings.defaultPresetID == preset.id { Image(systemName: "star.fill") }
                            Menu {
                                Button("Aktuelle Werte übernehmen") { model.savePreset(name.isEmpty ? preset.name : name, replacing: preset); name = "" }
                                Button("Duplizieren") { model.duplicate(preset) }
                                Button("Beim Start anwenden") { model.settings.defaultPresetID = preset.id }
                                Button("Löschen", role: .destructive) { model.delete(preset) }
                            } label: { Image(systemName: "ellipsis.circle").frame(width: 44, height: 44) }
                            .accessibilityLabel("Optionen für " + preset.name)
                        }.buttonStyle(.borderless)
                    }
                }
                Section("Eigene Vorlage") {
                    TextField("Name", text: $name)
                    Button("Aktuelle Werte neu speichern") { model.savePreset(name); name = "" }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Text("Zum Umbenennen den Namen eingeben und bei der Vorlage „Aktuelle Werte übernehmen“ wählen. Bei Progress werden dabei verfügbare ISO-, Zeit- und Kelvinwerte fixiert.").font(.footnote)
                }
                Button("Letzte Einstellungen beim Start verwenden") { model.settings.defaultPresetID = nil }
                Button("Presets zurücksetzen", role: .destructive) { confirm = true }
                    .confirmationDialog("Alle Vorlagen ersetzen?", isPresented: $confirm) {
                        Button("Vorlagen ersetzen", role: .destructive) { model.resetPresets() }
                    }
            }
        }
    }
}

struct LastPhotoPanel: View {
    @ObservedObject var camera: CameraModel
    var body: some View {
        SheetFrame(title: "Letzte Aufnahme") {
            if let image = camera.thumbnail { Image(uiImage: image).resizable().scaledToFit() }
        }
    }
}

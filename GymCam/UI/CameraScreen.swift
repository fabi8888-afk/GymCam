import SwiftUI
import UIKit

private enum CameraPanel: String, Identifiable {
    case settings, timing, presets, pro, exposure, format, review
    var id: String { rawValue }
}

extension DriveMode {
    var uiTitle: String {
        switch self {
        case .single: return "Einzel"
        case .timer: return "Timer"
        case .interval: return "Intervall"
        case .burst: return "Serie"
        }
    }
}

struct CameraScreen: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var camera: CameraModel
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var panel: CameraPanel?
    @State private var focusPoint: CGPoint?
    @State private var initialEV: Double?
    @State private var flashing = false
    @State private var pulseTask: Task<Void, Never>?

    init(model: AppModel) {
        self.model = model
        self.camera = model.camera
    }

    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            Group {
                if landscape {
                    HStack(spacing: 0) {
                        VStack(spacing: 0) { topBar; viewfinder }
                        ScrollView { captureDeck }.frame(width: 225)
                    }
                } else {
                    VStack(spacing: 0) { topBar; viewfinder; captureDeck }
                }
            }
            .onChange(of: geo.size) { _, _ in focusPoint = nil }
        }
        .foregroundStyle(.white)
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .tint(CameraTheme.accent)
        .sheet(item: $panel) { item in
            switch item {
            case .settings: CameraSettings(model: model, camera: camera)
            case .timing: TimingPanel(model: model)
            case .presets: PresetPanel(model: model)
            case .pro: ProfessionalPanel(model: model, camera: camera)
            case .exposure: ExposurePanel(model: model, camera: camera)
            case .format: FormatPanel(model: model, camera: camera)
            case .review: LastPhotoPanel(camera: camera)
            }
        }
        .onChange(of: model.pulse) { _, _ in
            guard model.settings.visualSignal, !reduceMotion else { return }
            flashing = true
            pulseTask?.cancel()
            pulseTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(130))
                if !Task.isCancelled { flashing = false }
            }
        }
        .onChange(of: camera.selectedLensID) { _, _ in focusPoint = nil }
        .onDisappear { pulseTask?.cancel(); flashing = false }
    }

    private var effectiveMode: PhotoMode { camera.caps.resolved(model.settings.mode) }
    private var hasDevelopedImage: Bool {
        ![PhotoMode.raw, .proRAW].contains(effectiveMode) || model.settings.rawPreview
    }
    private var currentPreset: String {
        model.presets.first { $0.id == model.settings.activePresetID }?.name ?? "Eigene Werte"
    }
    private var evAvailable: Bool {
        model.settings.controls.exposure == .auto && camera.caps.evRange.upperBound > camera.caps.evRange.lowerBound
    }
    private var ratio: Double {
        guard hasDevelopedImage else { return 4.0 / 3 }
        switch model.settings.aspect {
        case .sensor: return 4.0 / 3
        case .wide: return 16.0 / 9
        case .square: return 1
        }
    }

    private var topBar: some View {
        HStack(spacing: 2) {
            Button { panel = .format } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(model.settings.mode.label).font(.headline)
                        Image(systemName: "chevron.down").font(.caption2.bold())
                    }
                    Text(camera.isReady ? camera.caps.formatLabel(model.settings.mode, format: model.settings.format) : "Kamera")
                        .font(.caption.monospaced()).foregroundStyle(.secondary)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Aufnahmeformat, " + model.settings.mode.label)
            .accessibilityIdentifier("openFormat")
            Spacer(minLength: 0)
            Menu {
                ForEach(camera.caps.flashes, id: \.self) { choice in
                    Button { model.settings.flash = choice } label: {
                        if model.settings.flash == choice { Label(choice.label, systemImage: "checkmark") }
                        else { Text(choice.label) }
                    }
                }
            } label: {
                Image(systemName: model.settings.flash == .off ? "bolt.slash" : (model.settings.flash == .auto ? "bolt.badge.a" : "bolt.fill"))
                    .frame(width: 44, height: 44)
            }
            .disabled(camera.caps.flashes.count < 2)
            .accessibilityLabel("Blitz, " + model.settings.flash.label)
            IconControl(symbol: "timer", title: "Zeitsteuerung", highlighted: model.settings.drive != .single) { panel = .timing }
                .accessibilityIdentifier("openTiming")
            IconControl(symbol: "gearshape", title: "Einstellungen") { panel = .settings }
                .accessibilityIdentifier("openSettings")
        }
        .foregroundStyle(.white)
        .disabled(model.run.isActive)
        .padding(.horizontal, 12).padding(.bottom, 4)
    }

    private var viewfinder: some View {
        GeometryReader { geo in
            let isWide = geo.size.width > geo.size.height
            let aspect = isWide ? CGFloat(ratio) : 1 / CGFloat(ratio)
            let width = min(geo.size.width, geo.size.height * aspect)
            ZStack {
                Color.black
                ZStack {
                    CameraPreview(session: camera.session, device: camera.activeDevice,
                                  remoteEnabled: camera.isReady && panel == nil && !model.run.isActive,
                                  onShutter: { model.shutter() },
                                  onFocus: { location, devicePoint in
                                      guard camera.isReady && !model.run.isActive else { return }
                                      focusPoint = location
                                      camera.focus(at: devicePoint)
                                  },
                                  onDrag: adjustExposure)
                        .contrast(hasDevelopedImage ? model.settings.look.contrast : 1)
                        .saturation(hasDevelopedImage ? model.settings.look.saturation : 1)
                    if ProcessInfo.processInfo.arguments.contains("--ui-testing") && camera.isReady {
                        Rectangle().fill(LinearGradient(colors: [.white.opacity(0.5), Color(white: 0.1), .black],
                                                        startPoint: .topLeading, endPoint: .bottomTrailing))
                            .allowsHitTesting(false)
                    }
                    if model.settings.grid {
                        ThirdsGrid().stroke(.white.opacity(0.38), lineWidth: 0.7).allowsHitTesting(false)
                    }
                    if let point = focusPoint, !model.run.isActive {
                        focusIndicator(at: point, bounds: CGSize(width: width, height: width / aspect))
                    }
                    if model.run.isActive { runOverlay }
                    if flashing { Rectangle().strokeBorder(CameraTheme.accent, lineWidth: 5).allowsHitTesting(false) }
                }
                .frame(width: width, height: width / aspect)
                .clipped()
                if !camera.isReady { availabilityView }
            }
        }
        .accessibilityIdentifier("viewfinder")
    }

    private func adjustExposure(_ distance: CGFloat, _ finished: Bool) {
        guard evAvailable && !model.run.isActive && camera.isReady else { initialEV = nil; return }
        let starting = initialEV ?? model.settings.controls.ev
        initialEV = finished ? nil : starting
        let value = ((starting - Double(distance) / 55) * 10).rounded() / 10
        model.settings.controls.ev = value.cameraBounded(to: camera.caps.evRange)
    }

    private func focusIndicator(at point: CGPoint, bounds: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            FocusBrackets().stroke(CameraTheme.accent, lineWidth: 2)
                .frame(width: 56, height: 56).position(point)
            if evAvailable {
                Image(systemName: "sun.max.fill")
                    .foregroundStyle(CameraTheme.accent)
                    .position(x: point.x + (point.x + 55 < bounds.width ? 43 : -43), y: point.y)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var availabilityView: some View {
        VStack(spacing: 12) {
            Image(systemName: camera.hasDeniedAccess ? "camera.fill.badge.ellipsis" : "camera.aperture")
                .font(.largeTitle).foregroundStyle(CameraTheme.accent)
            Text(camera.hasDeniedAccess ? "Kamerazugriff fehlt" : "Kamera wird vorbereitet")
                .font(.headline)
                .accessibilityIdentifier("cameraState")
            if !camera.message.isEmpty { Text(camera.message).font(.subheadline).foregroundStyle(.secondary) }
            if camera.hasDeniedAccess, let url = URL(string: UIApplication.openSettingsURLString) {
                Button("iOS-Einstellungen öffnen") { openURL(url) }
            } else if !camera.message.isEmpty || !model.notice.isEmpty {
                Button("Kamera erneut starten") { model.configure() }
            }
        }
        .multilineTextAlignment(.center).padding(25)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CameraTheme.panel)
    }

    private var runOverlay: some View {
        VStack(spacing: 6) {
            if model.run.phase == .countdown {
                Text("\(model.run.secondsLeft)").font(.system(size: 104, weight: .semibold, design: .rounded))
                    .monospacedDigit().minimumScaleFactor(0.5)
                    .accessibilityLabel("Aufnahme in \(model.run.secondsLeft) Sekunden")
            } else {
                Text(model.run.phase == .paused ? "Pausiert" : (model.run.phase == .stopping ? "Wird beendet" : "Aufnahme"))
                    .font(.title2.bold())
            }
            Text(progressText).font(.subheadline.monospacedDigit().weight(.medium))
                .padding(.horizontal, 12).padding(.vertical, 6).background(.black.opacity(0.65), in: Capsule())
            if model.run.lateBy > 0.1 {
                Text("Verarbeitung verlängert den Abstand um \(decimal(model.run.lateBy)) s")
                    .font(.caption).multilineTextAlignment(.center)
            }
        }
        .padding(8).shadow(color: .black, radius: 4).allowsHitTesting(false)
    }

    private var progressText: String {
        if let total = model.run.target {
            return "\(model.run.completed) gespeichert · \(max(0, total - model.run.completed)) übrig"
        }
        return "\(model.run.completed) gespeichert"
    }

    private var captureDeck: some View {
        VStack(spacing: 0) {
            statusLine
            HStack(spacing: 6) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 3) {
                        let front = camera.lenses.first { $0.id == camera.selectedLensID }?.isFront ?? false
                        ForEach(camera.lenses.filter { $0.isFront == front }) { lens in
                            Button { model.selectLens(lens.id) } label: {
                                Text(lens.label).font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 9).frame(minHeight: 32)
                                    .background(camera.selectedLensID == lens.id ? CameraTheme.raised : .clear, in: Capsule())
                                    .foregroundStyle(camera.selectedLensID == lens.id ? CameraTheme.accent : .white)
                                    .frame(minHeight: 44)
                            }
                            .accessibilityLabel("Objektiv " + lens.label)
                        }
                    }
                }
                Spacer(minLength: 0)
                Button { panel = .exposure } label: {
                    Label(evAvailable ? evLabel(model.settings.controls.ev) : "AE", systemImage: "plusminus")
                        .font(.caption.monospacedDigit().weight(.semibold)).frame(minHeight: 44)
                }
                .accessibilityLabel("Belichtungskorrektur")
            }
            .disabled(model.run.isActive)
            HStack {
                Button { panel = .review } label: {
                    if let image = camera.thumbnail {
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 9))
                    } else {
                        Image(systemName: "photo").frame(width: 44, height: 44)
                    }
                }
                .disabled(camera.thumbnail == nil || model.run.isActive)
                .accessibilityLabel("Letztes Foto")
                Spacer()
                Button {
                    if model.run.isActive { model.cancel() } else { model.shutter() }
                } label: {
                    ZStack {
                        Circle().strokeBorder(CameraTheme.accent, lineWidth: 2)
                        if model.run.isActive {
                            RoundedRectangle(cornerRadius: 5).fill(CameraTheme.accent).frame(width: 27, height: 27)
                        } else { Circle().fill(.white).padding(6) }
                    }
                    .frame(width: 70, height: 70)
                }
                .disabled(!camera.isReady && !model.run.isActive)
                .opacity(camera.isReady || model.run.isActive ? 1 : 0.45)
                .accessibilityLabel(model.run.isActive ? "Aufnahme abbrechen" : "Foto aufnehmen")
                .accessibilityIdentifier("shutter")
                Spacer()
                if model.run.isActive && [.interval, .burst].contains(model.settings.drive) {
                    IconControl(symbol: model.run.phase == .paused ? "play.fill" : "pause.fill",
                                title: model.run.phase == .paused ? "Fortsetzen" : "Pausieren") { model.pauseResume() }
                        .disabled(model.run.phase == .stopping)
                } else {
                    IconControl(symbol: "arrow.triangle.2.circlepath.camera", title: "Kamera wechseln") { model.flipCamera() }
                        .disabled(model.run.isActive || !camera.lenses.contains(where: { $0.isFront }) ||
                                  !camera.lenses.contains(where: { !$0.isFront }))
                }
            }
            HStack(spacing: 0) {
                ForEach([DriveMode.single, .timer, .interval, .burst], id: \.self) { mode in
                    Button(mode.uiTitle) {
                        model.settings.drive = mode
                        if mode != .single { panel = .timing }
                    }
                    .font(.subheadline.weight(mode == model.settings.drive ? .semibold : .regular))
                    .foregroundStyle(mode == model.settings.drive ? CameraTheme.accent : .secondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityAddTraits(mode == model.settings.drive ? .isSelected : [])
                    .accessibilityIdentifier("drive-" + mode.rawValue)
                }
            }
            .disabled(model.run.isActive)
            HStack {
                Button { panel = .presets } label: {
                    Label(currentPreset, systemImage: "slider.horizontal.2.square").lineLimit(1)
                }
                .accessibilityLabel("Presets, " + currentPreset)
                .accessibilityIdentifier("openPresets")
                Spacer()
                Button { panel = .pro } label: { Label("Pro", systemImage: "dial.medium") }
                    .accessibilityIdentifier("openPro")
            }
            .font(.subheadline).frame(minHeight: 44).disabled(model.run.isActive)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 15).padding(.bottom, 2)
        .background(CameraTheme.panel)
    }

    @ViewBuilder private var statusLine: some View {
        let fallback = camera.isReady && effectiveMode != model.settings.mode
        let message = model.notice.isEmpty && camera.isReady ? camera.message : model.notice
        if fallback || !message.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                if fallback {
                    Text("\(model.settings.mode == .proRAW ? "ProRAW" : "Bayer-RAW") fehlt · Standard aktiv")
                        .foregroundStyle(CameraTheme.accent).accessibilityIdentifier("formatFallback")
                }
                if !message.isEmpty { Text(message).foregroundStyle(.secondary).accessibilityIdentifier("captureNotice") }
            }
            .font(.caption).frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 5)
        }
    }
}

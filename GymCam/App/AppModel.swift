import AVFoundation
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    let camera: CameraModel
    private let store: CameraStore
    private lazy var countdownTone = Self.tone("Countdown")
    private lazy var savedTone = Self.tone("Saved")
    private var foreground = false
    private var configuring = 0
    private var starting = false
    private var sequence = CaptureSequence()
    private var worker: Task<Void, Never>?
    private let origin = ContinuousClock.now
    @Published private(set) var run = RunStatus()
    @Published var notice = ""
    @Published private(set) var pulse = 0
    @Published var settings: AppSettings {
        didSet {
            store.save(settings, key: "settings.v1")
            if oldValue.controls != settings.controls { camera.apply(settings.controls) }
        }
    }
    @Published private(set) var presets: [CameraPreset] {
        didSet { store.save(presets, key: "presets.v1") }
    }

    init(store: CameraStore = CameraStore(), mock: Bool = false, denied: Bool = false) {
        self.store = store
        camera = CameraModel(mock: mock, denied: denied)
        let collection = store.load([CameraPreset].self, key: "presets.v1") ?? CameraPreset.factory()
        presets = collection
        var restored = store.load(AppSettings.self, key: "settings.v1") ?? AppSettings()
        if let favorite = collection.first(where: { $0.id == restored.defaultPresetID }) {
            favorite.apply(to: &restored)
        }
        settings = restored
        store.save(collection, key: "presets.v1")
    }

    private var now: Double {
        let c = origin.duration(to: .now).components
        return Double(c.seconds) + Double(c.attoseconds) / 1e18
    }

    private static func tone(_ name: String) -> AVAudioPlayer? {
        guard let data = NSDataAsset(name: name)?.data, let player = try? AVAudioPlayer(data: data) else { return nil }
        player.prepareToPlay()
        return player
    }
    func activate() {
        foreground = true
        if !camera.isReady && !starting { configure() }
    }
    func deactivate() {
        foreground = false
        interrupt()
    }
    func interrupt() {
        configuring += 1
        starting = false
        cancel()
        camera.stop()
    }
    func configure() {
        guard foreground else { return }
        configuring += 1
        starting = true
        let ticket = configuring
        Task {
            guard ticket == configuring else { return }
            await camera.start(lens: settings.lensID, controls: settings.controls)
            guard ticket == configuring else { return }
            starting = false
            guard camera.isReady else { return }
            settings.lensID = camera.selectedLensID
            settings.controls = settings.controls.adapted(to: camera.caps)
            if !camera.caps.flashes.contains(settings.flash) { settings.flash = .off }
            camera.apply(settings.controls)
        }
    }
    func selectLens(_ id: String) {
        guard worker == nil else { return }
        settings.lensID = id
        configure()
    }
    func flipCamera() {
        let front = camera.lenses.first { $0.id == camera.selectedLensID }?.isFront ?? false
        if let lens = camera.lenses.first(where: { $0.isFront != front }) { selectLens(lens.id) }
    }
    func shutter() {
        guard worker == nil, camera.isReady, foreground, !starting else { return }
        notice = ""
        let recipe = settings
        sequence.start(recipe.plan, now: now)
        run = sequence.status
        worker = Task {
            let previousLock = UIApplication.shared.isIdleTimerDisabled
            UIApplication.shared.isIdleTimerDisabled = true
            defer {
                UIApplication.shared.isIdleTimerDisabled = previousLock
                worker = nil
                run = sequence.status
            }
            do {
                try await camera.authorizeSave()
                guard sequence.status.isActive, foreground else { return }
                // Count permission-dialog time outside the photographer's start delay.
                let paused = sequence.status.phase == .paused
                sequence.cancel()
                sequence.start(recipe.plan, now: now)
                if paused { sequence.pause(now: now) }
                var lastTick = -1
                while sequence.status.isActive {
                    let heat = ProcessInfo.processInfo.thermalState
                    if heat == .serious || heat == .critical { throw CameraIssue("Aufnahme beendet. iPhone abkühlen lassen.") }
                    if sequence.claimIfDue(now: now) {
                        run = sequence.status
                        pulse += 1
                        if recipe.haptics { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
                        let label = try await camera.capture(recipe.shot)
                        sequence.saved(now: now)
                        notice = "\(sequence.status.completed) gespeichert · \(label)"
                        if recipe.successSound { savedTone?.play() }
                        lastTick = -1
                    } else {
                        let tick = sequence.status.secondsLeft
                        if recipe.countdownSound && sequence.status.phase == .countdown && (1...3).contains(tick) && lastTick != tick {
                            countdownTone?.play()
                        }
                        lastTick = tick
                        if run != sequence.status { run = sequence.status }
                        try await Task.sleep(for: .milliseconds(80))
                    }
                    if run != sequence.status { run = sequence.status }
                }
            } catch {
                sequence.failed()
                notice = error.localizedDescription
            }
        }
    }
    func cancel() {
        guard worker != nil else { return }
        sequence.cancel()
        run = sequence.status
        notice = "Beendet · \(run.completed) gespeichert"
    }
    func pauseResume() {
        if run.phase == .paused { sequence.resume(now: now) } else { sequence.pause(now: now) }
        run = sequence.status
    }

    func applyPreset(_ preset: CameraPreset) {
        let old = settings.lensID
        preset.apply(to: &settings)
        if old != settings.lensID { configure() }
    }
    func savePreset(_ name: String, replacing old: CameraPreset? = nil) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        var preset = CameraPreset(clean, from: settings)
        if let old, let index = presets.firstIndex(where: { $0.id == old.id }) {
            preset.id = old.id
            preset.progress = old.progress
            if old.progress, let device = camera.activeDevice {
                if camera.caps.exposureModes.contains(.manual) {
                    preset.controls.exposure = .manual
                    preset.controls.iso = Double(device.iso)
                    preset.controls.shutter = device.exposureDuration.seconds
                }
                if camera.caps.balanceModes.contains(.manual) {
                    preset.controls.balance = .manual
                    preset.controls.kelvin = Double(device.temperatureAndTintValues(for: device.deviceWhiteBalanceGains).temperature)
                }
            }
            presets[index] = preset
        } else { presets.append(preset) }
        applyPreset(preset)
    }
    func duplicate(_ preset: CameraPreset) {
        var copy = preset
        copy.id = UUID()
        copy.name += " Kopie"
        presets.append(copy)
    }
    func delete(_ preset: CameraPreset) {
        presets.removeAll { $0.id == preset.id }
        if settings.defaultPresetID == preset.id { settings.defaultPresetID = nil }
        if settings.activePresetID == preset.id { settings.activePresetID = nil }
    }
    func resetSettings() { settings = AppSettings(); configure() }
    func resetPresets() {
        presets = CameraPreset.factory()
        settings.activePresetID = nil
        settings.defaultPresetID = nil
    }
}

@main
struct GymCamApp: App {
    @StateObject private var model: AppModel
    @Environment(\.scenePhase) private var phase

    init() {
        let args = ProcessInfo.processInfo.arguments
        #if DEBUG
        let mock = args.contains("--ui-testing") || NSClassFromString("XCTestCase") != nil
        #else
        let mock = false
        #endif
        let defaults = mock ? UserDefaults(suiteName: "GymCam.TestHost")! : .standard
        if mock && args.contains("--ui-testing") { defaults.removePersistentDomain(forName: "GymCam.TestHost") }
        _model = StateObject(wrappedValue: AppModel(store: CameraStore(defaults: defaults), mock: mock,
                                                    denied: args.contains("--camera-denied")))
    }

    var body: some Scene {
        WindowGroup {
            CameraScreen(model: model)
                .onChange(of: phase, initial: true) { _, value in
                    if value == .active { model.activate() }
                    if value == .background { model.deactivate() }
                }
                .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.wasInterruptedNotification, object: model.camera.session)) { _ in
                    model.interrupt()
                }
                .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.interruptionEndedNotification, object: model.camera.session)) { _ in
                    model.configure()
                }
                .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.runtimeErrorNotification, object: model.camera.session)) { event in
                    model.interrupt()
                    model.notice = (event.userInfo?[AVCaptureSessionErrorKey] as? NSError)?.localizedDescription ?? "Kamerasitzung unterbrochen."
                }
        }
    }
}

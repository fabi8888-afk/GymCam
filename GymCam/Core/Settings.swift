import Foundation

struct AppSettings: Codable, Equatable {
    var mode: PhotoMode = .natural
    var format: ExportFormat = .heif
    var aspect: FrameAspect = .sensor
    var flash: FlashChoice = .off
    var controls = CameraControls()
    var look = ImageLook()
    var lensID = ""
    var quality = 0.92
    var keepDNG = false
    var rawPreview = false
    var grid = false
    var visualSignal = true
    var countdownSound = false
    var successSound = false
    var haptics = true
    var drive: DriveMode = .single
    var timer = 10
    var delay = 10
    var spacing = 3
    var count = 10
    var unlimited = false
    var burstCount = 5
    var burstSpacing = 0.5
    var activePresetID: UUID?
    var defaultPresetID: UUID?

    var plan: SequencePlan {
        switch drive {
        case .single: return .init(delay: 0, spacing: 0, target: 1)
        case .timer: return .init(delay: Double(timer), spacing: 0, target: 1)
        case .interval: return .init(delay: Double(delay), spacing: Double(max(1, spacing)), target: unlimited ? nil : count)
        case .burst: return .init(delay: 0, spacing: max(0.1, burstSpacing), target: burstCount)
        }
    }

    var shot: ShotRequest {
        .init(mode: mode, format: format, quality: quality, keepDNG: keepDNG,
              rawPreview: rawPreview, look: look, aspect: aspect, flash: flash)
    }
}

struct CameraPreset: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var controls: CameraControls
    var look: ImageLook
    var mode: PhotoMode
    var aspect: FrameAspect
    var lensID: String
    var progress = false

    init(_ name: String, from s: AppSettings) {
        self.name = name
        controls = s.controls
        look = s.look
        mode = s.mode
        aspect = s.aspect
        lensID = s.lensID
    }

    func apply(to settings: inout AppSettings) {
        settings.controls = controls
        settings.look = look
        settings.mode = mode
        settings.aspect = aspect
        if !lensID.isEmpty { settings.lensID = lensID }
        settings.activePresetID = id
    }

    static func factory() -> [Self] {
        var s = AppSettings()
        s.controls.ev = 0
        let natural = Self("Natural", from: s)
        var progress = Self("Progress", from: s)
        progress.progress = true
        s.controls.ev = -0.3
        s.look.contrast = 1.04
        s.look.shadows = -0.06
        s.look.clarity = 0.05
        let gym = Self("Gym", from: s)
        s.controls.ev = -0.7
        s.look.contrast = 1.08
        s.look.shadows = -0.12
        return [natural, gym, Self("Gym Dark", from: s), progress]
    }
}

struct CameraStore {
    var defaults: UserDefaults = .standard
    func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
    func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }
}

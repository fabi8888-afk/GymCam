import Foundation

protocol CameraChoice: RawRepresentable, CaseIterable, Codable, Hashable where RawValue == String {
    var label: String { get }
}

enum PhotoMode: String, CameraChoice {
    case natural, raw, rawNatural, standard, proRAW
    var label: String {
        switch self {
        case .natural: return "Natural"
        case .raw: return "RAW"
        case .rawNatural: return "RAW + Natural"
        case .standard: return "Standard"
        case .proRAW: return "Apple ProRAW"
        }
    }
}

enum ExportFormat: String, CameraChoice {
    case heif, jpeg
    var label: String { self == .heif ? "HEIF" : "JPEG" }
    var suffix: String { self == .heif ? "heic" : "jpg" }
}

enum FrameAspect: String, CameraChoice {
    case sensor, square, wide
    var label: String { [.sensor: "Sensor", .square: "1:1", .wide: "16:9"][self]! }
}
enum FlashChoice: String, CameraChoice {
    case off, auto, on
    var label: String { [.off: "Aus", .auto: "Auto", .on: "Ein"][self]! }
}
enum FocusChoice: String, CameraChoice {
    case continuous, auto, locked, manual
    var label: String { [.continuous: "Kontinuierlich", .auto: "Einmal-AF", .locked: "Gesperrt", .manual: "Manuell"][self]! }
}
enum ExposureChoice: String, CameraChoice {
    case auto, locked, manual
    var label: String { [.auto: "Auto", .locked: "Gesperrt", .manual: "Manuell"][self]! }
}
enum BalanceChoice: String, CameraChoice {
    case auto, locked, manual
    var label: String { [.auto: "Auto", .locked: "Gesperrt", .manual: "Kelvin"][self]! }
}

struct CameraControls: Codable, Equatable {
    var ev = -0.3
    var focus: FocusChoice = .continuous
    var lensPosition = 0.5
    var exposure: ExposureChoice = .auto
    var iso = 100.0
    var shutter = 1.0 / 125.0
    var balance: BalanceChoice = .auto
    var kelvin = 5000.0

    func adapted(to caps: CameraCaps) -> Self {
        var result = self
        result.ev = ev.cameraBounded(to: caps.evRange)
        result.iso = iso.cameraBounded(to: caps.isoRange)
        result.shutter = shutter.cameraBounded(to: caps.shutterRange)
        result.lensPosition = lensPosition.cameraBounded(to: 0...1)
        result.kelvin = kelvin.cameraBounded(to: 2500...10000)
        if !caps.focusModes.contains(focus) { result.focus = caps.focusModes.first ?? .continuous }
        if !caps.balanceModes.contains(balance) { result.balance = caps.balanceModes.first ?? .auto }
        if !caps.exposureModes.contains(exposure) { result.exposure = caps.exposureModes.first ?? .auto }
        return result
    }
}

struct ImageLook: Codable, Equatable {
    var exposure = 0.0      // Output adjustment in stops, separate from the sensor's EV bias.
    var contrast = 1.0
    var highlights = 0.0
    var shadows = 0.0
    var whitePoint = 0.0
    var blackPoint = 0.0
    var clarity = 0.0
    var sharpness = 0.0
    var noise = 0.0
    var saturation = 1.0
    var temperature = 0.0  // Relative shift in kelvin around a 6500 K reference.
}

struct ShotRequest {
    var mode: PhotoMode = .natural
    var format: ExportFormat = .heif
    var quality = 0.92
    var keepDNG = false
    var rawPreview = false
    var look = ImageLook()
    var aspect: FrameAspect = .sensor
    var flash: FlashChoice = .off
}

struct CameraLens: Identifiable, Equatable {
    let id: String
    let label: String
    let isFront: Bool
}

struct CameraCaps: Equatable {
    var bayer = false
    var proRAW = false
    var heif = false
    var evRange: ClosedRange<Double> = 0...0
    var isoRange: ClosedRange<Double> = 100...100
    var shutterRange: ClosedRange<Double> = 0.01...0.01
    var focusModes: [FocusChoice] = []
    var exposureModes: [ExposureChoice] = []
    var balanceModes: [BalanceChoice] = []
    var flashes: [FlashChoice] = [.off]
    var resolutions: [String] = []

    func resolved(_ mode: PhotoMode) -> PhotoMode {
        switch mode {
        case .natural, .raw, .rawNatural: return bayer ? mode : .standard
        case .proRAW: return proRAW ? mode : .standard
        case .standard: return .standard
        }
    }

    func formatLabel(_ mode: PhotoMode, format: ExportFormat) -> String {
        let output = (format == .heif && !heif ? ExportFormat.jpeg : format).label
        switch resolved(mode) {
        case .natural: return "Bayer → " + output
        case .raw: return "Bayer-DNG"
        case .rawNatural: return "Bayer-DNG + " + output
        case .proRAW: return "ProRAW-DNG"
        case .standard: return "Apple · " + output
        }
    }
}

extension Double {
    func cameraBounded(to bounds: ClosedRange<Double>) -> Double {
        guard isFinite else { return bounds.lowerBound }
        return min(max(self, bounds.lowerBound), bounds.upperBound)
    }
}

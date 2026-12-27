import AVFoundation
import Combine
import Photos
import UIKit

@MainActor
final class CameraModel: ObservableObject {
    private let hardware = CameraSession()
    private let saver: any PhotoSaving
    private let mock: Bool
    private let denied: Bool
    private var generation = 0
    private var rotation: AVCaptureDevice.RotationCoordinator?
    @Published private(set) var lenses: [CameraLens] = []
    @Published private(set) var caps = CameraCaps()
    @Published private(set) var selectedLensID = ""
    @Published private(set) var activeDevice: AVCaptureDevice?
    @Published private(set) var isReady = false
    @Published private(set) var hasDeniedAccess = false
    @Published private(set) var thumbnail: UIImage?
    @Published var message = ""
    var session: AVCaptureSession { hardware.session }
    var previewSession: AVCaptureSession? { mock ? nil : hardware.session }

    init(mock: Bool, denied: Bool, saver: any PhotoSaving = PhotoPipeline()) {
        self.mock = mock
        self.denied = denied
        self.saver = saver
    }

    func start(lens: String, controls: CameraControls) async {
        generation += 1
        let ticket = generation
        isReady = false
        hasDeniedAccess = false
        message = ""
        if mock {
            if denied { hasDeniedAccess = true; message = "Kamerazugriff in den Einstellungen erlauben."; return }
            lenses = [.init(id: "mock-wide", label: "1×", isFront: false), .init(id: "mock-front", label: "Front", isFront: true)]
            selectedLensID = lens == "mock-front" ? lens : "mock-wide"
            caps = CameraCaps(bayer: selectedLensID == "mock-wide", proRAW: false, heif: true, evRange: -3...3,
                              isoRange: 25...1600, shutterRange: 0.0001...1, focusModes: FocusChoice.allCases,
                              exposureModes: ExposureChoice.allCases, balanceModes: BalanceChoice.allCases,
                              flashes: [.off], resolutions: ["4032 × 3024"])
            isReady = true
            return
        }
        let authorization = AVCaptureDevice.authorizationStatus(for: .video)
        let authorized: Bool
        if authorization == .notDetermined {
            authorized = await AVCaptureDevice.requestAccess(for: .video)
        } else {
            authorized = authorization == .authorized
        }
        guard generation == ticket else { return }
        guard authorized else { hasDeniedAccess = true; message = "Kamerazugriff in den Einstellungen erlauben."; return }
        do {
            let config = try await hardware.configure(id: lens, controls: controls)
            guard generation == ticket else { return }
            caps = config.caps
            lenses = config.lenses
            activeDevice = config.device
            rotation = .init(device: config.device, previewLayer: nil)
            selectedLensID = config.device.uniqueID
            isReady = true
        } catch { if generation == ticket { message = error.localizedDescription } }
    }

    func stop() {
        generation += 1
        isReady = false
        if !mock { hardware.stop() }
    }

    func apply(_ value: CameraControls) {
        guard isReady, !mock else { return }
        hardware.apply(value) { error in Task { @MainActor in self.message = error.localizedDescription } }
    }
    func focus(at point: CGPoint) {
        guard isReady, !mock else { return }
        hardware.focus(point) { error in Task { @MainActor in self.message = error.localizedDescription } }
    }
    func authorizeSave() async throws {
        if mock { return }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw CameraIssue("Zum Speichern unter Einstellungen → Apps → GymCam den Zugriff zum Hinzufügen von Fotos erlauben.")
        }
    }

    func capture(_ request: ShotRequest) async throws -> String {
        guard isReady else { throw CameraIssue("Kamerasitzung unterbrochen.") }
        if mock { return "Testaufnahme" }
        let disk = try FileManager.default.temporaryDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        if let free = disk.volumeAvailableCapacityForImportantUsage, free < 150_000_000 {
            throw CameraIssue("Zu wenig Speicher. Bitte Platz für die nächste Aufnahme schaffen.")
        }
        let file = try await hardware.shoot(request, angle: rotation?.videoRotationAngleForHorizonLevelCapture ?? 90)
        let result = try await saver.save(file, request: request)
        thumbnail = result.thumbnail.map { UIImage(cgImage: $0) }
        return result.label
    }
}

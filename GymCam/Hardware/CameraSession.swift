import AVFoundation
import ImageIO
import UniformTypeIdentifiers

struct CameraIssue: LocalizedError {
    let errorDescription: String?
    init(_ text: String) { errorDescription = text }
}

struct CameraConfiguration {
    let device: AVCaptureDevice
    let lenses: [CameraLens]
    let caps: CameraCaps
}

struct CapturedFile {
    let data: Data
    let date: Date
    let mode: PhotoMode
    let format: ExportFormat
}

/// All mutations of the session, its capture output and device settings use this queue.
final class CameraSession {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "GymCam.camera", qos: .userInitiated)
    private let output = AVCapturePhotoOutput()
    private static let canEncodeHEIF = (CGImageDestinationCopyTypeIdentifiers() as? [String])?.contains(UTType.heic.identifier) == true
    private var input: AVCaptureDeviceInput?
    private var applied: CameraControls?
    private var delegate: StillDelegate?
    private var wantsStop = false

    func configure(id: String, controls: CameraControls) async throws -> CameraConfiguration {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with: Result { try self.configureOnQueue(id: id, controls: controls) })
            }
        }
    }

    private func configureOnQueue(id: String, controls: CameraControls) throws -> CameraConfiguration {
        wantsStop = false
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .builtInUltraWideCamera, .builtInTelephotoCamera,
                          .builtInTrueDepthCamera, .builtInDualCamera, .builtInDualWideCamera, .builtInTripleCamera],
            mediaType: .video, position: .unspecified)
        let devices = discovery.devices
        let wide = devices.first { $0.deviceType == .builtInWideAngleCamera && $0.position == .back }
        guard let device = devices.first(where: { $0.uniqueID == id }) ?? wide ?? devices.first else {
            throw CameraIssue("Keine kompatible Kamera gefunden.")
        }
        guard delegate == nil || device.uniqueID == input?.device.uniqueID else {
            throw CameraIssue("Die Kamera schließt gerade eine Aufnahme ab.")
        }
        if input?.device.uniqueID != device.uniqueID || !session.outputs.contains(output) {
            let nextInput = try AVCaptureDeviceInput(device: device)
            session.beginConfiguration()
            do {
                defer { session.commitConfiguration() }
                if session.canSetSessionPreset(.photo) { session.sessionPreset = .photo }
                if let input { session.removeInput(input) }
                guard session.canAddInput(nextInput) else {
                    if let input, session.canAddInput(input) { session.addInput(input) }
                    throw CameraIssue("Dieses Objektiv lässt sich nicht aktivieren.")
                }
                session.addInput(nextInput)
                input = nextInput
                applied = nil
                if !session.outputs.contains(output) {
                    guard session.canAddOutput(output) else { throw CameraIssue("Fotoausgabe nicht verfügbar.") }
                    session.addOutput(output)
                }
                if output.isAppleProRAWSupported { output.isAppleProRAWEnabled = true }
                // Prefer a roughly 12 MP ceiling for predictable RAW memory and series latency.
                let sizes = device.activeFormat.supportedMaxPhotoDimensions.sorted {
                    abs(Int64($0.width) * Int64($0.height) - 12_000_000)
                      < abs(Int64($1.width) * Int64($1.height) - 12_000_000)
                }
                if let size = sizes.first { output.maxPhotoDimensions = size }
            }
        }
        let caps = capabilities(device)
        try applyOnQueue(controls, device: device, caps: caps)
        if !session.isRunning { session.startRunning() }
        guard session.isRunning && !session.isInterrupted else {
            throw CameraIssue("Die Kamera ist unterbrochen oder wird von einer anderen App verwendet.")
        }
        let lenses = devices.map { camera in
            CameraLens(id: camera.uniqueID, label: Self.lensName(camera, wide: wide), isFront: camera.position == .front)
        }
        return CameraConfiguration(device: device, lenses: lenses, caps: caps)
    }

    private static func lensName(_ device: AVCaptureDevice, wide: AVCaptureDevice?) -> String {
        if device.isVirtualDevice { return device.localizedName + " (Auto)" }
        if device.position == .front {
            return device.deviceType == .builtInTrueDepthCamera ? "Front · TrueDepth" : "Front"
        }
        if device.deviceType == .builtInWideAngleCamera { return "1×" }
        guard let wide else { return device.localizedName }
        let mainAngle = Double(wide.activeFormat.videoFieldOfView) * .pi / 360
        let angle = Double(device.activeFormat.videoFieldOfView) * .pi / 360
        guard angle > 0, mainAngle > 0 else { return device.localizedName }
        let ratio = tan(mainAngle) / tan(angle)
        return String(format: "≈%.1f×", locale: Locale(identifier: "de_DE"), ratio)
    }

    private func capabilities(_ device: AVCaptureDevice) -> CameraCaps {
        let formats = output.availableRawPhotoPixelFormatTypes
        let format = device.activeFormat
        var caps = CameraCaps()
        caps.bayer = formats.contains(where: AVCapturePhotoOutput.isBayerRAWPixelFormat)
        caps.proRAW = formats.contains(where: AVCapturePhotoOutput.isAppleProRAWPixelFormat)
        caps.heif = output.availablePhotoCodecTypes.contains(.hevc) && Self.canEncodeHEIF
        caps.evRange = Double(max(-3, device.minExposureTargetBias))...Double(min(3, device.maxExposureTargetBias))
        caps.isoRange = Double(format.minISO)...Double(format.maxISO)
        caps.shutterRange = format.minExposureDuration.seconds...format.maxExposureDuration.seconds
        caps.focusModes = FocusChoice.allCases.filter { mode in
            switch mode {
            case .manual: return device.isLockingFocusWithCustomLensPositionSupported && device.isFocusModeSupported(.locked)
            case .locked: return device.isFocusModeSupported(.locked)
            case .continuous: return device.isFocusModeSupported(.continuousAutoFocus)
            case .auto: return device.isFocusModeSupported(.autoFocus)
            }
        }
        caps.exposureModes = ExposureChoice.allCases.filter { mode in
            switch mode {
            case .auto: return device.isExposureModeSupported(.continuousAutoExposure) || device.isExposureModeSupported(.autoExpose)
            case .locked: return device.isExposureModeSupported(.locked)
            case .manual: return device.isExposureModeSupported(.custom)
            }
        }
        caps.balanceModes = BalanceChoice.allCases.filter { mode in
            switch mode {
            case .auto: return device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) || device.isWhiteBalanceModeSupported(.autoWhiteBalance)
            case .locked: return device.isWhiteBalanceModeSupported(.locked)
            case .manual: return device.isLockingWhiteBalanceWithCustomDeviceGainsSupported && device.isWhiteBalanceModeSupported(.locked)
            }
        }
        caps.flashes = FlashChoice.allCases.filter { output.supportedFlashModes.contains($0.avMode) }
        caps.resolutions = format.supportedMaxPhotoDimensions.map { "\($0.width) × \($0.height)" }
        return caps
    }

    func stop() {
        queue.async {
            self.wantsStop = true
            if self.delegate == nil && self.session.isRunning { self.session.stopRunning() }
        }
    }

    func apply(_ controls: CameraControls, error: @escaping (Error) -> Void) {
        queue.async {
            guard let device = self.input?.device, !self.wantsStop else { return }
            do { try self.applyOnQueue(controls, device: device, caps: self.capabilities(device)) }
            catch let failure { error(failure) }
        }
    }

    private func applyOnQueue(_ requested: CameraControls, device: AVCaptureDevice, caps: CameraCaps) throws {
        let controls = requested.adapted(to: caps)
        guard applied != controls else { return }
        try device.lockForConfiguration()
        defer { device.unlockForConfiguration() }
        if applied?.focus != controls.focus || (controls.focus == .manual && applied?.lensPosition != controls.lensPosition) {
            switch controls.focus {
            case .continuous where caps.focusModes.contains(.continuous): device.focusMode = .continuousAutoFocus
            case .auto where caps.focusModes.contains(.auto): device.focusMode = .autoFocus
            case .locked where caps.focusModes.contains(.locked): device.focusMode = .locked
            case .manual where caps.focusModes.contains(.manual):
                device.setFocusModeLocked(lensPosition: Float(controls.lensPosition), completionHandler: nil)
            default: break
            }
        }
        if controls.exposure == .manual && caps.exposureModes.contains(.manual) {
            if applied?.exposure != .manual || applied?.iso != controls.iso || applied?.shutter != controls.shutter {
                var duration = CMTime(seconds: controls.shutter, preferredTimescale: 1_000_000_000)
                let format = device.activeFormat
                if CMTimeCompare(duration, format.minExposureDuration) < 0 { duration = format.minExposureDuration }
                if CMTimeCompare(duration, format.maxExposureDuration) > 0 { duration = format.maxExposureDuration }
                device.setExposureModeCustom(duration: duration, iso: Float(controls.iso), completionHandler: nil)
            }
        } else {
            if applied?.exposure != controls.exposure {
                if controls.exposure == .auto && caps.exposureModes.contains(.auto) {
                    device.exposureMode = device.isExposureModeSupported(.continuousAutoExposure) ? .continuousAutoExposure : .autoExpose
                } else if caps.exposureModes.contains(.locked) { device.exposureMode = .locked }
            }
            if applied?.ev != controls.ev || applied?.exposure != controls.exposure {
                device.setExposureTargetBias(Float(controls.ev), completionHandler: nil)
            }
        }
        if applied?.balance != controls.balance || (controls.balance == .manual && applied?.kelvin != controls.kelvin) {
            switch controls.balance {
            case .auto where caps.balanceModes.contains(.auto):
                device.whiteBalanceMode = device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) ? .continuousAutoWhiteBalance : .autoWhiteBalance
            case .locked where caps.balanceModes.contains(.locked): device.whiteBalanceMode = .locked
            case .manual where caps.balanceModes.contains(.manual):
                var gains = device.deviceWhiteBalanceGains(for: .init(temperature: Float(controls.kelvin), tint: 0))
                let limit = device.maxWhiteBalanceGain
                gains.redGain = min(limit, max(1, gains.redGain))
                gains.greenGain = min(limit, max(1, gains.greenGain))
                gains.blueGain = min(limit, max(1, gains.blueGain))
                device.setWhiteBalanceModeLocked(with: gains, completionHandler: nil)
            default: break
            }
        }
        applied = controls
    }

    func focus(_ point: CGPoint, error: @escaping (Error) -> Void) {
        queue.async {
            guard let device = self.input?.device, !self.wantsStop else { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                let focus = self.applied?.focus
                if focus != .manual, focus != .locked, device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = point
                    if focus == .continuous && device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
                    else if device.isFocusModeSupported(.autoFocus) { device.focusMode = .autoFocus }
                }
                if self.applied?.exposure == .auto, device.isExposurePointOfInterestSupported,
                   device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposurePointOfInterest = point
                    device.exposureMode = .continuousAutoExposure
                }
            } catch let failure { error(failure) }
        }
    }

    func shoot(_ request: ShotRequest, angle: CGFloat) async throws -> CapturedFile {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                do {
                    guard self.delegate == nil, !self.wantsStop, self.session.isRunning, !self.session.isInterrupted,
                          let device = self.input?.device else { throw CameraIssue("Kamera noch nicht aufnahmebereit.") }
                    let caps = self.capabilities(device)
                    let mode = caps.resolved(request.mode)
                    let format: ExportFormat = request.format == .heif && !caps.heif ? .jpeg : request.format
                    let settings: AVCapturePhotoSettings
                    if mode == .standard {
                        let codec: AVVideoCodecType = format == .heif ? .hevc : .jpeg
                        guard self.output.availablePhotoCodecTypes.contains(codec) else { throw CameraIssue("Kein kompatibles Fotoformat.") }
                        // Only the edited Standard path needs a second encoding.
                        let q = request.look == ImageLook() && request.aspect == .sensor ? request.quality.cameraBounded(to: 0.1...1) : 1
                        settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: codec, AVVideoQualityKey: q])
                    } else {
                        let raw = self.output.availableRawPhotoPixelFormatTypes.first {
                            mode == .proRAW ? AVCapturePhotoOutput.isAppleProRAWPixelFormat($0) : AVCapturePhotoOutput.isBayerRAWPixelFormat($0)
                        }
                        guard let raw else { throw CameraIssue("RAW ist für diese Kamera nicht mehr verfügbar.") }
                        settings = AVCapturePhotoSettings(rawPixelFormatType: raw)
                    }
                    if self.output.supportedFlashModes.contains(request.flash.avMode) { settings.flashMode = request.flash.avMode }
                    settings.maxPhotoDimensions = self.output.maxPhotoDimensions
                    settings.photoQualityPrioritization = mode == .proRAW && device.exposureMode == .continuousAutoExposure ? .balanced : .speed
                    if let connection = self.output.connection(with: .video), connection.isVideoRotationAngleSupported(angle) {
                        connection.videoRotationAngle = angle
                    }
                    let handler = StillDelegate(mode: mode, format: format) { result in
                        self.queue.async {
                            self.delegate = nil
                            if self.wantsStop && self.session.isRunning { self.session.stopRunning() }
                            continuation.resume(with: result)
                        }
                    }
                    self.delegate = handler
                    self.output.capturePhoto(with: settings, delegate: handler)
                } catch { continuation.resume(throwing: error) }
            }
        }
    }
}

private extension FlashChoice {
    var avMode: AVCaptureDevice.FlashMode { [.off: .off, .auto: .auto, .on: .on][self]! }
}

private final class StillDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    private let mode: PhotoMode
    private let format: ExportFormat
    private var date = Date()
    private var result: Result<CapturedFile, Error> = .failure(CameraIssue("Keine Fotodaten empfangen."))
    private let finish: (Result<CapturedFile, Error>) -> Void

    init(mode: PhotoMode, format: ExportFormat, finish: @escaping (Result<CapturedFile, Error>) -> Void) {
        self.mode = mode
        self.format = format
        self.finish = finish
    }

    func photoOutput(_ output: AVCapturePhotoOutput, willCapturePhotoFor resolvedSettings: AVCaptureResolvedPhotoSettings) {
        date = Date()
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        result = Result {
            if let error { throw error }
            guard let data = photo.fileDataRepresentation(), !data.isEmpty, photo.isRawPhoto == (mode != .standard) else {
                throw CameraIssue("Die Kamera lieferte keine passenden Bilddaten.")
            }
            return CapturedFile(data: data, date: date, mode: mode, format: format)
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        if let error { finish(.failure(error)) } else { finish(result) }
    }
}

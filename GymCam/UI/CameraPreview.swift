import AVFoundation
import AVKit
import SwiftUI
import UIKit

/// Layer coordinates and sensor coordinates differ after rotation, mirroring and cropping.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession?
    let device: AVCaptureDevice?
    let remoteEnabled: Bool
    let onShutter: () -> Void
    let onFocus: (CGPoint, CGPoint) -> Void
    let onDrag: (CGFloat, Bool) -> Void

    func makeUIView(context: Context) -> PreviewSurface {
        let surface = PreviewSurface()
        surface.preview.videoGravity = .resizeAspectFill
        surface.preview.session = session
        return surface
    }

    func updateUIView(_ surface: PreviewSurface, context: Context) {
        surface.configure(device: device, remoteEnabled: remoteEnabled)
        surface.onShutter = onShutter
        surface.onFocus = onFocus
        surface.onDrag = onDrag
    }
}

final class PreviewSurface: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    var onShutter: () -> Void = {}
    var onFocus: (CGPoint, CGPoint) -> Void = { _, _ in }
    var onDrag: (CGFloat, Bool) -> Void = { _, _ in }

    private var rotation: AVCaptureDevice.RotationCoordinator?
    private var observation: NSKeyValueObservation?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        let tap = UITapGestureRecognizer(target: self, action: #selector(focus(_:)))
        let drag = UIPanGestureRecognizer(target: self, action: #selector(adjust(_:)))
        drag.maximumNumberOfTouches = 1
        tap.require(toFail: drag)
        addGestureRecognizer(tap)
        addGestureRecognizer(drag)
        if #available(iOS 17.2, *) {
            let interaction = AVCaptureEventInteraction { [weak self] event in
                if event.phase == .ended { self?.onShutter() }
            }
            interaction.isEnabled = false
            addInteraction(interaction)
        }
    }

    required init?(coder: NSCoder) { nil }

    func configure(device: AVCaptureDevice?, remoteEnabled: Bool) {
        if #available(iOS 17.2, *) {
            interactions.compactMap { $0 as? AVCaptureEventInteraction }.first?.isEnabled = remoteEnabled
        }
        guard rotation?.device !== device else { return }
        observation = nil
        rotation = device.map { AVCaptureDevice.RotationCoordinator(device: $0, previewLayer: preview) }
        observation = rotation?.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.initial, .new]) { [weak self] coordinator, _ in
            let angle = coordinator.videoRotationAngleForHorizonLevelPreview
            DispatchQueue.main.async {
                guard let connection = self?.preview.connection, connection.isVideoRotationAngleSupported(angle) else { return }
                connection.videoRotationAngle = angle
            }
        }
    }

    @objc private func focus(_ tap: UITapGestureRecognizer) {
        let location = tap.location(in: self)
        onFocus(location, preview.captureDevicePointConverted(fromLayerPoint: location))
    }

    @objc private func adjust(_ pan: UIPanGestureRecognizer) {
        let finished = [.ended, .cancelled, .failed].contains(pan.state)
        onDrag(pan.translation(in: self).y, finished)
    }
}

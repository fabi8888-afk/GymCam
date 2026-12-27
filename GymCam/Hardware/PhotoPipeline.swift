import CoreImage
import ImageIO
import Photos
import UniformTypeIdentifiers

struct ExportPlan: Equatable {
    let dng: Bool
    let developed: Bool

    init(mode: PhotoMode, request: ShotRequest) {
        dng = mode == .raw || mode == .rawNatural || mode == .proRAW || (mode == .natural && request.keepDNG)
        developed = mode == .standard || mode == .natural || mode == .rawNatural || request.rawPreview
    }
}

struct PhotoReceipt {
    let label: String
    let thumbnail: CGImage?
}

protocol PhotoSaving {
    func save(_ file: CapturedFile, request: ShotRequest) async throws -> PhotoReceipt
}

actor PhotoPipeline: PhotoSaving {
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let space = CGColorSpace(name: CGColorSpace.sRGB)!

    func save(_ file: CapturedFile, request: ShotRequest) async throws -> PhotoReceipt {
        let plan = ExportPlan(mode: file.mode, request: request)
        var resources: [(String, Data)] = []
        if plan.developed {
            let bytes = try autoreleasepool { try develop(file, request) }
            resources.append((file.format.suffix, bytes))
        }
        if plan.dng { resources.append(("dng", file.data)) }
        let outputs = resources
        let stem = "GymCam-" + UUID().uuidString
        try await PHPhotoLibrary.shared().performChanges {
            for (ext, data) in outputs {
                let asset = PHAssetCreationRequest.forAsset()
                asset.creationDate = file.date
                let options = PHAssetResourceCreationOptions()
                options.originalFilename = stem + "." + ext
                asset.addResource(with: .photo, data: data, options: options)
            }
        }
        let source = CGImageSourceCreateWithData(outputs[0].1 as CFData, nil)
        let thumbnail = source.flatMap {
            CGImageSourceCreateThumbnailAtIndex($0, 0, [
                kCGImageSourceCreateThumbnailFromImageIfAbsent: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 720
            ] as CFDictionary)
        }
        return PhotoReceipt(label: outputs.map { $0.0.uppercased() }.joined(separator: " + "), thumbnail: thumbnail)
    }

    func develop(_ file: CapturedFile, _ r: ShotRequest) throws -> Data {
        if file.mode == .standard && r.look == ImageLook() && r.aspect == .sensor { return file.data }
        let input: CIImage?
        if file.mode == .standard {
            input = CIImage(data: file.data, options: [.applyOrientationProperty: true])
        } else {
            guard let raw = CIRAWFilter(imageData: file.data, identifierHint: nil) else {
                throw CameraIssue("Der RAW-Decoder kann diese DNG-Datei nicht öffnen.")
            }
            raw.boostAmount = 0
            raw.boostShadowAmount = 0
            if raw.isLocalToneMapSupported { raw.localToneMapAmount = 0 }
            if raw.isContrastSupported { raw.contrastAmount = 0 }
            if raw.isDetailSupported { raw.detailAmount = 0 }
            if raw.isSharpnessSupported { raw.sharpnessAmount = 0 }
            if raw.isLuminanceNoiseReductionSupported { raw.luminanceNoiseReductionAmount = 0 }
            if raw.isColorNoiseReductionSupported { raw.colorNoiseReductionAmount = 0 }
            input = raw.outputImage
        }
        guard let input else { throw CameraIssue("Bildentwicklung fehlgeschlagen.") }
        let image = Self.adjust(input, look: r.look)
        let rect = Self.crop(input.extent, to: r.aspect)
        guard let pixels = context.createCGImage(image, from: rect, format: .RGBA8, colorSpace: space) else {
            throw CameraIssue("Für die Bildentwicklung fehlen Ressourcen.")
        }
        let bytes = NSMutableData()
        let type = file.format == .heif ? UTType.heic : UTType.jpeg
        guard let destination = CGImageDestinationCreateWithData(bytes, type.identifier as CFString, 1, nil) else {
            throw CameraIssue("Bildencoder nicht verfügbar.")
        }
        var meta: [CFString: Any] = [kCGImagePropertyOrientation: 1,
            kCGImageDestinationLossyCompressionQuality: r.quality.cameraBounded(to: 0.1...1)]
        if let source = CGImageSourceCreateWithData(file.data as CFData, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            var exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
            exif[kCGImagePropertyExifPixelXDimension] = pixels.width
            exif[kCGImagePropertyExifPixelYDimension] = pixels.height
            meta[kCGImagePropertyExifDictionary] = exif
            if let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
                meta[kCGImagePropertyTIFFDictionary] = tiff.filter {
                    [kCGImagePropertyTIFFMake, kCGImagePropertyTIFFModel, kCGImagePropertyTIFFDateTime].contains($0.key)
                }
            }
        }
        CGImageDestinationAddImage(destination, pixels, meta as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw CameraIssue("Bildexport fehlgeschlagen.") }
        return bytes as Data
    }

    static func crop(_ rect: CGRect, to aspect: FrameAspect) -> CGRect {
        guard aspect != .sensor else { return rect }
        let ratio: CGFloat = aspect == .square ? 1 : (rect.width >= rect.height ? 16.0/9 : 9.0/16)
        let width = floor(min(rect.width, rect.height * ratio))
        let height = floor(width / ratio)
        return CGRect(x: floor(rect.midX - width/2), y: floor(rect.midY - height/2), width: width, height: height)
    }

    static func adjust(_ input: CIImage, look: ImageLook) -> CIImage {
        var image = input
        if look.exposure != 0 { image = image.applyingFilter("CIExposureAdjust", parameters: ["inputEV": look.exposure]) }
        if look.temperature != 0 {
            image = image.applyingFilter("CITemperatureAndTint", parameters: [
                "inputNeutral": CIVector(x: 6500, y: 0), "inputTargetNeutral": CIVector(x: 6500 + look.temperature, y: 0)])
        }
        if look.contrast != 1 || look.saturation != 1 {
            image = image.applyingFilter("CIColorControls", parameters: ["inputContrast": look.contrast, "inputSaturation": look.saturation])
        }
        if look.shadows != 0 || look.highlights != 0 || look.whitePoint != 0 || look.blackPoint != 0 {
            let heights = [look.blackPoint, 0.25 + 0.4 * look.shadows, 0.5, 0.75 + 0.4 * look.highlights, 1 + look.whitePoint]
            var params: [String: Any] = [:]
            for (i, y) in heights.enumerated() { params["inputPoint\(i)"] = CIVector(x: Double(i)/4, y: y) }
            image = image.applyingFilter("CIToneCurve", parameters: params)
        }
        if look.noise > 0 { image = image.applyingFilter("CINoiseReduction", parameters: ["inputNoiseLevel": look.noise * 0.05, "inputSharpness": 0]) }
        if look.clarity > 0 { image = image.applyingFilter("CIUnsharpMask", parameters: ["inputRadius": 12, "inputIntensity": look.clarity]) }
        if look.sharpness > 0 { image = image.applyingFilter("CISharpenLuminance", parameters: ["inputSharpness": look.sharpness]) }
        return image.cropped(to: input.extent)
    }
}

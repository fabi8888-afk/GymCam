import XCTest
import CoreImage
import ImageIO
import UniformTypeIdentifiers
@testable import GymCam

final class GymCamTests: XCTestCase {
    func testStandardExportReusesOriginalAndEncodesEditedJPEG() async throws {
        let context = CIContext()
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let chart = CIImage(color: CIColor(red: 0.3, green: 0.2, blue: 0.1))
            .cropped(to: CGRect(x: 0, y: 0, width: 120, height: 80))
        let source = try XCTUnwrap(context.jpegRepresentation(of: chart, colorSpace: space, options: [:]))
        let file = CapturedFile(data: source, date: Date(), mode: .standard, format: .jpeg)
        let pipeline = PhotoPipeline()
        var request = ShotRequest(mode: .standard, format: .jpeg)
        let untouched = try await pipeline.develop(file, request)
        XCTAssertEqual(untouched, source)
        request.aspect = .square
        let encoded = try await pipeline.develop(file, request)
        let decoded = try XCTUnwrap(CGImageSourceCreateWithData(encoded as CFData, nil))
        let pixels = try XCTUnwrap(CGImageSourceCreateImageAtIndex(decoded, 0, nil))
        XCTAssertEqual(pixels.width, 80)
        XCTAssertEqual(pixels.height, 80)
        XCTAssertEqual(CGImageSourceGetType(decoded) as String?, UTType.jpeg.identifier)
    }

    func testIntervalCountsOnlySavedShotsAndSkipsMissedDeadlines() {
        var machine = CaptureSequence()
        machine.start(.init(delay: 10, spacing: 3, target: 2), now: 0)
        XCTAssertFalse(machine.claimIfDue(now: 9))
        XCTAssertEqual(machine.status.secondsLeft, 1)
        XCTAssertTrue(machine.claimIfDue(now: 10))
        XCTAssertFalse(machine.claimIfDue(now: 14))
        machine.saved(now: 15)
        XCTAssertEqual(machine.status.lateBy, 2)
        XCTAssertEqual(machine.status.completed, 1)
        XCTAssertTrue(machine.claimIfDue(now: 15))
        machine.saved(now: 16)
        XCTAssertEqual(machine.status.completed, 2)
        XCTAssertEqual(machine.status.phase, .idle)
    }

    func testPauseFreezesCountdownAndCancelDuringSaveDrains() {
        var machine = CaptureSequence()
        machine.start(.init(delay: 5, spacing: 1, target: nil), now: 0)
        machine.pause(now: 2)
        XCTAssertFalse(machine.claimIfDue(now: 100))
        machine.resume(now: 100)
        XCTAssertFalse(machine.claimIfDue(now: 102))
        XCTAssertTrue(machine.claimIfDue(now: 103))
        machine.cancel()
        XCTAssertEqual(machine.status.phase, .stopping)
        machine.start(.init(delay: 0, spacing: 1, target: 8), now: 105)
        XCTAssertNil(machine.status.target)
        machine.saved(now: 106)
        XCTAssertEqual(machine.status.phase, .idle)
        XCTAssertEqual(machine.status.completed, 1)
    }

    func testFailureAndEarlyCancelDoNotCount() {
        var machine = CaptureSequence()
        let plan = SequencePlan(delay: 0, spacing: 1, target: 1)
        machine.start(plan, now: 0)
        machine.cancel()
        XCTAssertFalse(machine.claimIfDue(now: 2))
        machine.start(plan, now: 3)
        XCTAssertTrue(machine.claimIfDue(now: 3))
        machine.failed()
        XCTAssertEqual(machine.status, RunStatus(phase: .idle, target: 1))
    }

    func testSettingsAndPresetsRoundTrip() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = CameraStore(defaults: defaults)
        var s = AppSettings()
        s.drive = .interval
        s.unlimited = true
        s.delay = 15
        s.look.shadows = -0.15
        s.lensID = "wide"
        let p = CameraPreset("Stativ", from: s)
        store.save([p], key: "p")
        store.save(s, key: "s")
        XCTAssertEqual(store.load(AppSettings.self, key: "s"), s)
        var restored = AppSettings()
        try XCTUnwrap(store.load([CameraPreset].self, key: "p")?.first).apply(to: &restored)
        XCTAssertEqual(restored.lensID, "wide")
        XCTAssertEqual(restored.look.shadows, -0.15)
        XCTAssertEqual(restored.activePresetID, p.id)
        XCTAssertEqual(s.plan, SequencePlan(delay: 15, spacing: 3, target: nil))
        s.drive = .timer
        s.timer = 45
        XCTAssertEqual(s.plan, SequencePlan(delay: 45, spacing: 0, target: 1))
    }

    func testMockCapabilitiesAndControls() async {
        let camera = await CameraModel(mock: true, denied: false)
        await camera.start(lens: "mock-wide", controls: .init())
        let wide = await camera.caps
        XCTAssertEqual(wide.resolved(.natural), .natural)
        XCTAssertEqual(wide.resolved(.proRAW), .standard)
        var controls = CameraControls()
        controls.ev = -7
        controls.iso = 10000
        XCTAssertEqual(controls.adapted(to: wide).ev, -3)
        XCTAssertEqual(controls.adapted(to: wide).iso, 1600)
        await camera.start(lens: "mock-front", controls: controls)
        let front = await camera.caps
        XCTAssertEqual(front.resolved(.rawNatural), .standard)
        XCTAssertEqual(front.formatLabel(.natural, format: .jpeg), "Apple · JPEG")
    }

    func testExportSelectionOrientationAndNeutralLook() {
        var r = ShotRequest()
        XCTAssertFalse(ExportPlan(mode: .natural, request: r).dng)
        XCTAssertTrue(ExportPlan(mode: .rawNatural, request: r).developed)
        XCTAssertFalse(ExportPlan(mode: .raw, request: r).developed)
        r.keepDNG = true
        XCTAssertTrue(ExportPlan(mode: .natural, request: r).dng)
        XCTAssertFalse(ExportPlan(mode: .standard, request: r).dng)
        XCTAssertEqual(PhotoPipeline.crop(CGRect(x: 0, y: 0, width: 300, height: 400), to: .square),
                       CGRect(x: 0, y: 50, width: 300, height: 300))
        let input = CIImage(color: CIColor(red: 0.4, green: 0.5, blue: 0.6)).cropped(to: CGRect(x: 0, y: 0, width: 2, height: 2))
        let ctx = CIContext()
        func bytes(_ image: CIImage) -> [UInt8] {
            var out = [UInt8](repeating: 0, count: 16)
            out.withUnsafeMutableBytes { buffer in
                ctx.render(image, toBitmap: buffer.baseAddress!, rowBytes: 8, bounds: input.extent,
                           format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
            }
            return out
        }
        XCTAssertEqual(bytes(input), bytes(PhotoPipeline.adjust(input, look: ImageLook())))
        var dark = ImageLook()
        dark.exposure = -1
        XCTAssertLessThan(bytes(PhotoPipeline.adjust(input, look: dark))[0], bytes(input)[0])
    }
}

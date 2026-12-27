import Foundation

enum DriveMode: String, Codable, CaseIterable {
    case single, timer, interval, burst
}

/// All times are seconds. The caller supplies elapsed, monotonic time.
struct SequencePlan: Equatable {
    let delay: Double
    let spacing: Double
    let target: Int?

    init(delay: Double, spacing: Double, target: Int?) {
        self.delay = delay.isFinite ? max(0, delay) : 0
        self.spacing = spacing.isFinite ? max(0, spacing) : 0
        self.target = target.map { max(1, $0) }
    }
}

enum RunPhase: Equatable {
    case idle, countdown, capturing, paused, stopping
}

struct RunStatus: Equatable {
    var phase: RunPhase = .idle
    var completed = 0
    var target: Int?
    var secondsLeft = 0
    var lateBy = 0.0
    var isActive: Bool { phase != .idle }
}

/// A claim reserves one exposure until the caller reports the PhotoKit result.
/// A deadline missed during development or saving never accumulates extra shots.
struct CaptureSequence {
    private(set) var status = RunStatus()
    private var plan: SequencePlan?
    private var deadline = 0.0
    private var pausedAt: Double?
    private var inFlight = false

    mutating func start(_ plan: SequencePlan, now: Double) {
        guard !status.isActive else { return }
        self.plan = plan
        status = RunStatus(phase: .countdown, target: plan.target)
        deadline = now + plan.delay
        refreshCountdown(now: now)
    }

    mutating func claimIfDue(now: Double) -> Bool {
        guard status.phase == .countdown, !inFlight, let plan else { return false }
        refreshCountdown(now: now)
        guard now >= deadline else { return false }
        inFlight = true
        status.phase = .capturing
        deadline = now + plan.spacing
        return true
    }

    mutating func saved(now: Double) {
        guard inFlight else { return }
        inFlight = false
        status.completed += 1
        if status.phase == .stopping || status.target == status.completed {
            finish()
            return
        }
        let effectiveNow = pausedAt ?? now
        status.lateBy = max(0, effectiveNow - deadline)
        if pausedAt == nil { status.phase = .countdown }
        refreshCountdown(now: effectiveNow)
    }

    mutating func pause(now: Double) {
        guard status.phase == .countdown || status.phase == .capturing else { return }
        pausedAt = now
        status.phase = .paused
        refreshCountdown(now: now)
    }

    mutating func resume(now: Double) {
        guard status.phase == .paused, let pausedAt else { return }
        deadline += max(0, now - pausedAt)
        self.pausedAt = nil
        status.phase = inFlight ? .capturing : .countdown
        refreshCountdown(now: now)
    }

    mutating func cancel() {
        if inFlight {
            status.phase = .stopping
        } else {
            finish()
        }
    }

    mutating func failed() {
        finish()
    }

    private mutating func finish() {
        inFlight = false
        pausedAt = nil
        plan = nil
        status.phase = .idle
        status.secondsLeft = 0
    }

    private mutating func refreshCountdown(now: Double) {
        let seconds = ceil(max(0, deadline - now))
        status.secondsLeft = Int(exactly: seconds) ?? Int.max
    }
}

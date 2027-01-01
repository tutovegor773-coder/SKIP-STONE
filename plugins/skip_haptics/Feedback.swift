import CoreHaptics
import Foundation
import UIKit

/// All Core Haptics state, including reset/stop notifications, lives on this serial queue.
/// Never block a Godot frame on engine startup or interruption recovery.
@objc(SSFeedback)
public final class Feedback: NSObject {
    private let queue = DispatchQueue(label: "game.skipstone.feedback", qos: .userInteractive)
    private let supported = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    private var engine: CHHapticEngine?
    private var players: [CHHapticPatternPlayer] = []
    private let surfPeak: Float = 0.28
    private var surfPlayer: CHHapticAdvancedPatternPlayer?
    private var surfLevel: Float = 0
    private var surfSequence: UInt = 0
    private var active = false
    private var started = false

    @objc(setFeedbackActive:)
    public func setFeedbackActive(_ enabled: Bool) {
        queue.async {
            guard self.active != enabled else { return }
            self.active = enabled
            if enabled && self.supported {
                _ = try? self.prepare()
            } else {
                self.shutDown()
            }
        }
    }

    private func shutDown() {
        endSurf()
        players.removeAll()
        // The iOS 26 SDK exposes both callbacks as non-optional closures.
        engine?.stoppedHandler = { _ in }
        engine?.resetHandler = {}
        engine?.stop(completionHandler: nil)
        engine = nil
        started = false
    }

    private func prepare() throws -> CHHapticEngine {
        if engine == nil {
            let device = try CHHapticEngine()
            device.playsHapticsOnly = true
            device.isAutoShutdownEnabled = true
            device.stoppedHandler = { [weak self, weak device] _ in
                self?.queue.async { [weak self, weak device] in
                    guard let self, let device, self.engine === device else { return }
                    self.started = false
                    self.surfPlayer = nil
                    self.players.removeAll()
                }
            }
            device.resetHandler = { [weak self, weak device] in
                self?.queue.async { [weak self, weak device] in
                    guard let self, let device, self.engine === device else { return }
                    let restart = self.active && self.started
                    self.started = false
                    self.surfPlayer = nil
                    self.players.removeAll()
                    if restart { _ = try? self.prepare() }
                }
            }
            engine = device
        }
        guard let device = engine else { throw FeedbackError.unavailable }
        if !started {
            try device.start()
            started = true
        }
        return device
    }

    private enum FeedbackError: Error { case unavailable }

    // The control curve scales the event's fixed amplitude. Keep the hardware
    // ceiling on the event itself, independent of slider values and timing.
    private func surfCurve(from: Float, to: Float) -> CHHapticParameterCurve {
        CHHapticParameterCurve(
            parameterID: .hapticIntensityControl,
            controlPoints: [
                .init(relativeTime: 0, value: from / surfPeak),
                .init(relativeTime: 0.030, value: to / surfPeak)
            ],
            relativeTime: 0
        )
    }

    @objc(updateSurf:)
    public func updateSurf(_ intensity: Float) {
        guard supported else { return }
        guard intensity.isFinite, intensity > 0 else {
            stopSurf()
            return
        }
        let created = DispatchTime.now()
        queue.async {
            guard self.active, DispatchTime.now() < created + .milliseconds(90) else { return }
            do {
                let target = min(self.surfPeak, intensity)
                if let player = self.surfPlayer {
                    let change = self.surfCurve(from: self.surfLevel, to: target)
                    try player.scheduleParameterCurve(change, atTime: CHHapticTimeImmediate)
                } else {
                    let device = try self.prepare()
                    guard DispatchTime.now() < created + .milliseconds(90) else { return }
                    // One finite, non-looping event per glide. The game releases
                    // at four seconds or earlier. No transient fallback here.
                    let event = CHHapticEvent(
                        eventType: .hapticContinuous,
                        parameters: [
                            CHHapticEventParameter(parameterID: .hapticIntensity, value: self.surfPeak),
                            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.09)
                        ],
                        relativeTime: 0,
                        duration: 4.2
                    )
                    let onset = self.surfCurve(from: 0, to: target)
                    let pattern = try CHHapticPattern(events: [event], parameterCurves: [onset])
                    let player = try device.makeAdvancedPlayer(with: pattern)
                    try player.start(atTime: CHHapticTimeImmediate)
                    self.surfPlayer = player
                }
                self.surfLevel = target
                // Silence a stalled scene even if the last finger-up is lost.
                self.surfSequence &+= 1
                let sequence = self.surfSequence
                self.queue.asyncAfter(deadline: created + .milliseconds(250)) { [weak self] in
                    guard let self, self.surfSequence == sequence else { return }
                    self.endSurf()
                }
            } catch {
                self.endSurf()
            }
        }
    }

    @objc(stopSurf)
    public func stopSurf() {
        queue.async { self.endSurf() }
    }

    private func endSurf() {
        surfSequence &+= 1
        surfLevel = 0
        guard let player = surfPlayer else { return }
        surfPlayer = nil
        do {
            try player.stop(atTime: CHHapticTimeImmediate)
        } catch {
            try? player.cancel()
        }
    }

    @objc(pulse:sharpness:duration:count:)
    public func pulse(_ level: Float, sharpness: Float, duration: Double, count: Int) -> Bool {
        guard supported else { return false }  // Godot handles the system fallback.
        guard level.isFinite, sharpness.isFinite, duration.isFinite, level > 0 else { return true }
        let gain = min(level, 1)
        let width = min(max(duration, 0.01), 0.08)
        let created = DispatchTime.now()
        queue.async {
            guard self.active else { return }
            do {
                let device = try self.prepare()
                // Drop stale cues rather than replaying a series after an interruption.
                guard DispatchTime.now() < created + .milliseconds(90) else { return }
                let events: [CHHapticEvent] = (0..<min(max(1, count), 3)).map { i in
                    let amplitude = gain * powf(0.73, Float(i))
                    let tone = min(1, max(0, sharpness + Float(i) * 0.08))
                    return CHHapticEvent(
                        eventType: .hapticContinuous,
                        parameters: [
                            CHHapticEventParameter(parameterID: .hapticIntensity, value: amplitude),
                            CHHapticEventParameter(parameterID: .hapticSharpness, value: tone)
                        ],
                        relativeTime: Double(i) * (width + 0.029),
                        duration: width
                    )
                }
                let pattern = try CHHapticPattern(events: events, parameters: [])
                let player = try device.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
                if self.players.count == 6 { self.players.removeFirst() }
                self.players.append(player)
            } catch {
                self.shutDown()
                DispatchQueue.main.async {
                    guard UIApplication.shared.applicationState == .active,
                          DispatchTime.now() < created + .milliseconds(90) else { return }
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: CGFloat(gain))
                }
            }
        }
        return true
    }
}

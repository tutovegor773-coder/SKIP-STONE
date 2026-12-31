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
                    self.players.removeAll()
                }
            }
            device.resetHandler = { [weak self, weak device] in
                self?.queue.async { [weak self, weak device] in
                    guard let self, let device, self.engine === device else { return }
                    let restart = self.active && self.started
                    self.started = false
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

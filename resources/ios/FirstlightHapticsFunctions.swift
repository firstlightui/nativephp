import UIKit

enum FirstlightHapticsFunctions {
    /// `{"haptic": "success"}` or `{"impact": "medium", "intensity": 0.7}`.
    class Play: BridgeFunction {
        func execute(parameters: [String: Any]) throws -> [String: Any] {
            if let weight = parameters["impact"] as? String {
                guard let style = FirstlightHaptics.impactWeights[weight] else {
                    throw BridgeError.invalidParameters("unknown impact weight '\(weight)'")
                }
                let intensity = CGFloat((parameters["intensity"] as? NSNumber)?.doubleValue ?? 1)
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { FirstlightHaptics.shared.impact(style, intensity: intensity) }
                }
                return [:]
            }

            let name = parameters["haptic"] as? String ?? ""
            guard let haptic = FirstlightHaptic(rawValue: name) else {
                throw BridgeError.invalidParameters("unknown haptic '\(name)'")
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { FirstlightHaptics.shared.play(haptic) }
            }
            return [:]
        }
    }

    class IsEnabled: BridgeFunction {
        func execute(parameters: [String: Any]) throws -> [String: Any] {
            ["enabled": FirstlightHaptics.isEnabled]
        }
    }

    /// `{"enabled": false}` turns every Firstlight haptic off for this install.
    class SetEnabled: BridgeFunction {
        func execute(parameters: [String: Any]) throws -> [String: Any] {
            guard let enabled = parameters["enabled"] as? Bool else {
                throw BridgeError.invalidParameters("enabled must be a boolean")
            }
            FirstlightHaptics.setEnabled(enabled)
            return [:]
        }
    }
}

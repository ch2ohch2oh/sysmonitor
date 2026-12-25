import AppKit
import SwiftUI

enum WarningLevel: Sendable {
    case normal, elevated, critical

    /// Maps kern.memorystatus_vm_pressure_level: 1 normal, 2 warning, 4 critical.
    init?(memoryPressure: Int32) {
        switch memoryPressure {
        case 1: self = .normal
        case 2: self = .elevated
        case 4: self = .critical
        default: return nil
        }
    }

    init(diskPercentUsed percent: Double) {
        self = percent >= 95 ? .critical : percent >= 90 ? .elevated : .normal
    }

    /// Nil while normal, so the popup only mentions memory pressure when it needs attention.
    var pressureText: String? {
        switch self {
        case .normal: return nil
        case .elevated: return "High"
        case .critical: return "Critical"
        }
    }

    /// Nil while normal, so healthy readings stay monochrome.
    var color: Color? {
        switch self {
        case .normal: return nil
        case .elevated: return Self.adaptive(light: (0.72, 0.36, 0.0), dark: (1.0, 0.66, 0.25))
        case .critical: return Self.adaptive(light: (0.78, 0.14, 0.12), dark: (1.0, 0.45, 0.42))
        }
    }

    private static func adaptive(light: (Double, Double, Double), dark: (Double, Double, Double)) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let c = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }
}

import Foundation

enum MenuBarMetric: String, CaseIterable, Identifiable, Sendable {
    case cpu, memory, gpu

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cpu: return "CPU"
        case .memory: return "Memory"
        case .gpu: return "GPU"
        }
    }

    /// Short enough to leave room for the menu bar chart.
    var menuBarTitle: String { self == .memory ? "RAM" : title }
}

/// The order of the menu bar readings and which are shown. Hidden readings keep their place.
struct MenuBarLayout: Equatable, Sendable {
    private(set) var order: [MenuBarMetric] = [.cpu, .memory, .gpu]
    private(set) var shown: Set<MenuBarMetric> = [.cpu, .memory]

    var visible: [MenuBarMetric] { order.filter(shown.contains) }

    /// The last shown reading can't be hidden, so the menu bar item never disappears.
    func isLocked(_ metric: MenuBarMetric) -> Bool { shown == [metric] }

    mutating func setShown(_ isShown: Bool, for metric: MenuBarMetric) {
        if isShown { shown.insert(metric) } else if !isLocked(metric) { shown.remove(metric) }
    }

    mutating func move(_ metric: MenuBarMetric, to index: Int) {
        guard let current = order.firstIndex(of: metric) else { return }
        order.remove(at: current)
        order.insert(metric, at: min(max(index, 0), order.count))
    }
}

extension MenuBarLayout {
    /// Saved as one ordered list, with a leading "-" marking hidden readings.
    var savedValue: [String] { order.map { (shown.contains($0) ? "" : "-") + $0.rawValue } }

    /// Ignores unknown or repeated entries and adds readings introduced since the value was saved.
    init(savedValue: [String]) {
        var order: [MenuBarMetric] = []
        var shown: Set<MenuBarMetric> = []
        for entry in savedValue {
            let isHidden = entry.hasPrefix("-")
            guard let metric = MenuBarMetric(rawValue: isHidden ? String(entry.dropFirst()) : entry),
                  !order.contains(metric) else { continue }
            order.append(metric)
            if !isHidden { shown.insert(metric) }
        }
        guard !shown.isEmpty else { self.init(); return }
        self.init(order: order + MenuBarMetric.allCases.filter { !order.contains($0) }, shown: shown)
    }
}

@MainActor
final class MenuBarPreferences: ObservableObject {
    static let shared = MenuBarPreferences()
    static let key = "menuBarReadings"

    private let defaults: UserDefaults
    @Published var layout: MenuBarLayout {
        didSet { if layout != oldValue { defaults.set(layout.savedValue, forKey: Self.key) } }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        layout = defaults.stringArray(forKey: Self.key).map(MenuBarLayout.init(savedValue:)) ?? MenuBarLayout()
    }
}

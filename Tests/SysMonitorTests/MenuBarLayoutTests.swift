import Foundation
import Testing
@testable import SysMonitor

@Test func defaultMenuBarShowsCPUThenMemory() {
    #expect(MenuBarLayout().visible == [.cpu, .memory])
}

@Test func readingsMoveWithinBoundsAndKeepTheirPlaceWhileHidden() {
    var layout = MenuBarLayout()
    layout.move(.gpu, to: 0)
    #expect(layout.order == [.gpu, .cpu, .memory])
    #expect(layout.visible == [.cpu, .memory])
    layout.setShown(true, for: .gpu)
    #expect(layout.visible == [.gpu, .cpu, .memory])
    layout.move(.gpu, to: 99)
    #expect(layout.order == [.cpu, .memory, .gpu])
    layout.move(.cpu, to: -1)
    #expect(layout.order == [.cpu, .memory, .gpu])
}

@Test func theLastShownReadingCannotBeHidden() {
    var layout = MenuBarLayout()
    #expect(!layout.isLocked(.cpu))
    layout.setShown(false, for: .cpu)
    #expect(layout.isLocked(.memory))
    layout.setShown(false, for: .memory)
    #expect(layout.visible == [.memory])
}

@Test func savedLayoutsTolerateUnknownRepeatedAndMissingReadings() {
    #expect(MenuBarLayout(savedValue: ["gpu", "future", "-cpu", "gpu"]).savedValue == ["gpu", "-cpu", "-memory"])
    #expect(MenuBarLayout(savedValue: []) == MenuBarLayout())
    #expect(MenuBarLayout(savedValue: ["-cpu", "-memory", "-gpu"]) == MenuBarLayout())
}

@Test @MainActor func menuBarPreferencesPersist() throws {
    let suite = "SysMonitorTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let preferences = MenuBarPreferences(defaults: defaults)
    #expect(preferences.layout == MenuBarLayout())
    preferences.layout.setShown(true, for: .gpu)
    preferences.layout.move(.gpu, to: 0)
    #expect(MenuBarPreferences(defaults: defaults).layout.visible == [.gpu, .cpu, .memory])
}

@Test @MainActor func menuBarChartWidthFollowsTheNumberOfReadings() {
    let widths = [[MenuBarMetric.cpu], [.cpu, .memory], [.gpu, .cpu, .memory]].map {
        StatusBarController.chartImage(for: $0, snapshot: UsageSnapshot()).size.width
    }
    #expect(widths == [79, 164, 249])
}

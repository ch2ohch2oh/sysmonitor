import Foundation
import Testing
@testable import SysMonitor

@Test func diskWarningsStartAtNinetyAndNinetyFivePercent() {
    func disk(_ used: Double, readFailed: Bool = false) -> DiskUsage {
        DiskUsage(id: URL(fileURLWithPath: "/"), name: "Disk", usedGB: used, totalGB: 100, readFailed: readFailed)
    }
    #expect(disk(0).warning == .normal)
    #expect(disk(89.9).warning == .normal)
    #expect(disk(90).warning == .elevated)
    #expect(disk(94.9).warning == .elevated)
    #expect(disk(95).warning == .critical)
    #expect(disk(100).warning == .critical)
    #expect(disk(100, readFailed: true).warning == .normal)
}

@Test func memoryPressureMapsKernelLevelsAndStaysQuietWhenNormal() {
    #expect(WarningLevel(memoryPressure: 1) == .normal)
    #expect(WarningLevel(memoryPressure: 2) == .elevated)
    #expect(WarningLevel(memoryPressure: 4) == .critical)
    #expect(WarningLevel(memoryPressure: 0) == nil)

    #expect(WarningLevel.normal.pressureText == nil)
    #expect(WarningLevel.normal.color == nil)
    #expect(WarningLevel.elevated.pressureText == "High")
    #expect(WarningLevel.critical.pressureText == "Critical")
}

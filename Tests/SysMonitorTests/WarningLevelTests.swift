import Foundation
import Testing
@testable import SysMonitor

@Test func diskWarningsStartAtNinetyAndNinetyFivePercent() {
    func disk(_ used: Int64, readFailed: Bool = false) -> DiskUsage {
        DiskUsage(id: URL(fileURLWithPath: "/"), name: "Disk", usedBytes: used, totalBytes: 1_000, readFailed: readFailed)
    }
    #expect(disk(0).warning == .normal)
    #expect(disk(899).warning == .normal)
    #expect(disk(900).warning == .elevated)
    #expect(disk(949).warning == .elevated)
    #expect(disk(950).warning == .critical)
    #expect(disk(1_000).warning == .critical)
    #expect(disk(1_000, readFailed: true).warning == .normal)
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

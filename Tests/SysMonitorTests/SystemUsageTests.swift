import Darwin
import Foundation
import Testing
@testable import SysMonitor

@Test func uptimeCountsFromBootIncludingSleep() throws {
    var boot = timeval()
    var size = MemoryLayout<timeval>.size
    try #require(sysctlbyname("kern.boottime", &boot, &size, nil, 0) == 0)
    let bootDate = Date(timeIntervalSince1970: Double(boot.tv_sec) + Double(boot.tv_usec) / 1_000_000)

    let uptime = try #require(SystemUsage.uptime(at: bootDate.addingTimeInterval(90_000)))
    #expect(abs(uptime - 90_000) < 1)
    #expect(SystemUsage.uptime(at: bootDate.addingTimeInterval(-10)) == 0)
}

@Test func unreadableDisksAreMarkedWithoutHidingReadableOnes() throws {
    let gib = 1_073_741_824
    func volume(_ name: String?, local: Bool = true, readOnly: Bool = false, available: Int?, total: Int?) -> VolumeInfo {
        VolumeInfo(name: name, isLocal: local, isReadOnly: readOnly, availableBytes: available, totalBytes: total)
    }
    let url = URL(fileURLWithPath: "/Volumes/Backup")

    let readable = try #require(SystemUsage.diskUsage(at: url, volume: volume("Main", available: 25 * gib, total: 100 * gib)))
    #expect(!readable.readFailed)
    #expect(readable.usedGB == 75)
    #expect(readable.percentUsed == 75)

    let unreadable = try #require(SystemUsage.diskUsage(at: url, volume: nil))
    #expect(unreadable.readFailed)
    #expect(unreadable.name == "Backup")

    let missingCapacity = try #require(SystemUsage.diskUsage(at: url, volume: volume("Main", available: nil, total: 100 * gib)))
    #expect(missingCapacity.readFailed)
    #expect(missingCapacity.name == "Main")

    #expect(SystemUsage.diskUsage(at: url, volume: volume("Share", local: false, available: 1, total: 2)) == nil)
    #expect(SystemUsage.diskUsage(at: url, volume: volume("Installer", readOnly: true, available: 0, total: 2)) == nil)
}

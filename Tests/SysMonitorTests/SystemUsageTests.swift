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
    let gb = 1_000_000_000
    func volume(_ name: String?, local: Bool = true, readOnly: Bool = false, available: Int?, total: Int?) -> VolumeInfo {
        VolumeInfo(name: name, isLocal: local, isReadOnly: readOnly, availableBytes: available, totalBytes: total)
    }
    let url = URL(fileURLWithPath: "/Volumes/Backup")

    let readable = try #require(SystemUsage.diskUsage(at: url, volume: volume("Main", available: 25 * gb, total: 100 * gb)))
    #expect(!readable.readFailed)
    #expect(readable.usedBytes == 75_000_000_000)
    #expect(readable.percentUsed == 75)

    let unreadable = try #require(SystemUsage.diskUsage(at: url, volume: nil))
    #expect(unreadable.readFailed)
    #expect(unreadable.name == "Backup")

    let missingCapacity = try #require(SystemUsage.diskUsage(at: url, volume: volume("Main", available: nil, total: 100 * gb)))
    #expect(missingCapacity.readFailed)
    #expect(missingCapacity.name == "Main")

    #expect(SystemUsage.diskUsage(at: url, volume: volume("Share", local: false, available: 1, total: 2)) == nil)
    #expect(SystemUsage.diskUsage(at: url, volume: volume("Installer", readOnly: true, available: 0, total: 2)) == nil)
}

@Test func reclaimableDiskSpaceCountsAsFree() throws {
    func used(available: Int, reclaimable: Int64?) throws -> Int64 {
        let volume = VolumeInfo(name: "Main", isLocal: true, isReadOnly: false, availableBytes: available,
                                availableWithReclaimableBytes: reclaimable, totalBytes: 100)
        return try #require(SystemUsage.diskUsage(at: URL(fileURLWithPath: "/"), volume: volume)).usedBytes
    }
    #expect(try used(available: 10, reclaimable: 30) == 70)
    #expect(try used(available: 10, reclaimable: nil) == 90)
    #expect(try used(available: 10, reclaimable: 0) == 90)
    #expect(try used(available: 10, reclaimable: 200) == 0)
}

@Test func diskAmountsUseDecimalUnits() {
    #expect(MetricFormatting.diskAmount(used: 210_700_000_000, total: 245_107_195_904) == "211 / 245 GB")
    #expect(MetricFormatting.diskAmount(used: 1_514_000_000_000, total: 2_000_400_000_000) == "1.51 / 2.00 TB")
    #expect(MetricFormatting.diskAmount(used: 0, total: 999_000_000_000) == "0 / 999 GB")
    #expect(MetricFormatting.diskAmount(used: 500_000_000_000, total: 1_000_000_000_000) == "0.50 / 1.00 TB")
}

import Foundation
import Darwin
import IOKit

actor SystemUsage: UsageSampling {
    static let shared = SystemUsage()
    private var cpuTracker = CPUTracker()
    private var networkTracker = NetworkTracker()
    private var cachedDisks: Reading<[DiskUsage]> = .loading
    private var lastDiskSample: TimeInterval = -.infinity

    func currentUsage() async -> UsageMetrics {
        let time = ProcessInfo.processInfo.systemUptime
        if time - lastDiskSample >= 15 {
            cachedDisks = getDisks()
            lastDiskSample = time
        }
        return UsageMetrics(
            sampledAt: Date(), cpu: getCPU(at: time), gpu: getGPU(), memory: getMemory(), swap: getSwap(),
            disks: cachedDisks, network: getNetworkRates(at: time), uptimeSeconds: Self.uptime() ?? time
        )
    }

    /// Time since boot, including sleep. `ProcessInfo.systemUptime` stops while the Mac is asleep.
    static func uptime(at date: Date = Date()) -> TimeInterval? {
        var boot = timeval()
        var size = MemoryLayout<timeval>.size
        guard sysctlbyname("kern.boottime", &boot, &size, nil, 0) == 0, boot.tv_sec > 0 else { return nil }
        return max(date.timeIntervalSince1970 - Double(boot.tv_sec) - Double(boot.tv_usec) / 1_000_000, 0)
    }

    private func getCPU(at time: TimeInterval) -> Reading<Double> {
        var cpuCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let result = host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &cpuCount, &info, &infoCount)
        guard result == KERN_SUCCESS, let info else {
            cpuTracker.reset()
            return .failed("CPU statistics could not be read (Mach error \(result)).")
        }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info),
                          vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.size))
        }
        guard Int(infoCount) >= Int(cpuCount) * Int(CPU_STATE_MAX) else {
            cpuTracker.reset()
            return .failed("CPU statistics were incomplete.")
        }
        let counters = (0..<Int(cpuCount)).map { index in
            let offset = index * Int(CPU_STATE_MAX)
            return CPUCounters(
                user: UInt32(bitPattern: info[offset + Int(CPU_STATE_USER)]),
                system: UInt32(bitPattern: info[offset + Int(CPU_STATE_SYSTEM)]),
                nice: UInt32(bitPattern: info[offset + Int(CPU_STATE_NICE)]),
                idle: UInt32(bitPattern: info[offset + Int(CPU_STATE_IDLE)])
            )
        }
        return cpuTracker.update(counters, at: time)
    }

    private func getGPU() -> Reading<Double> {
        var iterator: io_iterator_t = 0
        let result = IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator)
        guard result == KERN_SUCCESS else { return .failed("GPU statistics could not be read.") }
        defer { IOObjectRelease(iterator) }
        var values: [Double] = []
        var service = IOIteratorNext(iterator)
        while service != 0 {
            if let stats = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString,
                                                          kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any] {
                for key in ["Device Utilization %", "GPU Activity(%)", "Utilization %"] {
                    if let value = stats[key] as? NSNumber, value.doubleValue.isFinite {
                        values.append(min(max(value.doubleValue, 0), 100))
                        break
                    }
                }
            }
            IOObjectRelease(service)
            service = IOIteratorNext(iterator)
        }
        guard !values.isEmpty else { return .unavailable("This Mac does not expose a supported GPU utilization counter.") }
        return .available(values.reduce(0, +) / Double(values.count))
    }

    private func getMemory() -> Reading<MemoryUsage> {
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        var info = vm_statistics64_data_t()
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        let pageSize = sysconf(_SC_PAGESIZE)
        guard result == KERN_SUCCESS, pageSize > 0 else { return .failed("Memory statistics could not be read.") }
        let usedPages = UInt64(info.active_count) + UInt64(info.wire_count) + UInt64(info.compressor_page_count)
        let total = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824
        return .available(MemoryUsage(usedGB: min(Double(usedPages) * Double(pageSize) / 1_073_741_824, total),
                                      totalGB: total, pressure: getMemoryPressure()))
    }

    private func getMemoryPressure() -> WarningLevel? {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else { return nil }
        return WarningLevel(memoryPressure: level)
    }

    private func getSwap() -> Reading<SwapUsage> {
        var info = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &info, &size, nil, 0) == 0,
              size == MemoryLayout<xsw_usage>.size else {
            return .failed("Swap usage could not be read.")
        }
        return .available(SwapUsage(usedBytes: info.xsu_used))
    }

    private func getDisks() -> Reading<[DiskUsage]> {
        let keys: Set<URLResourceKey> = [.volumeNameKey, .volumeIsLocalKey, .volumeIsReadOnlyKey,
                                        .volumeAvailableCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
                                        .volumeTotalCapacityKey]
        guard let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: Array(keys),
                                                               options: [.skipHiddenVolumes]) else {
            return .failed("Mounted disks could not be enumerated.")
        }
        let disks = urls.compactMap { (url: URL) -> DiskUsage? in
            let values = try? url.resourceValues(forKeys: keys)
            return Self.diskUsage(at: url, volume: values.map {
                VolumeInfo(name: $0.volumeName, isLocal: $0.volumeIsLocal, isReadOnly: $0.volumeIsReadOnly,
                           availableBytes: $0.volumeAvailableCapacity,
                           availableWithReclaimableBytes: $0.volumeAvailableCapacityForImportantUsage,
                           totalBytes: $0.volumeTotalCapacity)
            })
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return disks.isEmpty ? .unavailable("No writable local disks were found.") : .available(disks)
    }

    /// Returns nil for volumes that are not shown, and a `readFailed` entry for those that could not be read.
    static func diskUsage(at url: URL, volume: VolumeInfo?) -> DiskUsage? {
        guard let volume else {
            return DiskUsage(id: url, name: url.lastPathComponent, usedBytes: 0, totalBytes: 0, readFailed: true)
        }
        guard volume.isLocal == true, volume.isReadOnly == false else { return nil }
        let name = volume.name ?? url.lastPathComponent
        guard let available = volume.availableBytes, let total = volume.totalBytes, total > 0 else {
            return DiskUsage(id: url, name: name, usedBytes: 0, totalBytes: 0, readFailed: true)
        }
        // Count reclaimable space as free; volumes that don't report it fall back to plain free space.
        let free = max(Int64(available), volume.availableWithReclaimableBytes ?? 0)
        return DiskUsage(id: url, name: name, usedBytes: max(Int64(total) - free, 0), totalBytes: Int64(total))
    }

    private func getNetworkRates(at time: TimeInterval) -> Reading<NetworkRates> {
        guard let counters = NetworkInterfaces.readCounters() else {
            networkTracker.reset()
            return .failed("Network interface statistics could not be read.")
        }
        return networkTracker.update(counters, at: time)
    }
}

import SwiftUI

struct StorageSection: View {
    let reading: Reading<[DiskUsage]>

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Storage", systemImage: "internaldrive")
                    .font(DetailTypography.label).foregroundColor(.secondary)
                Spacer()
                Text("Used / total").font(DetailTypography.caption).foregroundColor(.secondary.opacity(0.8))
            }
            if let disks = reading.value {
                ForEach(disks) { disk in
                    VStack(spacing: 4) {
                        HStack(spacing: 8) {
                            Text(disk.name).lineLimit(1).truncationMode(.middle)
                            Spacer(minLength: 4)
                            Text(amount(for: disk))
                                .font(DetailTypography.value)
                                .foregroundColor(disk.warning.color ?? .secondary).monospacedDigit().layoutPriority(1)
                        }.font(DetailTypography.body)
                        GeometryReader { geometry in
                            Capsule().fill(Color.primary.opacity(0.06))
                                .overlay(alignment: .leading) {
                                    Capsule().fill(disk.warning.color ?? Color.primary.opacity(0.28))
                                        .frame(width: geometry.size.width * min(max(disk.percentUsed / 100, 0), 1))
                                }
                        }.frame(height: 3)
                    }
                    .help(disk.readFailed ? "\(disk.name) could not be read. Retrying within 15 seconds."
                          : "\(disk.name): \(Int(disk.percentUsed))% used\(disk.warning == .normal ? "" : ", nearly full"). Space macOS can reclaim, such as caches, counts as free. Disk readings refresh every 15 seconds.")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(disk.name), \(amount(for: disk))\(disk.warning == .normal ? "" : ", nearly full")")
                }
            } else {
                Text(reading.statusText).font(DetailTypography.caption).foregroundColor(.secondary).help(reading.explanation)
            }
        }
        .modifier(MetricSurface())
    }

    private func amount(for disk: DiskUsage) -> String {
        disk.readFailed ? "Read failed" : MetricFormatting.diskAmount(used: disk.usedBytes, total: disk.totalBytes)
    }
}

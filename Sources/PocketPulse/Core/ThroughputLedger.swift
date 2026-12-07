import Foundation

private struct PersistedLedgerFile: Codable {
    var lastRouterMonthBytes: UInt64?
    var allTimePeakDownloadBps: Double = 0
    var recordsByDate: [String: DayThroughputRecord] = [:]
}

public final class ThroughputLedger {
    private let fileURL: URL
    private var state: PersistedLedgerFile
    private var unsavedTicks = 0
    private let dateFormatter: DateFormatter

    public init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("PocketPulse", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("throughput_ledger_v1_2.json")

        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        df.locale = Locale(identifier: "en_US_POSIX")
        self.dateFormatter = df

        if let data = try? Data(contentsOf: fileURL),
           let loaded = try? JSONDecoder().decode(PersistedLedgerFile.self, from: data) {
            self.state = loaded
            healStaleRolloverRecords()
            healPollutedMacRecords()
        } else {
            self.state = PersistedLedgerFile()
        }
    }

    private func previousDateKey(before now: Date) -> String? {
        guard let prevDate = Calendar.current.date(byAdding: .day, value: -1, to: now) else { return nil }
        return dateFormatter.string(from: prevDate)
    }

    private func healStaleRolloverRecords() {
        let sortedKeys = state.recordsByDate.keys.sorted()
        guard sortedKeys.count >= 2 else { return }
        var didHeal = false
        for idx in 1..<sortedKeys.count {
            let prevKey = sortedKeys[idx - 1]
            let curKey = sortedKeys[idx]
            guard let prev = state.recordsByDate[prevKey],
                  var cur = state.recordsByDate[curKey] else { continue }
            if cur.routerDeltaBytes > 0 && cur.routerDeltaBytes == prev.routerDeltaBytes {
                let macBytes = cur.macRxBytes &+ cur.macTxBytes
                if macBytes < cur.routerDeltaBytes / 2 {
                    cur.routerDeltaBytes = 0
                    state.recordsByDate[curKey] = cur
                    didHeal = true
                }
            }
        }
        if didHeal {
            save()
        }
    }

    private func healPollutedMacRecords() {
        var didHeal = false
        for (key, var rec) in state.recordsByDate where rec.routerDeltaBytes > 0 {
            let macTotal = rec.macRxBytes &+ rec.macTxBytes
            if macTotal > rec.routerDeltaBytes {
                let ratio = Double(rec.routerDeltaBytes) / Double(macTotal)
                let scaledRx = min(rec.routerDeltaBytes, UInt64(Double(rec.macRxBytes) * ratio))
                rec.macRxBytes = scaledRx
                rec.macTxBytes = rec.routerDeltaBytes &- scaledRx
                state.recordsByDate[key] = rec
                didHeal = true
            }
        }
        if didHeal {
            save()
        }
    }

    public func resetMacUsage() {
        for key in state.recordsByDate.keys {
            if var rec = state.recordsByDate[key] {
                rec.macRxBytes = 0
                rec.macTxBytes = 0
                rec.peakDownloadBps = 0
                state.recordsByDate[key] = rec
            }
        }
        state.allTimePeakDownloadBps = 0
        save()
    }

    public var allTimePeakDownloadBps: Double {
        state.allTimePeakDownloadBps
    }

    public func recordMacSample(deltaRx: UInt64, deltaTx: UInt64, currentDownloadBps: Double, now: Date = Date()) {
        let key = dateFormatter.string(from: now)
        var rec = state.recordsByDate[key] ?? DayThroughputRecord(
            dateKey: key, macRxBytes: 0, macTxBytes: 0, routerDeltaBytes: 0, peakDownloadBps: 0, isFuture: false
        )
        rec.isFuture = false
        rec.macRxBytes &+= deltaRx
        rec.macTxBytes &+= deltaTx
        if currentDownloadBps > rec.peakDownloadBps {
            rec.peakDownloadBps = currentDownloadBps
        }
        if currentDownloadBps > state.allTimePeakDownloadBps {
            state.allTimePeakDownloadBps = currentDownloadBps
        }
        state.recordsByDate[key] = rec

        unsavedTicks += 1
        if unsavedTicks >= 10 {
            save()
        }
    }

    public func syncRouterStats(dayBytes: UInt64?, monthBytes: UInt64?, now: Date = Date()) {
        let key = dateFormatter.string(from: now)
        let prevKey = previousDateKey(before: now)

        if let d = dayBytes {
            var isRolloverSkew = false
            if let pKey = prevKey,
               var prevRec = state.recordsByDate[pKey],
               prevRec.routerDeltaBytes > 50 * 1024 * 1024,
               Calendar.current.component(.hour, from: now) < 2,
               d >= prevRec.routerDeltaBytes {
                let todayMac = (state.recordsByDate[key]?.macRxBytes ?? 0) &+ (state.recordsByDate[key]?.macTxBytes ?? 0)
                if todayMac < d / 2 {
                    isRolloverSkew = true
                    prevRec.routerDeltaBytes = max(prevRec.routerDeltaBytes, d)
                    state.recordsByDate[pKey] = prevRec
                    save()
                }
            }

            if !isRolloverSkew {
                var rec = state.recordsByDate[key] ?? DayThroughputRecord(
                    dateKey: key, macRxBytes: 0, macTxBytes: 0, routerDeltaBytes: 0, peakDownloadBps: 0, isFuture: false
                )
                rec.isFuture = false
                rec.routerDeltaBytes = d
                state.recordsByDate[key] = rec
                save()
            }
        }
        if let m = monthBytes, m > 0 {
            state.lastRouterMonthBytes = m
        }
    }

    public func summary(now: Date = Date()) -> (
        todayMacBytes: UInt64,
        monthMacBytes: UInt64,
        monthLedgerTotalBytes: UInt64,
        monthGrid: [DayThroughputRecord]
    ) {
        let todayKey = dateFormatter.string(from: now)
        let monthPrefix = String(todayKey.prefix(7))

        let todayMac = (state.recordsByDate[todayKey]?.macRxBytes ?? 0) + (state.recordsByDate[todayKey]?.macTxBytes ?? 0)
        var monthTotal: UInt64 = 0
        var monthMac: UInt64 = 0

        for (k, rec) in state.recordsByDate where k.hasPrefix(monthPrefix) && k <= todayKey {
            monthTotal &+= rec.effectiveTotalBytes
            monthMac &+= (rec.macRxBytes + rec.macTxBytes)
        }

        if let routerM = state.lastRouterMonthBytes {
            monthTotal = max(monthTotal, routerM)
        }

        let cal = Calendar.current
        let range = cal.range(of: .day, in: .month, for: now) ?? 1..<31
        let comps = cal.dateComponents([.year, .month], from: now)
        var grid: [DayThroughputRecord] = []
        for day in range {
            let dk = String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 12, day)
            let isFutureDate = dk > todayKey
            if !isFutureDate, var existing = state.recordsByDate[dk] {
                existing.isFuture = false
                grid.append(existing)
            } else {
                grid.append(DayThroughputRecord(
                    dateKey: dk,
                    macRxBytes: 0,
                    macTxBytes: 0,
                    routerDeltaBytes: 0,
                    peakDownloadBps: 0,
                    isFuture: isFutureDate
                ))
            }
        }

        return (todayMac, monthMac, monthTotal, grid)
    }

    public func save() {
        unsavedTicks = 0
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}

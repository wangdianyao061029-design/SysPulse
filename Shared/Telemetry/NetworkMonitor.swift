import Foundation
import Darwin
import Network
import os

/// Zero-permission passive network throughput monitor using BSD `getifaddrs` and `NWPathMonitor`.
final class NetworkMonitor {
    struct InterfaceByteCounters: Equatable {
        let rxBytes: UInt32
        let txBytes: UInt32
    }

    struct RawSnapshot: Equatable {
        let perInterface: [String: InterfaceByteCounters]
        let wifiRxTotal: UInt64
        let wifiTxTotal: UInt64
        let cellularRxTotal: UInt64
        let cellularTxTotal: UInt64
    }

    private let pathMonitor = NWPathMonitor()
    private let pathQueue = DispatchQueue(label: "com.syspulse.network.pathmonitor", qos: .utility)
    private let interfaceLock = OSAllocatedUnfairLock(initialState: NetworkInterfaceType.offline)

    private var previousSnapshot: RawSnapshot?
    private var previousSampleDate: Date?
    private var isPathMonitoringStarted = false

    private let store: SharedSnapshotStore
    private var todayRecord: TodayTrafficRecord
    private var sessionDownloadBytes: UInt64 = 0
    private var sessionUploadBytes: UInt64 = 0

    init(store: SharedSnapshotStore = .shared) {
        self.store = store
        self.todayRecord = store.loadTodayTraffic()
    }

    deinit {
        stopPathMonitoring()
    }

    func startPathMonitoring() {
        guard !isPathMonitoringStarted else { return }
        isPathMonitoringStarted = true
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let type: NetworkInterfaceType
            if path.status != .satisfied {
                type = .offline
            } else if path.usesInterfaceType(.wifi) {
                type = .wifi
            } else if path.usesInterfaceType(.cellular) {
                type = .cellular
            } else if path.usesInterfaceType(.wiredEthernet) {
                type = .wired
            } else {
                type = .other
            }
            self?.interfaceLock.withLock { state in
                state = type
            }
        }
        pathMonitor.start(queue: pathQueue)
    }

    func stopPathMonitoring() {
        guard isPathMonitoringStarted else { return }
        isPathMonitoringStarted = false
        pathMonitor.cancel()
    }

    func resetTodayTraffic(now: Date = Date()) {
        todayRecord = TodayTrafficRecord(dayKey: store.dayKey(for: now), downloadBytes: 0, uploadBytes: 0)
        sessionDownloadBytes = 0
        sessionUploadBytes = 0
        store.saveTodayTraffic(todayRecord)
    }

    func sample(now: Date = Date()) -> NetworkMetrics {
        let current = readInterfaceCounters()
        let activeType = interfaceLock.withLock { $0 }

        // Handle midnight rollover for today's recorded traffic.
        let currentDayKey = store.dayKey(for: now)
        if todayRecord.dayKey != currentDayKey {
            todayRecord = TodayTrafficRecord(dayKey: currentDayKey, downloadBytes: 0, uploadBytes: 0)
        }

        var downRate: Double = 0
        var upRate: Double = 0

        if let prev = previousSnapshot, let prevDate = previousSampleDate {
            let elapsed = now.timeIntervalSince(prevDate)
            if elapsed > 0.05 {
                let (deltaRx, deltaTx) = Self.computeDeltas(previous: prev.perInterface, current: current.perInterface)
                downRate = Double(deltaRx) / elapsed
                upRate = Double(deltaTx) / elapsed

                if deltaRx > 0 || deltaTx > 0 {
                    sessionDownloadBytes &+= deltaRx
                    sessionUploadBytes &+= deltaTx
                    todayRecord.downloadBytes &+= deltaRx
                    todayRecord.uploadBytes &+= deltaTx
                    store.saveTodayTraffic(todayRecord)
                }
            }
        }

        previousSnapshot = current
        previousSampleDate = now

        return NetworkMetrics(
            downloadBytesPerSec: downRate,
            uploadBytesPerSec: upRate,
            interfaceType: activeType,
            wifiReceivedSinceBoot: current.wifiRxTotal,
            wifiSentSinceBoot: current.wifiTxTotal,
            cellularReceivedSinceBoot: current.cellularRxTotal,
            cellularSentSinceBoot: current.cellularTxTotal,
            todayDownloadBytes: todayRecord.downloadBytes,
            todayUploadBytes: todayRecord.uploadBytes,
            sessionDownloadBytes: sessionDownloadBytes,
            sessionUploadBytes: sessionUploadBytes
        )
    }

    /// Computes wraparound-safe byte deltas across matching physical interfaces, filtering counter-reset spikes.
    static func computeDeltas(
        previous: [String: InterfaceByteCounters],
        current: [String: InterfaceByteCounters]
    ) -> (rx: UInt64, tx: UInt64) {
        // Guard against bogus 32-bit wrap spikes if an interface resets (> 1.5 GB in a single tick).
        let maxReasonableTickDelta: UInt64 = 1_500_000_000
        var totalRx: UInt64 = 0
        var totalTx: UInt64 = 0

        for (name, cur) in current {
            guard let prev = previous[name] else { continue }
            let dRx = UInt64(cur.rxBytes &- prev.rxBytes)
            let dTx = UInt64(cur.txBytes &- prev.txBytes)

            if dRx <= maxReasonableTickDelta {
                totalRx &+= dRx
            }
            if dTx <= maxReasonableTickDelta {
                totalTx &+= dTx
            }
        }

        return (totalRx, totalTx)
    }

    private func readInterfaceCounters() -> RawSnapshot {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else {
            return RawSnapshot(
                perInterface: [:],
                wifiRxTotal: 0,
                wifiTxTotal: 0,
                cellularRxTotal: 0,
                cellularTxTotal: 0
            )
        }
        defer { freeifaddrs(ifaddr) }

        var perInterface: [String: InterfaceByteCounters] = [:]
        var wifiRx: UInt64 = 0
        var wifiTx: UInt64 = 0
        var cellRx: UInt64 = 0
        var cellTx: UInt64 = 0

        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let currentPtr = cursor {
            defer { cursor = currentPtr.pointee.ifa_next }
            let addr = currentPtr.pointee

            guard let sa = addr.ifa_addr,
                  sa.pointee.sa_family == UInt8(AF_LINK),
                  let namePtr = addr.ifa_name,
                  let dataPtr = addr.ifa_data else {
                continue
            }

            let flags = addr.ifa_flags
            guard (flags & UInt32(IFF_UP)) != 0,
                  (flags & UInt32(IFF_RUNNING)) != 0 else {
                continue
            }

            let name = String(cString: namePtr)
            // Track physical Wi-Fi/Ethernet (`en*`) and Cellular (`pdp_ip*`) interfaces only;
            // exclude loopback (`lo*`), VPN tunnels (`utun*`/`ipsec*`), and AirDrop (`awdl*`) to prevent double counting.
            let isWiFiOrWired = name.hasPrefix("en")
            let isCellular = name.hasPrefix("pdp_ip")
            guard isWiFiOrWired || isCellular else { continue }

            let data = dataPtr.assumingMemoryBound(to: if_data.self).pointee
            let rx = data.ifi_ibytes
            let tx = data.ifi_obytes

            perInterface[name] = InterfaceByteCounters(rxBytes: rx, txBytes: tx)

            if isWiFiOrWired {
                wifiRx &+= UInt64(rx)
                wifiTx &+= UInt64(tx)
            } else if isCellular {
                cellRx &+= UInt64(rx)
                cellTx &+= UInt64(tx)
            }
        }

        return RawSnapshot(
            perInterface: perInterface,
            wifiRxTotal: wifiRx,
            wifiTxTotal: wifiTx,
            cellularRxTotal: cellRx,
            cellularTxTotal: cellTx
        )
    }
}

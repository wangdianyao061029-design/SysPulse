import Foundation

/// Fixed-capacity FIFO ring buffer for storing rolling time-series telemetry samples.
struct RingBuffer<Element: Sendable>: Sendable {
    private var storage: [Element] = []
    let capacity: Int

    init(capacity: Int) {
        self.capacity = max(1, capacity)
        self.storage.reserveCapacity(self.capacity)
    }

    var elements: [Element] {
        storage
    }

    var count: Int {
        storage.count
    }

    var isEmpty: Bool {
        storage.isEmpty
    }

    var latest: Element? {
        storage.last
    }

    mutating func append(_ element: Element) {
        if storage.count >= capacity {
            storage.removeFirst(storage.count - capacity + 1)
        }
        storage.append(element)
    }

    mutating func removeAll() {
        storage.removeAll(keepingCapacity: true)
    }
}

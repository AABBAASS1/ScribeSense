import Foundation

/// Debounces work so it runs only after a quiet period. Used to throttle Vision-to-LLM analysis (e.g. 1 second).
final class Debouncer: @unchecked Sendable {

    private let interval: TimeInterval
    private let queue: DispatchQueue
    private var workItem: DispatchWorkItem?
    private let lock = NSLock()

    init(interval: TimeInterval, queue: DispatchQueue = .main) {
        self.interval = interval
        self.queue = queue
    }

    /// Schedules the action. Previous schedule is cancelled; action runs after `interval` with no further calls.
    func schedule(action: @escaping () -> Void) {
        lock.lock()
        workItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.lock.lock()
            self?.workItem = nil
            self?.lock.unlock()
            action()
        }
        workItem = item
        lock.unlock()
        queue.asyncAfter(deadline: .now() + interval, execute: item)
    }

    func cancel() {
        lock.lock()
        workItem?.cancel()
        workItem = nil
        lock.unlock()
    }
}

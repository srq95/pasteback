import AppKit
import Darwin

/// When the whole history is forgotten automatically.
enum ForgetWhen: String, CaseIterable, Identifiable {
    case never
    case quit
    /// Shutting down, restarting or logging out, including a power cut or
    /// forced restart (noticed at the next launch).
    case shutdown

    static let `default` = ForgetWhen.shutdown
    static let storageKey = "forgetWhen"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .never: "Never"
        case .quit: "When PasteBack quits"
        case .shutdown: "When the Mac shuts down or restarts"
        }
    }

    var forgetsOnQuit: Bool { self == .quit }

    /// Whether to forget when PasteBack starts. `lastBoot` is the Mac's boot
    /// time saved during the previous run.
    func shouldForgetAtLaunch(lastBoot: Date?, currentBoot: Date?) -> Bool {
        switch self {
        case .never: false
        // Any launch follows a quit, including a crash or force quit.
        case .quit: true
        case .shutdown:
            if let lastBoot, let currentBoot { lastBoot != currentBoot } else { false }
        }
    }
}

/// Items older than this are removed automatically.
enum MaxAge: String, CaseIterable, Identifiable {
    case never, day, week, month

    static let `default` = MaxAge.never
    static let storageKey = "maxAge"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .never: "Never"
        case .day: "1 day"
        case .week: "1 week"
        case .month: "30 days"
        }
    }

    var interval: TimeInterval? {
        switch self {
        case .never: nil
        case .day: 86_400
        case .week: 7 * 86_400
        case .month: 30 * 86_400
        }
    }
}

enum BootTime {
    /// When the Mac last started, from the kernel.
    static func current() -> Date? {
        var time = timeval()
        var size = MemoryLayout<timeval>.size
        guard sysctlbyname("kern.boottime", &time, &size, nil, 0) == 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(time.tv_sec))
    }
}

/// Applies the forget settings: at launch, on quit, on shutdown, and
/// hourly for the age limit.
@MainActor
final class ForgetScheduler {
    static let forgetPinnedKey = "forgetPinned"
    private static let lastBootKey = "lastBootTime"

    private let history: HistoryStore
    private let defaults: UserDefaults
    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []

    private var forgetWhen: ForgetWhen {
        defaults.string(forKey: ForgetWhen.storageKey).flatMap(ForgetWhen.init) ?? .default
    }
    private var maxAge: MaxAge {
        defaults.string(forKey: MaxAge.storageKey).flatMap(MaxAge.init) ?? .default
    }
    private var includingPinned: Bool { defaults.bool(forKey: Self.forgetPinnedKey) }

    init(history: HistoryStore, defaults: UserDefaults = .standard) {
        self.history = history
        self.defaults = defaults
    }

    func start() {
        let currentBoot = BootTime.current()
        let lastBoot = (defaults.object(forKey: Self.lastBootKey) as? Double).map(Date.init(timeIntervalSince1970:))
        if forgetWhen.shouldForgetAtLaunch(lastBoot: lastBoot, currentBoot: currentBoot) {
            history.forgetAll(includingPinned: includingPinned)
        }
        if let currentBoot { defaults.set(currentBoot.timeIntervalSince1970, forKey: Self.lastBootKey) }
        removeExpired()

        observers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willPowerOffNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.forgetWhen == .shutdown else { return }
                self.history.forgetAll(includingPinned: self.includingPinned)
            }
        })
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.forgetWhen.forgetsOnQuit else { return }
                self.history.forgetAll(includingPinned: self.includingPinned)
            }
        })

        let timer = Timer(timeInterval: 3_600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.removeExpired() }
        }
        timer.tolerance = 600
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Applies the age limit now (also called when a setting changes).
    func removeExpired() {
        guard let interval = maxAge.interval else { return }
        history.forget(olderThan: .now.addingTimeInterval(-interval), includingPinned: includingPinned)
    }
}

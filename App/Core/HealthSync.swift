import Domain
import Foundation
import Health
import Persistence

/// What the app needs from Apple Health: the sync read plus the permission request. The real
/// `HealthKitRepository` conforms; tests and the `-fake-health` launch argument use a fake.
protocol HealthGateway: HealthRepository {
    func requestAccess() async throws(DomainError)
}

extension HealthKitRepository: HealthGateway {}

/// Where the Apple Health sync stands, shown in Settings.
enum HealthSyncState: Equatable {
    case off
    case syncing
    /// Switched on and read, but nothing ever came back: either Health is empty or reading was
    /// refused (iOS does not tell which), so the screen explains where to allow it.
    case noData
    case synced(Date)
    case failed(DomainError)
}

/// Foreground-only, read-only sync with Apple Health. The switch is off by default and lives in
/// the device settings, not in the user data; the anchors live in the store (`HealthImportRepository`).
@MainActor @Observable
final class HealthSync {
    private(set) var state: HealthSyncState = .off
    /// Called after an import that changed something, so weights and badges can follow.
    @ObservationIgnored var onImported: (HealthImportResult) -> Void = { _ in }

    @ObservationIgnored private let gateway: any HealthGateway
    @ObservationIgnored private let importer: any HealthImportRepository
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var isRunning = false

    private static let enabledKey = "health.enabled"
    private static let receivedKey = "health.receivedData"

    init(gateway: any HealthGateway, importer: any HealthImportRepository, defaults: UserDefaults = .standard) {
        self.gateway = gateway
        self.importer = importer
        self.defaults = defaults
        if defaults.bool(forKey: Self.enabledKey) { state = .syncing }
    }

    var isEnabled: Bool { defaults.bool(forKey: Self.enabledKey) }

    /// The settings switch. Turning it on asks for permission, then reads; turning it off stops
    /// reading and keeps what was already imported.
    func setEnabled(_ enabled: Bool) async {
        defaults.set(enabled, forKey: Self.enabledKey)
        guard enabled else { state = .off; return }
        state = .syncing
        do throws(DomainError) {
            try await gateway.requestAccess()
        } catch {
            state = .failed(error)
            return
        }
        await sync()
    }

    /// Reads what changed in Health since the last time. Call at launch and each time the app
    /// comes to the foreground; does nothing while the switch is off or a sync is running.
    func sync() async {
        guard isEnabled, !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        state = .syncing
        do throws(DomainError) {
            let changes = try await gateway.changes(since: try importer.anchors())
            let result = try importer.apply(changes, activityName: { HealthActivityName.text(for: $0.activity) })
            if !result.isEmpty {
                defaults.set(true, forKey: Self.receivedKey)
                onImported(result)
            }
            state = defaults.bool(forKey: Self.receivedKey) ? .synced(Date()) : .noData
        } catch {
            state = .failed(error)
        }
    }

    /// The erase-all reset: switch off and forget that data ever came in.
    func reset() {
        defaults.removeObject(forKey: Self.enabledKey)
        defaults.removeObject(forKey: Self.receivedKey)
        state = .off
    }
}

/// French labels of the stable activity codes of the Health package.
enum HealthActivityName {
    static func text(for code: String) -> String {
        let resource: String.LocalizationValue = switch code {
        case "running": "health.activity.running"
        case "walking": "health.activity.walking"
        case "cycling": "health.activity.cycling"
        case "swimming": "health.activity.swimming"
        case "hiking": "health.activity.hiking"
        case "yoga": "health.activity.yoga"
        case "strength": "health.activity.strength"
        case "hiit": "health.activity.hiit"
        case "dance": "health.activity.dance"
        case "rowing": "health.activity.rowing"
        case "elliptical": "health.activity.elliptical"
        case "pilates": "health.activity.pilates"
        case "tennis": "health.activity.tennis"
        case "football": "health.activity.football"
        case "basketball": "health.activity.basketball"
        default: "health.activity.other"
        }
        return String(localized: resource, locale: Locale(identifier: "fr_BE"))
    }
}

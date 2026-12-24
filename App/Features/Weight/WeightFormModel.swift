import Domain
import Foundation
import Persistence

/// Draft state of the weighing screen (F25): a value nudged by small steps, and a date.
@MainActor @Observable
final class WeightFormModel {
    static let steps: [Double] = [-0.5, -0.1, 0.1, 0.5]

    private(set) var weight: Double
    var date = Date()
    /// The latest recorded weighing, to show the change against.
    let previous: Double?
    private(set) var error: DomainError?

    init(initial: Double, previous: Double?) {
        weight = Self.rounded(initial)
        self.previous = previous
    }

    /// Change since the previous weighing, in kg with one decimal; nil when there is none.
    var delta: Double? { previous.map { Self.rounded(weight - $0) } }

    func adjust(by step: Double) {
        weight = Self.rounded(weight + step)
        error = nil
    }

    func makeEntry() -> WeightEntry {
        WeightEntry(date: date, weight: weight)
    }

    /// Saves the weighing. Returns true on success; on failure `error` explains why (30...300 kg).
    func save(using repository: any WeightRepository) -> Bool {
        do throws(DomainError) {
            _ = try repository.create(makeEntry())
            return true
        } catch {
            self.error = error
            return false
        }
    }

    private static func rounded(_ value: Double) -> Double { (value * 10).rounded() / 10 }
}

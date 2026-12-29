import Foundation

/// How a reference nutrient value was obtained. Kept next to the number so "0 measured",
/// "traces" and "not provided" are never confused.
public enum NutrientQualifier: String, Sendable, Codable, CaseIterable {
    /// A measured value (it can legitimately be 0, e.g. water or coffee energy).
    case measured
    /// Present in traces (Ciqual `traces`).
    case trace
    /// Below a threshold (Ciqual `< 0,5`); `value` holds the threshold.
    case lessThan
    /// The source gives no value (Ciqual `-` or empty).
    case missing
    /// Not in the source: computed by Kcalvi from other nutrients (energy only).
    case calculated
}

/// One reference value per 100 g, with its qualifier.
public struct NutrientValue: Sendable, Equatable, Codable {
    public let qualifier: NutrientQualifier
    /// The measured value, the threshold (`lessThan`) or the computed value (`calculated`);
    /// nil for `trace` and `missing`.
    public let value: Double?

    public static let trace = NutrientValue(trusted: .trace, value: nil)
    public static let missing = NutrientValue(trusted: .missing, value: nil)

    public static func measured(_ value: Double) -> NutrientValue {
        NutrientValue(trusted: .measured, value: value)
    }

    public static func lessThan(_ threshold: Double) -> NutrientValue {
        NutrientValue(trusted: .lessThan, value: threshold)
    }

    public static func calculated(_ value: Double) -> NutrientValue {
        NutrientValue(trusted: .calculated, value: value)
    }

    /// The number to use in calculations: traces and thresholds count for 0 (product decision
    /// Q3: never overestimates intake), a missing value stays nil.
    public var amount: Double? {
        switch qualifier {
        case .measured, .calculated: value
        case .trace, .lessThan: 0
        case .missing: nil
        }
    }

    /// For values built by this type itself, which are consistent by construction.
    private init(trusted qualifier: NutrientQualifier, value: Double?) {
        self.qualifier = qualifier
        self.value = value
    }

    /// Rebuilds a stored value. Returns nil when the pair is inconsistent (a measured value
    /// without a number, a negative or non-finite number, a number on a trace or a missing
    /// value), so a damaged database is detected instead of read.
    public init?(qualifier: NutrientQualifier, value: Double?) {
        switch qualifier {
        case .measured, .lessThan, .calculated:
            guard let value, value.isFinite, value >= 0 else { return nil }
        case .trace, .missing:
            guard value == nil else { return nil }
        }
        self.init(trusted: qualifier, value: value)
    }


    /// Parses one Ciqual `teneur` cell. Never goes through a naive `Double(...)`: Ciqual uses
    /// decimal commas, `-` for "not provided", `traces`, and `< x` thresholds.
    /// Returns nil for any other text, so the build fails loudly instead of dropping a value.
    public init?(ciqualText text: String) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines.union(.init(charactersIn: "\u{00A0}\u{FEFF}")))
        if cleaned.isEmpty || cleaned == "-" {
            self = .missing
        } else if cleaned.lowercased() == "traces" {
            self = .trace
        } else if cleaned.hasPrefix("<") {
            guard let threshold = Self.decimal(String(cleaned.dropFirst()).trimmingCharacters(in: .whitespaces)) else {
                return nil
            }
            self = .lessThan(threshold)
        } else if let number = Self.decimal(cleaned) {
            self = .measured(number)
        } else {
            return nil
        }
    }

    /// Digits with at most one decimal separator (`,` or `.`) between digits. No sign, no
    /// exponent, no grouping.
    private static func decimal(_ text: String) -> Double? {
        let parts = text.split(separator: /[,.]/, omittingEmptySubsequences: false)
        guard parts.count <= 2, !text.isEmpty else { return nil }
        guard parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }) else { return nil }
        return Double(parts.joined(separator: "."))
    }
}

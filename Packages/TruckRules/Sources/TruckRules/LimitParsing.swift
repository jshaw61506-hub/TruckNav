import Foundation

/// The result of reading a posted limit (from an OSM tag, NBI field, or user entry).
///
/// There is deliberately no "unlimited" case: a structure whose limit can't be
/// read is `.unknown`, never assumed to be safe.
public enum ParsedLimit<Value: Comparable & Sendable>: Sendable {
    case value(Value)
    case unknown(reason: String)

    public var value: Value? {
        if case .value(let v) = self { return v }
        return nil
    }
}

extension ParsedLimit: Equatable where Value: Equatable {}

/// Parses OSM-style limit strings. Anything ambiguous comes back `.unknown`.
public enum LimitParser {
    /// Plausible ranges. A value outside them is almost always a tagging
    /// mistake (e.g. feet written without a unit), so it is treated as unknown.
    public static let heightRange = Length(meters: 1.5)...Length(meters: 7.0)
    public static let widthRange = Length(meters: 1.5)...Length(meters: 10.0)
    public static let lengthRange = Length(meters: 3.0)...Length(meters: 60.0)
    public static let weightRange = Mass.metricTons(0.5)...Mass.metricTons(200)

    private static let specialWords: Set<String> = [
        "default", "none", "below_default", "no_indications", "unknown", "unsigned", "signed", "yes", "no",
    ]

    public static func height(_ raw: String) -> ParsedLimit<Length> { length(raw, range: heightRange) }
    public static func width(_ raw: String) -> ParsedLimit<Length> { length(raw, range: widthRange) }
    public static func vehicleLength(_ raw: String) -> ParsedLimit<Length> { length(raw, range: lengthRange) }

    /// Parses lengths such as `4.11`, `4.11 m`, `4,11`, `13'6"`, `13' 6"`, `13ft 6in`, `162"`, `13.5'`.
    /// A bare number is meters (the OSM convention).
    public static func length(_ raw: String, range: ClosedRange<Length>) -> ParsedLimit<Length> {
        multiValue(raw) { single in
            parseSingleLength(single).flatMap { inRange($0, range) }
        }
    }

    /// Parses weights. A bare number is metric tons (the OSM convention).
    /// Also accepts `t`, `st` (US short tons), `lb`/`lbs`, `kg`.
    public static func weight(_ raw: String) -> ParsedLimit<Mass> {
        multiValue(raw) { single in
            parseSingleWeight(single).flatMap { inRange($0, weightRange) }
        }
    }

    // MARK: - Internals

    /// `a;b` means several limits on one way; the lowest one applies.
    /// If any part is unreadable the whole value is unknown.
    private static func multiValue<V: Comparable & Sendable>(_ raw: String, parse: (String) -> V?) -> ParsedLimit<V> {
        let cleaned = normalize(raw)
        guard !cleaned.isEmpty else { return .unknown(reason: "empty") }
        if specialWords.contains(cleaned) { return .unknown(reason: "special value '\(cleaned)'") }
        var values: [V] = []
        for part in cleaned.split(separator: ";") {
            let piece = part.trimmingCharacters(in: .whitespaces)
            guard let v = parse(piece) else { return .unknown(reason: "unreadable '\(raw)'") }
            values.append(v)
        }
        guard let lowest = values.min() else { return .unknown(reason: "empty") }
        return .value(lowest)
    }

    private static func normalize(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        for ch in ["\u{2032}", "\u{2019}", "\u{2018}", "`", "\u{00B4}"] { s = s.replacingOccurrences(of: ch, with: "'") }
        for ch in ["\u{2033}", "\u{201C}", "\u{201D}", "''"] { s = s.replacingOccurrences(of: ch, with: "\"") }
        return s
    }

    private static func inRange<V: Comparable>(_ v: V, _ range: ClosedRange<V>) -> V? {
        range.contains(v) ? v : nil
    }

    private static func parseSingleLength(_ s: String) -> Length? {
        // Feet and optional inches: 13'6"  13' 6"  13'6  13'  13ft 6in  13 feet 6 inches  13.5'
        if let m = match(s, #"^(\d+(?:\.\d+)?)\s*(?:'|ft|feet|foot)\s*(?:(\d+(?:\.\d+)?)\s*(?:"|in|inch|inches)?)?$"#) {
            guard let feet = Double(m[0]) else { return nil }
            let inches = m[1].isEmpty ? 0 : (Double(m[1]) ?? .nan)
            guard inches.isFinite, inches < 12 else { return nil }
            // Decimal feet with an inch part (13.5'6") is contradictory.
            if m[0].contains("."), !m[1].isEmpty { return nil }
            return Length(feet: feet, inches: inches)
        }
        // Inches only: 162"  162 in
        if let m = match(s, #"^(\d+(?:\.\d+)?)\s*(?:"|in|inch|inches)$"#) {
            guard let inches = Double(m[0]) else { return nil }
            return .inches(inches)
        }
        // Meters: 4.11  4.11 m  4,11  3.8m
        let metric = s.replacingOccurrences(of: ",", with: ".")
        if let m = match(metric, #"^(\d+(?:\.\d+)?)\s*(?:m|meter|meters|metre|metres)?$"#) {
            guard let meters = Double(m[0]) else { return nil }
            return Length(meters: meters)
        }
        return nil
    }

    private static func parseSingleWeight(_ s: String) -> Mass? {
        let metric = s.replacingOccurrences(of: ",", with: ".")
        guard let m = match(metric, #"^(\d+(?:\.\d+)?)\s*(t|tonnes?|tons?|st|short tons?|lbs?|pounds?|kg)?$"#),
              let number = Double(m[0]) else { return nil }
        switch m[1] {
        case "", "t", "tonne", "tonnes": return .metricTons(number)
        case "st", "short ton", "short tons", "ton", "tons": return .shortTons(number) // US signs mean short tons
        case "lb", "lbs", "pound", "pounds": return .pounds(number)
        case "kg": return Mass(kilograms: number)
        default: return nil
        }
    }

    /// Returns the capture groups (empty string for a group that didn't take part).
    private static func match(_ s: String, _ pattern: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(s.startIndex..., in: s)
        guard let result = regex.firstMatch(in: s, range: range) else { return nil }
        return (1..<result.numberOfRanges).map { i in
            let r = result.range(at: i)
            guard r.location != NSNotFound, let swiftRange = Range(r, in: s) else { return "" }
            return String(s[swiftRange])
        }
    }
}

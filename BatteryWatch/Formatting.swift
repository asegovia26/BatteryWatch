import Foundation

enum Format {
    static let missing = "—"

    /// Potencia con signo explícito y sin "-0.0".
    static func watts(_ value: Double?) -> String {
        guard let value else { return missing }
        let rounded = (value * 10).rounded() / 10
        if rounded == 0 { return "0.0 W" }
        let sign = rounded > 0 ? "+" : "−"
        return sign + String(format: "%.1f W", abs(rounded))
    }

    /// Potencia sin signo (consumo, entrada).
    static func power(_ value: Double) -> String {
        String(format: "%.1f W", value)
    }

    static func current(_ milliamps: Int64?) -> String {
        guard let milliamps else { return missing }
        return "\(milliamps) mA"
    }

    static func voltage(_ millivolts: Int64?) -> String {
        guard let millivolts else { return missing }
        return String(format: "%.2f V", Double(millivolts) / 1000)
    }

    static func temperature(_ celsius: Double?) -> String {
        guard let celsius else { return missing }
        return String(format: "%.1f °C", celsius)
    }
}

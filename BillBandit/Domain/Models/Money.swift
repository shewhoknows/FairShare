import Foundation

/// The set of currencies BillBandit supports out of the box.
///
/// A trip is pinned to exactly one currency; expenses inside a trip must use
/// the trip's currency. Mixing currencies in one trip is intentionally not
/// supported until a real conversion design exists.
public enum Currency: String, Codable, CaseIterable, Hashable, Sendable {
    case inr = "INR"
    case usd = "USD"
    case eur = "EUR"
    case gbp = "GBP"
    case jpy = "JPY"
    case aud = "AUD"
    case aed = "AED"
    case thb = "THB"

    public var symbol: String {
        switch self {
        case .inr: return "₹"
        case .usd: return "$"
        case .eur: return "€"
        case .gbp: return "£"
        case .jpy: return "¥"
        case .aud: return "A$"
        case .aed: return "د.إ"
        case .thb: return "฿"
        }
    }

    public var displayName: String {
        switch self {
        case .inr: return "Indian Rupee"
        case .usd: return "US Dollar"
        case .eur: return "Euro"
        case .gbp: return "British Pound"
        case .jpy: return "Japanese Yen"
        case .aud: return "Australian Dollar"
        case .aed: return "UAE Dirham"
        case .thb: return "Thai Baht"
        }
    }

    /// Number of digits after the decimal point (2 for INR paise, 0 for JPY).
    public var minorUnitDigits: Int {
        switch self {
        case .jpy: return 0
        default: return 2
        }
    }

    /// How many minor units make one major unit (100 for INR, 1 for JPY).
    public var minorUnitsPerMajor: Int {
        switch minorUnitDigits {
        case 0: return 1
        default: return 100
        }
    }
}

/// An exact amount of money in a single currency.
///
/// Amounts are stored in *minor units* (paise, cents, …) as integers, so
/// arithmetic is exact and rounding is always an explicit decision made by
/// the split/settlement engines — never a floating point accident.
public struct Money: Hashable, Codable, Sendable, Comparable, CustomStringConvertible {
    public var minorUnits: Int
    public var currency: Currency

    public init(minorUnits: Int, currency: Currency) {
        self.minorUnits = minorUnits
        self.currency = currency
    }

    /// Builds a Money from a decimal major-unit value (e.g. 12.50), rounding
    /// half-away-from-zero to the nearest minor unit.
    public init(major: Decimal, currency: Currency) {
        let scale = Decimal(currency.minorUnitsPerMajor)
        var scaled = major * scale
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        self.minorUnits = NSDecimalNumber(decimal: rounded).intValue
        self.currency = currency
    }

    public static func zero(_ currency: Currency) -> Money {
        Money(minorUnits: 0, currency: currency)
    }

    public var isZero: Bool { minorUnits == 0 }
    public var isNegative: Bool { minorUnits < 0 }
    public var isPositive: Bool { minorUnits > 0 }

    public var majorValue: Decimal {
        Decimal(minorUnits) / Decimal(currency.minorUnitsPerMajor)
    }

    /// "₹1,250.00" — grouped, symbol-prefixed, minor digits per currency.
    /// Locale is pinned per currency (Indian lakh/crore grouping for INR) so
    /// amounts render — and test — identically everywhere.
    public var formatted: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: currency == .inr ? "en_IN" : "en_US_POSIX")
        formatter.minimumFractionDigits = currency.minorUnitDigits
        formatter.maximumFractionDigits = currency.minorUnitDigits
        formatter.usesGroupingSeparator = true
        let value = NSDecimalNumber(decimal: abs(majorValue))
        let body = formatter.string(from: value) ?? "\(abs(majorValue))"
        let sign = minorUnits < 0 ? "−" : ""
        return "\(sign)\(currency.symbol)\(body)"
    }

    /// "+₹320.00" / "−₹320.00" — used in balance rows.
    public var signedFormatted: String {
        minorUnits > 0 ? "+\(formatted)" : formatted
    }

    public var description: String { formatted }

    // MARK: - Arithmetic (same-currency only; enforced by callers/validators)

    public static func + (lhs: Money, rhs: Money) -> Money {
        precondition(lhs.currency == rhs.currency, "Cannot add \(lhs.currency) to \(rhs.currency)")
        return Money(minorUnits: lhs.minorUnits + rhs.minorUnits, currency: lhs.currency)
    }

    public static func - (lhs: Money, rhs: Money) -> Money {
        precondition(lhs.currency == rhs.currency, "Cannot subtract \(rhs.currency) from \(lhs.currency)")
        return Money(minorUnits: lhs.minorUnits - rhs.minorUnits, currency: lhs.currency)
    }

    public static prefix func - (value: Money) -> Money {
        Money(minorUnits: -value.minorUnits, currency: value.currency)
    }

    public static func < (lhs: Money, rhs: Money) -> Bool {
        precondition(lhs.currency == rhs.currency, "Cannot compare \(lhs.currency) with \(rhs.currency)")
        return lhs.minorUnits < rhs.minorUnits
    }

    public var magnitude: Money {
        Money(minorUnits: abs(minorUnits), currency: currency)
    }
}

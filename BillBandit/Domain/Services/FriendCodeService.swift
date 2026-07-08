import Foundation

/// Generates, formats, parses and validates BillBandit codes.
///
/// Two families share one format:
///  * friend codes: `BB-XXXX-XXXX` — identify a person
///  * trip invite codes: `TR-XXXX-XXXX` — identify a joinable trip
///
/// The alphabet omits lookalikes (0/O, 1/I/L) so codes survive being read
/// aloud across a hostel dorm. The last symbol is a checksum so typos are
/// caught locally before ever hitting the backend.
public enum FriendCodeService {

    /// 31 unambiguous symbols. Order matters: it defines checksum arithmetic.
    static let alphabet = Array("23456789ABCDEFGHJKMNPQRSTUVWXYZ")

    public enum CodeKind: String, Sendable {
        case friend = "BB"
        case tripInvite = "TR"
    }

    public enum CodeError: Error, Equatable, Sendable {
        case wrongLength
        case badPrefix
        case badCharacter(Character)
        case badChecksum

        public var userMessage: String {
            switch self {
            case .wrongLength:
                return "That code looks too short or too long. Codes look like BB-K4TR-9XWM."
            case .badPrefix:
                return "That doesn't look like a BillBandit code. Friend codes start with BB, trip codes with TR."
            case .badCharacter(let ch):
                return "The character \"\(ch)\" isn't used in codes — check for lookalikes like 0 vs O."
            case .badChecksum:
                return "That code doesn't check out. One character is probably mistyped."
            }
        }
    }

    // MARK: - Generation

    /// Makes a fresh code like "BB-K4TR-9XWM": 7 random symbols + 1 checksum.
    public static func generate(kind: CodeKind, randomness: inout some RandomNumberGenerator) -> String {
        let body = (0..<7).map { _ in alphabet[Int.random(in: 0..<alphabet.count, using: &randomness)] }
        let check = checksum(prefix: kind.rawValue, body: body)
        let all = body + [check]
        return "\(kind.rawValue)-\(String(all[0..<4]))-\(String(all[4..<8]))"
    }

    public static func generate(kind: CodeKind) -> String {
        var rng = SystemRandomNumberGenerator()
        return generate(kind: kind, randomness: &rng)
    }

    // MARK: - Parsing

    /// Accepts sloppy input — lowercase, missing dashes, stray spaces — and
    /// returns the canonical code plus its kind, or a specific error.
    public static func parse(_ raw: String) -> Result<(kind: CodeKind, code: String), CodeError> {
        let cleaned = raw
            .uppercased()
            .filter { $0.isLetter || $0.isNumber }

        guard cleaned.count == 10 else { return .failure(.wrongLength) }

        let prefix = String(cleaned.prefix(2))
        guard let kind = CodeKind(rawValue: prefix) else { return .failure(.badPrefix) }

        let symbols = Array(cleaned.dropFirst(2))
        for ch in symbols where !alphabet.contains(ch) {
            return .failure(.badCharacter(ch))
        }

        let body = Array(symbols[0..<7])
        guard symbols[7] == checksum(prefix: prefix, body: body) else {
            return .failure(.badChecksum)
        }

        let canonical = "\(prefix)-\(String(symbols[0..<4]))-\(String(symbols[4..<8]))"
        return .success((kind, canonical))
    }

    public static func isValid(_ raw: String, kind: CodeKind) -> Bool {
        if case .success(let parsed) = parse(raw), parsed.kind == kind { return true }
        return false
    }

    // MARK: - Checksum

    /// Weighted sum over the alphabet indices, mod 31. Position-weighted so
    /// transposed neighbours are caught too.
    static func checksum(prefix: String, body: [Character]) -> Character {
        var sum = 0
        for (i, ch) in prefix.unicodeScalars.enumerated() {
            sum += (i + 1) * Int(ch.value)
        }
        for (i, ch) in body.enumerated() {
            let index = alphabet.firstIndex(of: ch) ?? 0
            sum += (i + 3) * index
        }
        return alphabet[sum % alphabet.count]
    }
}

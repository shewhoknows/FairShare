import XCTest
#if canImport(BillBanditCore)
@testable import BillBanditCore
#else
@testable import BillBandit
#endif

final class FriendCodeServiceTests: XCTestCase {

    func testGeneratedFriendCodesParseBack() {
        for _ in 0..<200 {
            let code = FriendCodeService.generate(kind: .friend)
            XCTAssertTrue(code.hasPrefix("BB-"), code)
            switch FriendCodeService.parse(code) {
            case .success(let parsed):
                XCTAssertEqual(parsed.kind, .friend)
                XCTAssertEqual(parsed.code, code)
            case .failure(let error):
                XCTFail("Generated code failed to parse: \(code) — \(error)")
            }
        }
    }

    func testGeneratedTripCodesParseBack() {
        for _ in 0..<50 {
            let code = FriendCodeService.generate(kind: .tripInvite)
            XCTAssertTrue(FriendCodeService.isValid(code, kind: .tripInvite), code)
        }
    }

    func testParsingIsForgivingAboutFormatting() throws {
        let code = FriendCodeService.generate(kind: .friend)
        let sloppy = code.replacingOccurrences(of: "-", with: "").lowercased()
        guard case .success(let parsed) = FriendCodeService.parse("  \(sloppy)  ") else {
            return XCTFail("Sloppy but correct input should parse")
        }
        XCTAssertEqual(parsed.code, code)
    }

    func testSingleCharacterTypoIsCaught() {
        let code = FriendCodeService.generate(kind: .friend)
        // Corrupt one body character to a different alphabet symbol.
        var characters = Array(code)
        let index = 4 // first body character after "BB-"
        let original = characters[index]
        let replacement = FriendCodeService.alphabet.first { $0 != original }!
        characters[index] = replacement
        let corrupted = String(characters)

        if case .success(let parsed) = FriendCodeService.parse(corrupted) {
            XCTFail("Corrupted code should not parse: \(corrupted) → \(parsed.code)")
        }
    }

    func testWrongLengthAndPrefixAndCharacters() {
        guard case .failure(.wrongLength) = FriendCodeService.parse("BB-K4") else {
            return XCTFail("Short input should fail with wrongLength")
        }
        if case .success = FriendCodeService.parse("ZZ-2345-6789") {
            XCTFail("Bad prefix should fail")
        }
        // "0" and "1" are not in the alphabet.
        if case .success = FriendCodeService.parse("BB-0123-4567") {
            XCTFail("Illegal characters should fail")
        }
    }

    func testDeterministicGenerationWithSeededRNG() {
        var rng1 = SeedData.SeededRNG(seed: 42)
        var rng2 = SeedData.SeededRNG(seed: 42)
        let a = FriendCodeService.generate(kind: .friend, randomness: &rng1)
        let b = FriendCodeService.generate(kind: .friend, randomness: &rng2)
        XCTAssertEqual(a, b)
    }

    func testSeededCodesAreValid() {
        // The seed data's codes must always pass validation.
        XCTAssertTrue(FriendCodeService.isValid(SeedData.currentUser.friendCode, kind: .friend))
        for trip in SeedData.make().trips {
            XCTAssertTrue(FriendCodeService.isValid(trip.inviteCode, kind: .tripInvite))
        }
    }
}

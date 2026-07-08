import XCTest
#if canImport(BillBanditCore)
@testable import BillBanditCore
#else
@testable import BillBandit
#endif

final class InviteLinkServiceTests: XCTestCase {

    var tripCode: String { SeedData.make().trips[0].inviteCode }

    func testBuildLinkProducesBothFlavors() throws {
        let link = try XCTUnwrap(InviteLinkService.link(forTripInviteCode: tripCode))
        XCTAssertEqual(link.webURL.absoluteString, "https://billbandit.app/join/\(tripCode)")
        XCTAssertEqual(link.appURL.absoluteString, "billbandit://join/\(tripCode)")
    }

    func testBuildLinkRejectsFriendCodesAndGarbage() {
        XCTAssertNil(InviteLinkService.link(forTripInviteCode: SeedData.currentUser.friendCode))
        XCTAssertNil(InviteLinkService.link(forTripInviteCode: "not-a-code"))
    }

    func testResolveWebURL() throws {
        let url = try XCTUnwrap(URL(string: "https://billbandit.app/join/\(tripCode)"))
        XCTAssertEqual(InviteLinkService.resolve(url: url), .success(tripCode))
    }

    func testResolveCustomSchemeURL() throws {
        let url = try XCTUnwrap(URL(string: "billbandit://join/\(tripCode)"))
        XCTAssertEqual(InviteLinkService.resolve(url: url), .success(tripCode))
    }

    func testResolveRejectsForeignURLs() throws {
        let url = try XCTUnwrap(URL(string: "https://evil.example/join/\(tripCode)"))
        if case .success = InviteLinkService.resolve(url: url) {
            XCTFail("Foreign host must not resolve")
        }
    }

    func testResolveRejectsFriendCodeInJoinLink() throws {
        let url = try XCTUnwrap(URL(string: "https://billbandit.app/join/\(SeedData.currentUser.friendCode)"))
        if case .success = InviteLinkService.resolve(url: url) {
            XCTFail("Friend codes are not trip invites")
        }
    }

    func testResolvePastedTextWithSurroundingChatter() {
        let message = "hey! join our trip 🎉 https://billbandit.app/join/\(tripCode) see you there"
        XCTAssertEqual(InviteLinkService.resolve(pastedText: message), .success(tripCode))
    }

    func testResolvePastedBareCode() {
        XCTAssertEqual(InviteLinkService.resolve(pastedText: "  \(tripCode.lowercased()) "), .success(tripCode))
    }

    func testResolvePastedGarbageFails() {
        if case .success = InviteLinkService.resolve(pastedText: "no code here") {
            XCTFail("Garbage must not resolve")
        }
    }
}

import Foundation
import SwiftUI

/// Which backend the app is wired to.
public enum BackendMode: String, Sendable {
    /// In-memory seeded backend. Previews, tests, and development builds.
    case developmentMock
    /// CloudKit — the live multi-user backend (requires container setup,
    /// see docs/BACKEND_SETUP.md).
    case cloudKit
}

/// Dependency container. Built once at launch and handed to the view tree
/// via `.environment(...)`; views and view models pull repositories from
/// here, never construct them.
@Observable
public final class AppEnvironment {
    public let mode: BackendMode
    public let services: BackendServices
    /// Only present in development mode, for the "continue without Apple"
    /// path and test hooks like failure injection.
    public let mockBackend: MockBackend?

    public init(mode: BackendMode, services: BackendServices, mockBackend: MockBackend? = nil) {
        self.mode = mode
        self.services = services
        self.mockBackend = mockBackend
    }

    /// Chooses the backend for this launch:
    ///  * `BB_BACKEND=cloudkit` env var or Release build → CloudKit
    ///  * otherwise (Debug/simulator/previews)         → seeded mock
    public static func detect() -> AppEnvironment {
        let forced = ProcessInfo.processInfo.environment["BB_BACKEND"]
        #if DEBUG
        let wantsCloudKit = forced == "cloudkit"
        #else
        let wantsCloudKit = forced != "mock"
        #endif

        #if canImport(CloudKit)
        if wantsCloudKit {
            let backend = CloudKitBackend()
            return AppEnvironment(mode: .cloudKit, services: backend.services())
        }
        #endif
        return .development()
    }

    /// Seeded development environment (also used by previews).
    public static func development(latencyNanoseconds: UInt64 = 250_000_000) -> AppEnvironment {
        let (backend, services) = MockBackend.services(seeded: true, latencyNanoseconds: latencyNanoseconds)
        return AppEnvironment(mode: .developmentMock, services: services, mockBackend: backend)
    }

    /// Preview convenience: development environment with zero latency.
    public static func preview() -> AppEnvironment {
        development(latencyNanoseconds: 0)
    }

    public var isDevelopment: Bool { mode == .developmentMock }
}

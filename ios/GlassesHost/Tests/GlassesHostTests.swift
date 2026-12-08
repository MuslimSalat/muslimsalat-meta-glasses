import GlassesCore
import MWDATCore
import MWDATDisplay
import MWDATMockDevice
import XCTest
import GlassesDAT

private let london = TimeZone(identifier: "Europe/London")!

private func at(_ text: String) -> Date {
    let f = DateFormatter()
    f.timeZone = london; f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH:mm"
    return f.date(from: text)!
}

private func context() -> GlassesContext {
    let day = GlassesDayTimes(fajr: at("2026-12-06 06:05"), sunrise: at("2026-12-06 07:47"), dhuhr: at("2026-12-06 11:57"),
                              asr: at("2026-12-06 13:37"), maghrib: at("2026-12-06 15:55"), isha: at("2026-12-06 17:33"))
    return GlassesContext(now: at("2026-12-06 13:30"), timeZone: london, placeName: "London", mosqueName: "Regent's Park Mosque",
                          qiblaDegrees: 118.6, today: day)
}

/// Collects tapped actions from any thread.
private final class Taps: @unchecked Sendable {
    private let lock = NSLock()
    private var items: [LensAction] = []
    func add(_ a: LensAction) { lock.lock(); items.append(a); lock.unlock() }
    var all: [LensAction] { lock.lock(); defer { lock.unlock() }; return items }
}

/// Runs the controller against Meta's Mock Device Kit (a simulated Meta Ray-Ban Display): no glasses needed, no Bluetooth audio.
@MainActor
final class MockDisplayTests: XCTestCase {
    private var glasses: (any MockGlasses)?

    override func setUp() async throws {
        try await super.setUp()
        _ = try? Wearables.configure() // the host app already configured it; a second call is harmless
        MockDeviceKit.shared.enable()
        let device = try MockDeviceKit.shared.pairGlasses(model: .metaRayBanDisplay)
        device.powerOn()
        device.unfold()
        device.don()
        glasses = device
        // The device only shows up once powered on and unfolded; wait until it is connected and compatible before creating a session.
        var ready = false
        for _ in 0..<80 where !ready {
            if let id = Wearables.shared.devices.first, let d = Wearables.shared.deviceForIdentifier(id),
               d.linkState == .connected, d.compatibility() == .compatible { ready = true } else { try await Task.sleep(for: .milliseconds(100)) }
        }
        XCTAssertTrue(ready, "the mock glasses never became connected and compatible")
    }

    override func tearDown() async throws {
        await MockDeviceKit.shared.disable()
        glasses = nil
        try await super.tearDown()
    }

    func testShowsACardOnTheLensAndClosesIt() async throws {
        let controller = GlassesDisplayController()
        let shown = await controller.show(LensCards.glance(context()))
        XCTAssertTrue(shown, "status: \(controller.status)")
        XCTAssertEqual(controller.status, .showing)
        controller.close()
        XCTAssertEqual(controller.status, .idle)
    }

    // Taps are not tested here. The mock display's click identifiers are derived from the content it received and are only exposed
    // through Meta's HTTP test client (MWDATMockDeviceTestClient), not the Swift API. The button-to-action mapping is covered in the
    // package's LensRendererTests; the lens-to-phone tap path needs real glasses or that test client.

    /// The object the phone app talks to: it sees the paired glasses, sends the next-prayer card and listens for the voice command.
    func testCoordinatorFindsTheGlassesShowsTheCardAndListens() async throws {
        let device = try XCTUnwrap(glasses)
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "glasses-tests"))
        defaults.removePersistentDomain(forName: "glasses-tests")
        let coordinator = GlassesCoordinator(defaults: defaults)
        coordinator.context = { context() }
        coordinator.start()
        for _ in 0..<50 where coordinator.link != .connected || !coordinator.hasDisplay { try await Task.sleep(for: .milliseconds(100)) }
        XCTAssertEqual(coordinator.link, .connected)
        XCTAssertTrue(coordinator.hasDisplay)
        XCTAssertNotNil(coordinator.glassesName)
        await coordinator.showNext()
        XCTAssertTrue(coordinator.lastShown, coordinator.message ?? "no message")
        for _ in 0..<50 where !device.services.voiceInvocation.hasConnectedApps { try await Task.sleep(for: .milliseconds(100)) }
        XCTAssertTrue(device.services.voiceInvocation.hasConnectedApps)
        coordinator.voiceLaunch = false
        coordinator.close()
    }

    func testVoiceLaunchOpensTheHost() async throws {
        let device = try XCTUnwrap(glasses)
        let voice = GlassesVoiceLaunch()
        var launches = 0
        voice.onLaunch = { launches += 1 }
        let id = try XCTUnwrap(Wearables.shared.devices.first)
        try voice.start(deviceIdentifier: id)
        var connected = false
        for _ in 0..<50 where !connected {
            if device.services.voiceInvocation.hasConnectedApps { connected = true } else { try await Task.sleep(for: .milliseconds(100)) }
        }
        XCTAssertTrue(connected, "the mock glasses never saw the app on the voice channel")
        _ = device.services.voiceInvocation.simulateLaunchAppAction()
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(launches, 1)
        voice.stop()
    }
}

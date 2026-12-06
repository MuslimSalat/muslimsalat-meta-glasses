import GlassesCore
import MWDATCore
import MWDATDisplay
import MWDATMockDevice
import XCTest
@testable import GlassesDAT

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

final class LensRendererTests: XCTestCase {
    func testIconsMapToTheToolkitsOwnIcons() {
        XCTAssertEqual(LensRenderer.icon(.clock), .clock)
        XCTAssertEqual(LensRenderer.icon(.bell), .bell)
        XCTAssertEqual(LensRenderer.icon(.moon), .cloudCrescentMoon)
        XCTAssertEqual(LensRenderer.icon(.compass), .compassNorthUpRed)
    }

    func testGlanceCardHasItsButtonsAndTheyReportTheirActions() throws {
        let taps = Taps()
        let view = LensRenderer.view(for: LensCards.glance(context())) { taps.add($0) }
        let group = try XCTUnwrap(view.children.compactMap { $0 as? ButtonGroup }.first)
        XCTAssertEqual(group.buttons.map(\.label), ["All today", "Close"])
        group.buttons[0].onClick?()
        group.buttons[1].onClick?()
        XCTAssertEqual(taps.all, [.today, .close])
    }

    func testTodayCardHasOneRowPerTimeAndAQiblaLine() {
        let card = LensCards.today(context())
        let view = LensRenderer.view(for: card) { _ in }
        // icon+eyebrow row, six prayer rows, two footnotes, close button.
        XCTAssertEqual(card.rows.count, 6)
        XCTAssertEqual(view.children.count, 1 + 6 + 2 + 1)
    }

    func testEmptyCardStillRenders() {
        let view = LensRenderer.view(for: LensCards.empty()) { _ in }
        XCTAssertFalse(view.children.isEmpty)
    }
}

/// Runs the controller against Meta's Mock Device Kit (a simulated Meta Ray-Ban Display): no glasses needed, no Bluetooth audio.
@MainActor
final class MockDisplayTests: XCTestCase {
    private var glasses: (any MockGlasses)?

    override func setUp() async throws {
        try await super.setUp()
        do { try Wearables.configure() } catch {
            // The toolkit reads its settings (MWDAT) from the host app's Info.plist; a bare test bundle has none.
            throw XCTSkip("Wearables.configure() failed in this test host: \(error)")
        }
        MockDeviceKit.shared.enable()
        let device = try MockDeviceKit.shared.pairGlasses(model: .metaRayBanDisplay)
        device.powerOn()
        device.unfold()
        device.don()
        glasses = device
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

    func testATapOnTheLensReachesTheHost() async throws {
        let controller = GlassesDisplayController()
        var actions: [LensAction] = []
        controller.onAction = { actions.append($0) }
        let shown = await controller.show(LensCards.glance(context()))
        XCTAssertTrue(shown, "status: \(controller.status)")
        let accepted = try XCTUnwrap(glasses).services.display.sendClick(identifier: "All today")
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertTrue(accepted, "the mock display did not know the button")
        XCTAssertEqual(actions, [.today])
        controller.close()
    }

    func testVoiceLaunchOpensTheHost() async throws {
        let device = try XCTUnwrap(glasses)
        let voice = GlassesVoiceLaunch()
        var launches = 0
        voice.onLaunch = { launches += 1 }
        let id = try XCTUnwrap(Wearables.shared.devices.first)
        try voice.start(deviceIdentifier: id)
        XCTAssertTrue(device.services.voiceInvocation.hasConnectedApps)
        _ = device.services.voiceInvocation.simulateLaunchAppAction()
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(launches, 1)
        voice.stop()
    }
}

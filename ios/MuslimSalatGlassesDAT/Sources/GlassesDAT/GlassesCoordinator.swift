import AVFoundation
import Foundation
import GlassesCore
import MWDATCore
import Observation

/// Everything the phone app's "Lens and voice" screen needs, in one object, so the app never touches Meta's toolkit itself.
///
/// The app calls `start()` once at launch, passes callback links to `handle(_:)`, supplies `context` from its saved times and calls
/// `prayerTime(_:)` when it plays an alert. Testers' builds only.
@MainActor @Observable
public final class GlassesCoordinator {
    public enum Link: Equatable, Sendable {
        /// The toolkit could not start or the Meta AI app cannot be used.
        case unavailable
        case notConnected
        case connecting
        /// This app is registered in Meta AI.
        case connected
    }

    public private(set) var link: Link = .notConnected
    /// The paired glasses, once Meta AI reports them.
    public private(set) var glassesName: String?
    public private(set) var hasDisplay = false
    /// The last problem, in words for the settings screen.
    public private(set) var message: String?
    public private(set) var lastShown = false

    public var lensCard: Bool { didSet { defaults.set(lensCard, forKey: Key.lensCard); if !lensCard { controller?.close() } } }
    public var cardAtPrayerTime: Bool { didSet { defaults.set(cardAtPrayerTime, forKey: Key.cardAtPrayerTime) } }
    public var voiceLaunch: Bool { didSet { defaults.set(voiceLaunch, forKey: Key.voiceLaunch); syncVoice() } }

    /// The times to show, read fresh each time. Nil when the app has none saved.
    @ObservationIgnored public var context: () -> GlassesContext? = { nil }
    /// The wearer tapped Stop on the lens.
    @ObservationIgnored public var onStop: () -> Void = {}

    private enum Key {
        static let lensCard = "ms.glasses.lensCard"
        static let cardAtPrayerTime = "ms.glasses.cardAtPrayerTime"
        static let voiceLaunch = "ms.glasses.voiceLaunch"
    }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var wearables: (any WearablesInterface)?
    @ObservationIgnored private var controller: GlassesDisplayController?
    @ObservationIgnored private var voice: GlassesVoiceLaunch?
    @ObservationIgnored private var voiceDevice: DeviceIdentifier?
    @ObservationIgnored private var observers: [Task<Void, Never>] = []
    @ObservationIgnored private var linkTokens: [any AnyListenerToken] = []
    @ObservationIgnored private var closing: Task<Void, Never>?
    @ObservationIgnored private let speaker = AVSpeechSynthesizer()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        lensCard = defaults.object(forKey: Key.lensCard) as? Bool ?? true
        cardAtPrayerTime = defaults.object(forKey: Key.cardAtPrayerTime) as? Bool ?? true
        voiceLaunch = defaults.object(forKey: Key.voiceLaunch) as? Bool ?? true
    }

    /// Configures the toolkit and starts watching. Safe to call more than once.
    public func start() {
        guard wearables == nil else { return }
        do {
            try GlassesDAT.configure()
        } catch {
            // Already configured (tests) is fine; anything else shows up as no registration below.
            NSLog("[Glasses] configure: \(error)")
        }
        let wearables = Wearables.shared
        self.wearables = wearables
        let controller = GlassesDisplayController(wearables: wearables)
        controller.onAction = { [weak self] action in self?.handle(action) }
        controller.onStatus = { [weak self] status in self?.note(status) }
        self.controller = controller
        apply(wearables.registrationState)
        devicesChanged(wearables.devices)
        observers = [
            Task { [weak self] in
                for await state in wearables.registrationStateStream() { self?.apply(state) }
            },
            Task { [weak self] in
                for await devices in wearables.devicesStream() { self?.devicesChanged(devices) }
            },
        ]
    }

    /// Meta AI's answer comes back as a link into the app. Returns whether the link was Meta's.
    @discardableResult
    public func handle(_ url: URL) -> Bool {
        guard let wearables,
              URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains(where: { $0.name == "metaWearablesAction" }) == true
        else { return false }
        Task {
            do { _ = try await wearables.handleUrl(url) } catch { message = error.localizedDescription }
        }
        return true
    }

    /// Opens Meta AI so the wearer can allow this app.
    public func connect() async {
        start()
        message = nil
        do { try await wearables?.startRegistration() } catch { message = error.localizedDescription }
    }

    public func disconnect() async {
        message = nil
        controller?.close()
        do { try await wearables?.startUnregistration() } catch { message = error.localizedDescription }
    }

    /// The next-prayer card.
    public func showNext() async {
        let c = context()
        await show(c.map { LensCards.glance($0) } ?? LensCards.empty(), seconds: GlassesPlanner.silentCardSeconds)
    }

    public func showToday() async {
        let c = context()
        await show(c.map { LensCards.today($0) } ?? LensCards.empty(), seconds: GlassesPlanner.silentCardSeconds)
    }

    /// The phone is sounding an alert: send its card, if the wearer asked for that.
    public func prayerTime(_ alert: GlassesAlert, sound: GlassesSound?) async {
        guard link == .connected, hasDisplay, lensCard, cardAtPrayerTime, let c = context() else { return }
        await show(LensCards.alert(alert, c), seconds: GlassesPlanner.cardSeconds(for: sound))
    }

    public func close() {
        closing?.cancel()
        controller?.close()
    }

    private func show(_ card: LensCard, seconds: TimeInterval) async {
        guard let controller else { return }
        message = nil
        closing?.cancel()
        lastShown = await controller.show(card)
        guard lastShown else { return }
        closing = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { self?.controller?.close() }
        }
    }

    private func handle(_ action: LensAction) {
        switch action {
        case .today: Task { await showToday() }
        case .retry: Task { await showNext() }
        case .stop:
            onStop()
            close()
        case .dismiss, .ok, .close: close()
        }
    }

    private func note(_ status: GlassesDisplayController.Status) {
        switch status {
        case .unavailable(let text): message = text
        case .glassesUpdateRequired: message = "Update your glasses in the Meta AI app, then try again."
        case .idle, .connecting, .showing: break
        }
    }

    private func apply(_ state: RegistrationState) {
        switch state {
        case .unavailable: link = .unavailable
        case .available: link = .notConnected
        case .registering: link = .connecting
        case .registered: link = .connected
        @unknown default: link = .unavailable
        }
        syncVoice()
    }

    private func devicesChanged(_ identifiers: [DeviceIdentifier]) {
        guard let wearables else { return }
        let devices = identifiers.compactMap { wearables.deviceForIdentifier($0) }
        // A pair with a display wins over one without, a connected pair over one in its case.
        let best = devices.max { rank($0) < rank($1) }
        glassesName = best?.nameOrId()
        hasDisplay = best?.supportsDisplay() ?? false
        linkTokens = devices.map { device in
            device.addLinkStateListener { [weak self] _ in
                Task { @MainActor in self?.syncVoice() }
            }
        }
        syncVoice()
    }

    private func rank(_ device: Device) -> Int {
        (device.supportsDisplay() ? 2 : 0) + (device.linkState == .connected ? 1 : 0)
    }

    /// "Hey Meta, start MuslimSalat" listens on one connected pair while registered and switched on.
    private func syncVoice() {
        guard let wearables else { return }
        let target: DeviceIdentifier? = (voiceLaunch && link == .connected)
            ? wearables.devices.first { wearables.deviceForIdentifier($0)?.linkState == .connected }
            : nil
        guard target != voiceDevice else { return }
        voice?.stop()
        voice = nil
        voiceDevice = nil
        guard let target else { return }
        let voice = GlassesVoiceLaunch(wearables: wearables)
        voice.onLaunch = { [weak self] in self?.launchedByVoice() }
        voice.onError = { [weak self] text in self?.message = text }
        do {
            try voice.start(deviceIdentifier: target)
            self.voice = voice
            voiceDevice = target
        } catch {
            message = error.localizedDescription
        }
    }

    private func launchedByVoice() {
        let c = context()
        say(c.map { SpokenLines.nextPrayer($0) } ?? "I have no prayer times yet. Open MuslimSalat on your phone once.")
        if lensCard, hasDisplay { Task { await showNext() } }
    }

    /// Spoken on whatever the phone is playing through, which is the glasses while they are worn.
    private func say(_ line: String) {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
        speaker.speak(AVSpeechUtterance(string: line))
    }
}

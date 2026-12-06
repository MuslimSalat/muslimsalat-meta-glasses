import GlassesCore
import MWDATCore

/// "Hey Meta, start MuslimSalat": the glasses ask the phone app to open, and the app answers once. Experimental in the toolkit, so
/// testers only; it cannot go to a production release channel yet.
@MainActor
public final class GlassesVoiceLaunch {
    public private(set) var isRunning = false
    /// Called for each launch request. Show the next-prayer card here (`LensCards.glance`).
    public var onLaunch: (() -> Void)?
    public var onError: ((String) -> Void)?

    private let wearables: any WearablesInterface
    private var stream: VoiceInvocationsStream?
    private var invocationToken: AnyListenerToken?
    private var errorToken: AnyListenerToken?

    public init(wearables: any WearablesInterface = Wearables.shared) {
        self.wearables = wearables
    }

    /// Starts listening on one device. Throws the toolkit's error (for example the device is not connected).
    public func start(deviceIdentifier: DeviceIdentifier) throws {
        stop()
        let stream = try VoiceInvocationsStream(wearables: wearables)
        self.stream = stream
        // Listeners first, then start, so nothing is missed.
        invocationToken = stream.invocationsPublisher.listen { [weak self] invocation in
            // LaunchApp is the only invocation the toolkit delivers today; anything else has no handle to answer.
            guard let launch = invocation as? LaunchApp else { return }
            Task { @MainActor in self?.onLaunch?() }
            // Every delivered invocation must be answered exactly once.
            Task { _ = await launch.responseHandle.sendSuccess(actionOutput: nil) }
        }
        errorToken = stream.errorPublisher.listen { [weak self] error in
            let message = error.localizedDescription
            Task { @MainActor in self?.onError?(message) }
        }
        try stream.start(deviceIdentifier: deviceIdentifier)
        isRunning = true
    }

    public func stop() {
        stream?.stop()
        stream = nil
        invocationToken = nil
        errorToken = nil
        isRunning = false
    }
}

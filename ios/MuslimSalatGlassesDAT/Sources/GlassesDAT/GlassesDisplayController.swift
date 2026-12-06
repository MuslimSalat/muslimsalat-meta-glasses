import Foundation
import GlassesCore
import MWDATCore
import MWDATDisplay

/// Shows `LensCard`s on a Meta Ray-Ban Display and reports button taps. Beta (testers) builds only.
///
/// Follows Meta's Display lifecycle: a `DeviceSession` on a display-capable device, wait for `.started`, add and start `Display`, wait for
/// its `.started`, then send. Each send replaces everything on the lens (the lens dims at 20 s and sleeps at 25 s; the wearer must start the
/// display session on the glasses, so a send can fail or wait; that shows up in `status`).
@MainActor
public final class GlassesDisplayController {
    public enum Status: Equatable, Sendable {
        case idle
        case connecting
        case showing
        /// No display-capable glasses are connected, or the toolkit reported an error. The text is for the settings screen.
        case unavailable(String)
        /// The DAT app on the glasses needs an update (Meta AI app).
        case glassesUpdateRequired
    }

    public private(set) var status: Status = .idle { didSet { if status != oldValue { onStatus?(status) } } }
    /// Called when the wearer taps a button. `.close` also closes the session here; the host decides what the others do.
    public var onAction: ((LensAction) -> Void)?
    public var onStatus: ((Status) -> Void)?

    /// How long to wait for the session and the display to start before giving up.
    public var connectTimeout: Duration = .seconds(15)

    private let wearables: any WearablesInterface
    private var session: DeviceSession?
    private var display: Display?
    private var errorTask: Task<Void, Never>?
    private var stateToken: AnyListenerToken?
    private var connecting: Task<Bool, Never>?

    public init(wearables: any WearablesInterface = Wearables.shared) {
        self.wearables = wearables
    }

    /// Sends one card. Connects first if needed. Returns whether the card reached the lens.
    @discardableResult
    public func show(_ card: LensCard) async -> Bool {
        guard await connectIfNeeded(), let display else { return false }
        do {
            let view = LensRenderer.view(for: card) { [weak self] action in
                Task { @MainActor in self?.handle(action) }
            }
            try await display.send(view)
            status = .showing
            return true
        } catch {
            status = .unavailable((error as? DisplayError)?.description ?? error.localizedDescription)
            return false
        }
    }

    /// Clears the lens and ends the session. Safe to call when nothing is open.
    public func close() {
        connecting?.cancel()
        connecting = nil
        errorTask?.cancel()
        errorTask = nil
        stateToken = nil
        display?.stop() // Display first, then its session
        session?.stop()
        display = nil
        session = nil
        status = .idle
    }

    private func handle(_ action: LensAction) {
        onAction?(action)
        if action == .close { close() }
    }

    private func connectIfNeeded() async -> Bool {
        if display != nil { return true }
        if let connecting { return await connecting.value }
        let task = Task { await self.connect() }
        connecting = task
        let ok = await task.value
        connecting = nil
        return ok
    }

    private func connect() async -> Bool {
        status = .connecting
        do {
            let selector = AutoDeviceSelector(wearables: wearables, filter: { $0.supportsDisplay() })
            // The selector fills in from the device stream; wait for it to pick a glasses before creating the session.
            let picked = Task<Bool, Never> {
                for await id in selector.activeDeviceStream() where id != nil { return true }
                return false
            }
            guard await Self.within(connectTimeout, picked) else { throw DeviceSessionError.noEligibleDevice }
            let session = try wearables.createSession(deviceSelector: selector)
            self.session = session
            errorTask = Task { [weak self] in
                for await error in session.errorStream() {
                    if case .datAppOnTheGlassesUpdateRequired = error {
                        await MainActor.run { self?.status = .glassesUpdateRequired }
                    } else {
                        await MainActor.run { self?.status = .unavailable(error.localizedDescription) }
                    }
                }
            }
            let states = session.stateStream()
            let started = Task<Bool, Never> {
                for await state in states where state == .started { return true }
                return false
            }
            do {
                try session.start()
            } catch {
                started.cancel()
                throw error
            }
            guard await Self.within(connectTimeout, started) else { throw ConnectError.timedOut("The glasses did not start a session.") }

            let display = try session.addDisplay()
            self.display = display
            let displayStarted = AsyncStream<Bool> { continuation in
                stateToken = display.statePublisher.listen { state in
                    if state == .started { continuation.yield(true); continuation.finish() }
                }
            }
            display.start()
            let ready = Task<Bool, Never> {
                for await _ in displayStarted { return true }
                return false
            }
            guard await Self.within(connectTimeout, ready) else { throw ConnectError.timedOut("The lens did not start. Start the display session on your glasses.") }
            return true
        } catch DeviceSessionError.datAppOnTheGlassesUpdateRequired {
            tearDown(.glassesUpdateRequired)
        } catch ConnectError.timedOut(let message) {
            tearDown(.unavailable(message))
        } catch DeviceSessionError.noEligibleDevice {
            tearDown(.unavailable("No glasses with a display are connected."))
        } catch {
            tearDown(.unavailable(error.localizedDescription))
        }
        return false
    }

    private func tearDown(_ final: Status) {
        close()
        status = final
    }

    private enum ConnectError: Error { case timedOut(String) }

    /// The task's result, or false if it does not finish within `limit`.
    private static func within(_ limit: Duration, _ task: Task<Bool, Never>) async -> Bool {
        await withTaskGroup(of: Bool.self) { group in
            group.addTask { await task.value }
            group.addTask {
                try? await Task.sleep(for: limit)
                task.cancel()
                return false
            }
            let first = await group.next() ?? false
            group.cancelAll()
            return first
        }
    }
}

// The iPhone app's side of the glasses module. It lives here, outside the app's folder, and is compiled only into the testers'
// project that `../testers.py` writes. Store builds never see this file or Meta's toolkit.
import SwiftUI
import GlassesDAT
import MuslimSalatKit
import MuslimSalatUI

@MainActor
enum GlassesFeature {
    static let coordinator = GlassesCoordinator()

    static func start() {
        coordinator.context = { context(AppModel.shared) }
        coordinator.onStop = { AppModel.shared.stopAdhan() }
        coordinator.start()
    }

    /// The app is about to play the adhan.
    static func prayerTime(_ session: AdhanSession) {
        let model = AppModel.shared
        guard let timetable = model.timetable, let prayer = GlassesPrayer(rawValue: session.prayer.rawValue) else { return }
        let day = LocalDay(session.time, in: timetable.timeZone)
        guard let times = timetable[day] else { return }
        let alert = GlassesAlert(kind: .prayer(prayer), fireDate: session.time, eventTime: session.time, imsak: times.separateImsak,
                                 fajr: times.fajr, isRamadan: timetable.isRamadan(day, adjustment: model.settings.hijriAdjustment),
                                 isIftar: session.isIftar, isJumuah: session.isJumuah)
        Task { await coordinator.prayerTime(alert, sound: .fullAdhan) }
    }

    /// The saved times in the shape the lens cards read. Nil before a place has been chosen.
    static func context(_ model: AppModel) -> GlassesContext? {
        guard let timetable = model.timetable else { return nil }
        let now = model.now()
        let today = LocalDay(now, in: timetable.timeZone)
        func times(_ day: LocalDay) -> GlassesDayTimes? {
            guard let d = timetable[day] else { return nil }
            let hijri = timetable.hijri(for: day, adjustment: model.settings.hijriAdjustment)
            return GlassesDayTimes(fajr: d[.fajr], sunrise: d[.sunrise], dhuhr: d[.dhuhr], asr: d[.asr], maghrib: d[.maghrib],
                                   isha: d[.isha], imsak: d.separateImsak,
                                   ramadanDay: hijri?.isRamadan == true ? hijri?.day : nil)
        }
        return GlassesContext(now: now, timeZone: timetable.timeZone, placeName: model.placeName, mosqueName: model.methodName,
                              qiblaDegrees: timetable.info.qibla, use24Hour: model.clock.use24Hour,
                              today: times(today), tomorrow: times(today.adding(days: 1)))
    }

    static var rowValue: String { coordinator.link == .connected ? "On" : "Off" }
}

/// Settings, Glasses. The "Lens and voice" board of the approved design. English only, as it is for testers.
struct GlassesSettingsView: View {
    @State private var glasses = GlassesFeature.coordinator
    @State private var busy = false

    var body: some View {
        @Bindable var glasses = glasses
        List {
            Section {
                RowLabel(title: glasses.glassesName ?? "Meta glasses", subtitle: subtitle, value: state, icon: "eyeglasses")
                    .accessibilityIdentifier("glasses-state")
                if glasses.link != .connected {
                    Button("Connect through Meta AI") { run { await glasses.connect() } }
                        .buttonStyle(GoldButton())
                        .disabled(busy || glasses.link == .connecting)
                        .accessibilityIdentifier("glasses-connect")
                }
            } header: {
                Text(verbatim: "Test version")
            }
            .listRowBackground(Theme.card)

            Section {
                Toggle(isOn: $glasses.lensCard) {
                    RowLabel(title: "Lens card", subtitle: "Meta Ray-Ban Display only")
                }
                Toggle(isOn: $glasses.cardAtPrayerTime) {
                    RowLabel(title: "Card at prayer time", subtitle: "Sent when the app plays the adhan")
                }
                .disabled(!glasses.lensCard)
                Toggle(isOn: $glasses.voiceLaunch) {
                    RowLabel(title: "“Hey Meta, start MuslimSalat”", subtitle: "Speaks the next prayer", icon: "mic")
                }
            }
            .tint(Theme.gold)
            .listRowBackground(Theme.card)

            if glasses.link == .connected {
                Section {
                    Button("Show on glasses now") { run { await glasses.showNext() } }
                        .buttonStyle(GoldButton())
                        .disabled(busy || !glasses.lensCard)
                        .accessibilityIdentifier("glasses-show")
                    Button { run { await glasses.disconnect() } } label: {
                        RowLabel(title: "Disconnect", subtitle: "Removes access in Meta AI")
                    }
                }
                .listRowBackground(Theme.card)
            }

            Section {
                if let message = glasses.message {
                    NoteBox(icon: "exclamationmark.triangle", kind: .warn, text: message) { EmptyView() }
                }
                NoteBox(icon: "info.circle", text: "A card at prayer time appears only while MuslimSalat is running. Meta may collect data about the connection; the toolkit's analytics are switched off.") { EmptyView() }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
        }
        .themedList()
        .navigationTitle(Text(verbatim: "Glasses"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var subtitle: String {
        switch glasses.link {
        case .connected: "Connected through Meta AI"
        case .connecting: "Waiting for Meta AI"
        case .notConnected: "Pair your glasses in the Meta AI app first"
        case .unavailable: "Install or update the Meta AI app"
        }
    }

    private var state: String {
        glasses.link == .connected ? "Connected" : "Off"
    }

    private func run(_ work: @escaping () async -> Void) {
        busy = true
        Task {
            await work()
            busy = false
        }
    }
}

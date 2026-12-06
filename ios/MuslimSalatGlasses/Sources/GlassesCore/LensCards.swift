import Foundation

public enum LensIcon: String, Sendable { case clock, bell, moon, compass }

public enum LensAction: String, Sendable { case stop, dismiss, close, today, ok, retry }

public struct LensButton: Equatable, Sendable {
    public var action: LensAction
    public var label: String
    public var primary: Bool
}

public struct LensRow: Equatable, Sendable {
    public enum State: String, Sendable { case past, next, upcoming }
    public var label: String
    public var note: String?
    public var time: String
    public var state: State
}

/// A card for the 600x600 lens, as plain data. The Meta adapter turns it into the toolkit's FlexBox, Text, Icon and Button.
public struct LensCard: Equatable, Sendable {
    public enum Kind: String, Sendable { case next, today, alert, reminder, suhoor, imsak, empty }
    public var kind: Kind
    public var icon: LensIcon
    public var eyebrow: String
    public var heading: String
    public var body: String
    public var rows: [LensRow] = []
    public var footnotes: [String] = []
    public var buttons: [LensButton] = []
}

public struct Moment: Equatable, Sendable {
    public var prayer: GlassesPrayer
    public var time: Date
    public var isIftar: Bool
    public var ramadanDay: Int?
}

public enum LensCards {
    private static func clock(_ date: Date, _ c: GlassesContext) -> String {
        TimeText.clock(date, zone: c.timeZone, use24Hour: c.use24Hour)
    }

    /// The next of the five prayers after now: today's, else tomorrow's Fajr. Nil when no times are saved.
    public static func nextMoment(_ c: GlassesContext) -> Moment? {
        for day in [c.today, c.tomorrow].compactMap({ $0 }) {
            for prayer in GlassesPrayer.five where day[prayer] > c.now {
                return Moment(prayer: prayer, time: day[prayer], isIftar: day.isRamadan && prayer == .maghrib,
                              ramadanDay: day.ramadanDay)
            }
        }
        return nil
    }

    private static let close = LensButton(action: .close, label: "Close", primary: false)
    private static let allToday = LensButton(action: .today, label: "All today", primary: false)

    public static func empty() -> LensCard {
        LensCard(kind: .empty, icon: .clock, eyebrow: "MuslimSalat", heading: "No times yet",
                 body: "Open MuslimSalat on your phone once to choose a place.",
                 buttons: [LensButton(action: .close, label: "Close", primary: true), LensButton(action: .retry, label: "Retry", primary: false)])
    }

    /// Next prayer and countdown.
    public static func glance(_ c: GlassesContext) -> LensCard {
        guard let next = nextMoment(c) else { return empty() }
        let minutes = TimeText.minutes(until: next.time, from: c.now)
        let name = next.isIftar ? "Iftar" : next.prayer.title
        var footnotes = [c.timesLine]
        if next.isIftar { footnotes[0] = "Maghrib · " + c.timesLine }
        return LensCard(kind: .next, icon: next.ramadanDay == nil ? .clock : .moon,
                        eyebrow: next.ramadanDay.map { "Ramadan \($0)" } ?? "Next prayer",
                        heading: "\(name) \(clock(next.time, c))", body: TimeText.countdown(minutes), footnotes: footnotes,
                        buttons: [LensButton(action: .today, label: "All today", primary: true), close])
    }

    /// Today's times. Past ones dimmed, the next marked.
    public static func today(_ c: GlassesContext) -> LensCard {
        guard let day = c.today else { return empty() }
        let next = nextMoment(c)
        func state(_ prayer: GlassesPrayer, _ time: Date) -> LensRow.State {
            if let next, next.prayer == prayer, next.time == time { return .next }
            return time <= c.now ? .past : .upcoming
        }
        var rows: [LensRow] = []
        if day.isRamadan, let imsak = day.imsak {
            rows.append(LensRow(label: "Imsak", note: "stop eating soon", time: clock(imsak, c), state: imsak <= c.now ? .past : .upcoming))
        }
        let ramadan = day.isRamadan
        for prayer in GlassesPrayer.allCases {
            var label = prayer.title
            var note: String?
            if prayer == .fajr, ramadan { note = "suhoor ends" }
            if prayer == .dhuhr, c.isFriday { label = "Jumu'ah" }
            if prayer == .maghrib, ramadan { label = "Iftar — Maghrib" }
            rows.append(LensRow(label: label, note: note, time: clock(day[prayer], c), state: state(prayer, day[prayer])))
        }
        var footnotes: [String] = []
        if let q = c.qiblaDegrees { footnotes.append("Qibla \(Int(q.rounded()))° from north") }
        footnotes.append(c.timesLine)
        return LensCard(kind: .today, icon: day.isRamadan ? .moon : .clock,
                        eyebrow: day.ramadanDay.map { "Ramadan \($0) · \(c.placeName)" } ?? "Today · \(c.placeName)",
                        heading: "", body: "", rows: rows, footnotes: footnotes, buttons: [close])
    }

    /// The card that goes with an alert sound.
    public static func alert(_ alert: GlassesAlert, _ c: GlassesContext) -> LensCard {
        let zone = c.timeZone, h24 = c.use24Hour
        func t(_ d: Date) -> String { TimeText.clock(d, zone: zone, use24Hour: h24) }
        let ok = LensButton(action: .ok, label: "OK", primary: true)
        let ramadanLabel = c.today?.ramadanDay.map { "Ramadan \($0)" }
        switch alert.kind {
        case .prayer(let prayer):
            let stop = [LensButton(action: .stop, label: "Stop", primary: true), LensButton(action: .dismiss, label: "Dismiss", primary: false)]
            if alert.isIftar {
                return LensCard(kind: .alert, icon: .moon, eyebrow: ramadanLabel ?? "Ramadan", heading: "Iftar — Maghrib",
                                body: t(alert.eventTime), footnotes: [c.timesLine], buttons: stop)
            }
            if prayer == .fajr, alert.isRamadan, alert.imsak == nil {
                return LensCard(kind: .alert, icon: .moon, eyebrow: ramadanLabel ?? "Ramadan", heading: "Fajr",
                                body: "\(t(alert.eventTime)) · suhoor has ended", footnotes: [c.timesLine], buttons: stop)
            }
            return LensCard(kind: .alert, icon: .bell, eyebrow: alert.isJumuah ? "Time to pray · Friday" : "Time to pray",
                            heading: alert.isJumuah ? "Jumu'ah" : prayer.title, body: t(alert.eventTime), footnotes: [c.timesLine], buttons: stop)
        case .preReminder(let prayer, let minutes):
            let name = alert.isIftar ? "Iftar" : (alert.isJumuah ? "Jumu'ah" : prayer.title)
            return LensCard(kind: .reminder, icon: .clock, eyebrow: "Reminder", heading: "\(name) in \(minutes) min",
                            body: t(alert.eventTime), footnotes: [c.timesLine], buttons: [ok, allToday])
        case .suhoor(let minutes):
            if let imsak = alert.imsak {
                return LensCard(kind: .suhoor, icon: .moon, eyebrow: "Suhoor reminder", heading: "Imsak in \(minutes) min",
                                body: "Imsak \(t(imsak)) · Fajr \(t(alert.fajr))", footnotes: [c.timesLine], buttons: [ok, allToday])
            }
            return LensCard(kind: .suhoor, icon: .moon, eyebrow: "Suhoor reminder", heading: "Fajr in \(minutes) min",
                            body: "Suhoor ends at Fajr, \(t(alert.fajr))", footnotes: [c.timesLine], buttons: [ok, allToday])
        case .imsak:
            return LensCard(kind: .imsak, icon: .moon, eyebrow: "Imsak", heading: "Stop eating soon",
                            body: "Fajr ends suhoor at \(t(alert.fajr))", footnotes: [c.timesLine], buttons: [ok, allToday])
        }
    }
}

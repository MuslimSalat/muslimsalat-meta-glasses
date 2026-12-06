import Foundation

/// Clock and countdown text. Times are always read in the place's own zone.
public enum TimeText {
    public static func clock(_ date: Date, zone: TimeZone, use24Hour: Bool, withMeridiem: Bool = true) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let mm = minute < 10 ? "0\(minute)" : "\(minute)"
        if use24Hour { return (hour < 10 ? "0\(hour)" : "\(hour)") + ":" + mm }
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return "\(h12):\(mm)" + (withMeridiem ? (hour < 12 ? " am" : " pm") : "")
    }

    /// Whole minutes to go, rounded up, never below 1.
    public static func minutes(until date: Date, from now: Date) -> Int {
        max(1, Int((date.timeIntervalSince(now) / 60).rounded(.up)))
    }

    /// "in 42 min", "in 1 h 05 min", "in 2 h".
    public static func countdown(_ minutes: Int) -> String {
        if minutes < 60 { return "in \(minutes) min" }
        let h = minutes / 60, m = minutes % 60
        return m == 0 ? "in \(h) h" : "in \(h) h \(m < 10 ? "0\(m)" : "\(m)") min"
    }

    /// "in 42 minutes", "in 1 hour 5 minutes", "in 2 hours".
    public static func spokenCountdown(_ minutes: Int) -> String {
        func unit(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }
        if minutes < 60 { return "in " + unit(minutes, "minute") }
        let h = minutes / 60, m = minutes % 60
        return m == 0 ? "in " + unit(h, "hour") : "in " + unit(h, "hour") + " " + unit(m, "minute")
    }
}

public enum GlassesSound: Equatable, Sendable {
    case adhanOpening
    case fullAdhan
    /// A chime and then, if wanted, one spoken line.
    case chime(line: String?)
}

/// Which recording an adhan sound plays. Fajr has its own recording (apps/SPEC.md section 3); every other prayer keeps the standard one.
public enum AdhanRecording {
    /// The file stem: the full recording, or its 18 second opening cut from the same file.
    public static func name(for alert: GlassesAlert, sound: GlassesSound) -> String? {
        guard case .prayer(let prayer) = alert.kind else { return nil }
        let stem = prayer == .fajr ? "adhan-fajr" : "adhan"
        switch sound {
        case .adhanOpening: return stem + "-short"
        case .fullAdhan: return stem
        case .chime: return nil
        }
    }
}

public enum GlassesPlanner {
    /// An alert later than this (the phone was off or asleep) plays nothing in the glasses.
    public static let lateLimit: TimeInterval = 5 * 60
    public static let adhanOpeningSeconds: TimeInterval = 18
    public static let fullAdhanSeconds: TimeInterval = 213
    public static let silentCardSeconds: TimeInterval = 60

    /// The sound for one alert, or nil for silence in the glasses. `glassesActive` is "your glasses are connected" on Android and
    /// the "Wearing my glasses" switch on iPhone.
    public static func sound(for alert: GlassesAlert, settings: GlassesSettings, glassesActive: Bool, now: Date,
                             zone: TimeZone) -> GlassesSound? {
        guard settings.alertsOnGlasses, glassesActive else { return nil }
        guard now.timeIntervalSince(alert.fireDate) <= lateLimit else { return nil }
        let line = settings.speakName ? SpokenLines.alert(alert, zone: zone, use24Hour: settings.use24Hour) : nil
        switch alert.kind {
        case .prayer(let prayer):
            guard prayer.isPrayer else { return nil }
            switch alert.phoneMode {
            case .adhan:
                switch settings.sound {
                case .adhanOpening: return .adhanOpening
                case .fullAdhan: return .fullAdhan
                case .chime: return .chime(line: line)
                case .asPhone: return nil
                }
            case .chime:
                return settings.sound == .asPhone ? nil : .chime(line: line)
            case .vibrate, .silent, .off:
                return nil
            }
        case .preReminder, .suhoor, .imsak:
            // Never an adhan.
            return settings.sound == .asPhone ? nil : .chime(line: line)
        }
    }

    /// How long the display session should stay open for an alert card.
    public static func cardSeconds(for sound: GlassesSound?) -> TimeInterval {
        switch sound {
        case .adhanOpening: adhanOpeningSeconds + 2
        case .fullAdhan: fullAdhanSeconds + 2
        case .chime: 12
        case nil: silentCardSeconds
        }
    }
}

public enum SpokenLines {
    public static let test = "MuslimSalat. Your prayer alerts will sound here."

    public static func alert(_ alert: GlassesAlert, zone: TimeZone, use24Hour: Bool) -> String {
        func spoken(_ date: Date) -> String { TimeText.clock(date, zone: zone, use24Hour: use24Hour, withMeridiem: false) }
        func name(_ prayer: GlassesPrayer) -> String {
            if alert.isIftar, prayer == .maghrib { return "Iftar" }
            if alert.isJumuah, prayer == .dhuhr { return "Jumu'ah" }
            return prayer.title
        }
        switch alert.kind {
        case .prayer(let prayer):
            if alert.isIftar, prayer == .maghrib { return "Iftar. It's time for Maghrib." }
            if prayer == .fajr, alert.isRamadan, alert.imsak == nil { return "It's time for Fajr. Suhoor has ended." }
            return "It's time for \(name(prayer))."
        case .preReminder(let prayer, let minutes):
            return "\(name(prayer)) in \(minutes) minutes."
        case .suhoor(let minutes):
            if let imsak = alert.imsak { return "Suhoor reminder. Imsak is in \(minutes) minutes, at \(spoken(imsak))." }
            return "Suhoor reminder. Fajr is in \(minutes) minutes, at \(spoken(alert.fajr))."
        case .imsak:
            return "Imsak. Stop eating soon. Fajr ends suhoor at \(spoken(alert.fajr))."
        }
    }

    /// The answer after "Hey Meta, start MuslimSalat".
    public static func nextPrayer(_ context: GlassesContext) -> String {
        guard let next = LensCards.nextMoment(context) else { return "I have no prayer times yet. Open MuslimSalat on your phone once." }
        let when = TimeText.clock(next.time, zone: context.timeZone, use24Hour: context.use24Hour, withMeridiem: false)
        let minutes = TimeText.minutes(until: next.time, from: context.now)
        let away = TimeText.spokenCountdown(minutes)
        if next.isIftar { return "Iftar is at \(when), \(away)." }
        return "Next prayer is \(next.prayer.title) at \(when), \(away). Times from \(shortMosque(context.mosqueName))."
    }

    /// "Regent's Park Mosque (London Central Mosque)" is too long to say.
    static func shortMosque(_ name: String) -> String {
        if let paren = name.firstIndex(of: "("), paren > name.startIndex {
            return name[..<paren].trimmingCharacters(in: .whitespaces)
        }
        return name
    }
}

import Foundation

/// The six moments of a day. Sunrise ends Fajr and never has a sound in the glasses.
public enum GlassesPrayer: String, CaseIterable, Sendable {
    case fajr, sunrise, dhuhr, asr, maghrib, isha

    public static let five: [GlassesPrayer] = [.fajr, .dhuhr, .asr, .maghrib, .isha]
    public var isPrayer: Bool { self != .sunrise }
    public var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}

/// How the phone app alerts for one prayer (the phone's own setting; the glasses follow it).
public enum PhoneAlertMode: String, Sendable {
    case adhan, chime, vibrate, silent, off
}

/// What the user chose to hear in the glasses.
public enum GlassesSoundChoice: String, Sendable {
    /// The 18 second opening of the adhan.
    case adhanOpening
    /// Android only.
    case fullAdhan
    case chime
    /// Leave the alert exactly as the phone makes it (iPhone default).
    case asPhone
}

public struct GlassesSettings: Equatable, Sendable {
    public var alertsOnGlasses = false
    public var sound: GlassesSoundChoice = .adhanOpening
    public var speakName = true
    /// Lens card for Meta Ray-Ban Display (test builds only).
    public var lensCard = false
    public var cardAtPrayerTime = false
    public var use24Hour = false

    public init() {}
}

/// One alert from the phone's schedule, as the phone app already plans it.
public struct GlassesAlert: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case prayer(GlassesPrayer)
        case preReminder(GlassesPrayer, minutes: Int)
        case suhoor(minutes: Int)
        case imsak
    }

    public var kind: Kind
    /// The phone's mode for this prayer; Suhoor, Imsak and reminders are always chimes.
    public var phoneMode: PhoneAlertMode
    public var fireDate: Date
    /// The time being announced (the prayer, or Imsak/Fajr for a Suhoor reminder).
    public var eventTime: Date
    /// Imsak when it is its own time before Fajr; nil where Imsak equals Fajr.
    public var imsak: Date?
    public var fajr: Date
    public var isRamadan = false
    /// Maghrib in Ramadan: the one alert is called Iftar.
    public var isIftar = false
    public var isJumuah = false

    public init(kind: Kind, phoneMode: PhoneAlertMode = .adhan, fireDate: Date, eventTime: Date, imsak: Date? = nil, fajr: Date,
                isRamadan: Bool = false, isIftar: Bool = false, isJumuah: Bool = false) {
        self.kind = kind
        self.phoneMode = phoneMode
        self.fireDate = fireDate
        self.eventTime = eventTime
        self.imsak = imsak
        self.fajr = fajr
        self.isRamadan = isRamadan
        self.isIftar = isIftar
        self.isJumuah = isJumuah
    }
}

/// One day's times at the place (already converted to absolute dates by the phone app).
public struct GlassesDayTimes: Equatable, Sendable {
    public var fajr: Date
    public var sunrise: Date
    public var dhuhr: Date
    public var asr: Date
    public var maghrib: Date
    public var isha: Date
    /// Only where Imsak is its own, earlier time (a few countries). Nil where Imsak equals Fajr.
    public var imsak: Date?
    /// 1...30 in Ramadan, nil otherwise.
    public var ramadanDay: Int?

    public init(fajr: Date, sunrise: Date, dhuhr: Date, asr: Date, maghrib: Date, isha: Date, imsak: Date? = nil, ramadanDay: Int? = nil) {
        self.fajr = fajr; self.sunrise = sunrise; self.dhuhr = dhuhr; self.asr = asr
        self.maghrib = maghrib; self.isha = isha; self.imsak = imsak; self.ramadanDay = ramadanDay
    }

    public subscript(_ prayer: GlassesPrayer) -> Date {
        switch prayer {
        case .fajr: fajr
        case .sunrise: sunrise
        case .dhuhr: dhuhr
        case .asr: asr
        case .maghrib: maghrib
        case .isha: isha
        }
    }

    public var isRamadan: Bool { ramadanDay != nil }
}

/// Everything the cards and spoken answers need, handed over by the phone app.
public struct GlassesContext: Sendable {
    public var now: Date
    /// The place's time zone (`timezone_name`), never the device's.
    public var timeZone: TimeZone
    public var placeName: String
    /// `prayer_method_name`, as the server answered.
    public var mosqueName: String
    public var qiblaDegrees: Double?
    public var use24Hour: Bool
    public var today: GlassesDayTimes?
    public var tomorrow: GlassesDayTimes?

    public init(now: Date, timeZone: TimeZone, placeName: String, mosqueName: String, qiblaDegrees: Double? = nil,
                use24Hour: Bool = false, today: GlassesDayTimes?, tomorrow: GlassesDayTimes? = nil) {
        self.now = now; self.timeZone = timeZone; self.placeName = placeName; self.mosqueName = mosqueName
        self.qiblaDegrees = qiblaDegrees; self.use24Hour = use24Hour; self.today = today; self.tomorrow = tomorrow
    }

    public var timesLine: String { "Times: \(mosqueName)" }
    public var isFriday: Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.component(.weekday, from: now) == 6
    }
}

import XCTest
@testable import GlassesCore

private let london = TimeZone(identifier: "Europe/London")!
private let jakarta = TimeZone(identifier: "Asia/Jakarta")!

/// "2026-12-06 13:37" in the given zone.
private func at(_ text: String, _ zone: TimeZone = london) -> Date {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = zone
    f.dateFormat = "yyyy-MM-dd HH:mm"
    return f.date(from: text)!
}

// London, Sunday 6 December 2026 (live API answer): imsak equals fajr.
private func londonDay(_ date: String = "2026-12-06", ramadanDay: Int? = nil, times: [String] = ["06:05", "07:47", "11:57", "13:37", "15:55", "17:33"]) -> GlassesDayTimes {
    func d(_ i: Int) -> Date { at("\(date) \(times[i])") }
    return GlassesDayTimes(fajr: d(0), sunrise: d(1), dhuhr: d(2), asr: d(3), maghrib: d(4), isha: d(5), ramadanDay: ramadanDay)
}

private let regents = "Regent's Park Mosque (London Central Mosque)"

private func context(_ now: String, today: GlassesDayTimes? = londonDay(), tomorrow: GlassesDayTimes? = nil, zone: TimeZone = london,
                     place: String = "London", mosque: String = regents, h24: Bool = false) -> GlassesContext {
    GlassesContext(now: at(now, zone), timeZone: zone, placeName: place, mosqueName: mosque, qiblaDegrees: 118.99, use24Hour: h24,
                   today: today, tomorrow: tomorrow)
}

private func on(_ configure: (inout GlassesSettings) -> Void = { _ in }) -> GlassesSettings {
    var s = GlassesSettings()
    s.alertsOnGlasses = true
    configure(&s)
    return s
}

private func prayerAlert(_ p: GlassesPrayer, mode: PhoneAlertMode = .adhan, fire: Date, day: GlassesDayTimes = londonDay(),
                         ramadan: Bool = false, iftar: Bool = false, jumuah: Bool = false) -> GlassesAlert {
    GlassesAlert(kind: .prayer(p), phoneMode: mode, fireDate: fire, eventTime: fire, imsak: day.imsak, fajr: day.fajr,
                 isRamadan: ramadan, isIftar: iftar, isJumuah: jumuah)
}

final class SoundRulesTests: XCTestCase {
    func sound(_ alert: GlassesAlert, _ settings: GlassesSettings, active: Bool = true, now: Date? = nil) -> GlassesSound? {
        GlassesPlanner.sound(for: alert, settings: settings, glassesActive: active, now: now ?? alert.fireDate, zone: london)
    }

    func testAdhanPrayerPlaysTheOpening() {
        XCTAssertEqual(sound(prayerAlert(.dhuhr, fire: at("2026-12-06 11:57")), on()), .adhanOpening)
    }

    func testChimeModeChimesAndSpeaksTheName() {
        XCTAssertEqual(sound(prayerAlert(.asr, mode: .chime, fire: at("2026-12-06 13:37")), on()), .chime(line: "It's time for Asr."))
    }

    func testChimeChoiceReplacesTheAdhanForAdhanPrayers() {
        let s = on { $0.sound = .chime }
        XCTAssertEqual(sound(prayerAlert(.asr, fire: at("2026-12-06 13:37")), s), .chime(line: "It's time for Asr."))
    }

    func testSpeakingCanBeSwitchedOff() {
        let s = on { $0.sound = .chime; $0.speakName = false }
        XCTAssertEqual(sound(prayerAlert(.asr, fire: at("2026-12-06 13:37")), s), .chime(line: nil))
    }

    func testFullAdhanOnlyWhenChosen() {
        let s = on { $0.sound = .fullAdhan }
        XCTAssertEqual(sound(prayerAlert(.isha, fire: at("2026-12-06 17:33")), s), .fullAdhan)
    }

    func testQuietModesMakeNoSoundInTheGlasses() {
        for mode in [PhoneAlertMode.vibrate, .silent, .off] {
            XCTAssertNil(sound(prayerAlert(.dhuhr, mode: mode, fire: at("2026-12-06 11:57")), on()), "\(mode)")
        }
    }

    func testSunriseNeverSounds() {
        for mode in [PhoneAlertMode.adhan, .chime] {
            XCTAssertNil(sound(prayerAlert(.sunrise, mode: mode, fire: at("2026-12-06 07:47")), on()))
        }
    }

    func testOffSwitchAndNoGlassesMeanSilence() {
        let alert = prayerAlert(.dhuhr, fire: at("2026-12-06 11:57"))
        XCTAssertNil(sound(alert, GlassesSettings()))
        XCTAssertNil(sound(alert, on(), active: false))
    }

    func testAsPhoneLeavesTheAlertAlone() {
        let s = on { $0.sound = .asPhone }
        XCTAssertNil(sound(prayerAlert(.dhuhr, fire: at("2026-12-06 11:57")), s))
        XCTAssertNil(sound(prayerAlert(.dhuhr, mode: .chime, fire: at("2026-12-06 11:57")), s))
    }

    func testLateAlertsPlayNothingButFiveMinutesIsStillFine() {
        let alert = prayerAlert(.dhuhr, fire: at("2026-12-06 11:57"))
        XCTAssertEqual(sound(alert, on(), now: at("2026-12-06 12:02")), .adhanOpening)
        XCTAssertNil(sound(alert, on(), now: at("2026-12-06 12:03")))
    }

    func testSuhoorImsakAndRemindersAreChimesNeverAdhan() {
        let jak = GlassesDayTimes(fajr: at("2027-02-19 04:41", jakarta), sunrise: at("2027-02-19 05:55", jakarta), dhuhr: at("2027-02-19 12:10", jakarta),
                                  asr: at("2027-02-19 15:20", jakarta), maghrib: at("2027-02-19 18:18", jakarta), isha: at("2027-02-19 19:28", jakarta),
                                  imsak: at("2027-02-19 04:31", jakarta), ramadanDay: 12)
        let imsak = at("2027-02-19 04:31", jakarta)
        let suhoor = GlassesAlert(kind: .suhoor(minutes: 30), phoneMode: .adhan, fireDate: imsak.addingTimeInterval(-1800), eventTime: imsak,
                                  imsak: imsak, fajr: jak.fajr, isRamadan: true)
        let imsakAlert = GlassesAlert(kind: .imsak, fireDate: imsak, eventTime: imsak, imsak: imsak, fajr: jak.fajr, isRamadan: true)
        let pre = GlassesAlert(kind: .preReminder(.asr, minutes: 15), fireDate: jak.asr.addingTimeInterval(-900), eventTime: jak.asr, fajr: jak.fajr)
        func s(_ a: GlassesAlert) -> GlassesSound? { GlassesPlanner.sound(for: a, settings: on(), glassesActive: true, now: a.fireDate, zone: jakarta) }
        XCTAssertEqual(s(suhoor), .chime(line: "Suhoor reminder. Imsak is in 30 minutes, at 4:31."))
        XCTAssertEqual(s(imsakAlert), .chime(line: "Imsak. Stop eating soon. Fajr ends suhoor at 4:41."))
        XCTAssertEqual(s(pre), .chime(line: "Asr in 15 minutes."))
    }

    func testSuhoorCountsFromFajrWhereImsakEqualsFajr() {
        let fajr = at("2027-02-19 05:27")
        let a = GlassesAlert(kind: .suhoor(minutes: 30), fireDate: fajr.addingTimeInterval(-1800), eventTime: fajr, imsak: nil, fajr: fajr, isRamadan: true)
        XCTAssertEqual(SpokenLines.alert(a, zone: london, use24Hour: false), "Suhoor reminder. Fajr is in 30 minutes, at 5:27.")
    }

    func testIftarIsTheOneMaghribAlertAndSaysSo() {
        let a = prayerAlert(.maghrib, mode: .chime, fire: at("2027-02-19 17:25"), ramadan: true, iftar: true)
        XCTAssertEqual(sound(a, on { $0.sound = .chime }), .chime(line: "Iftar. It's time for Maghrib."))
        XCTAssertEqual(sound(prayerAlert(.maghrib, fire: at("2027-02-19 17:25"), ramadan: true, iftar: true), on()), .adhanOpening)
    }

    func testFajrWhereImsakEqualsFajrSaysSuhoorHasEnded() {
        let a = prayerAlert(.fajr, mode: .chime, fire: at("2027-02-19 05:27"), ramadan: true)
        XCTAssertEqual(sound(a, on()), .chime(line: "It's time for Fajr. Suhoor has ended."))
    }

    func testJumuahOnFriday() {
        let a = prayerAlert(.dhuhr, mode: .chime, fire: at("2026-12-04 11:57"), jumuah: true)
        XCTAssertEqual(sound(a, on()), .chime(line: "It's time for Jumu'ah."))
    }

    func testCardStaysOpenAsLongAsTheSound() {
        XCTAssertEqual(GlassesPlanner.cardSeconds(for: .adhanOpening), 20)
        XCTAssertEqual(GlassesPlanner.cardSeconds(for: .fullAdhan), 215)
        XCTAssertEqual(GlassesPlanner.cardSeconds(for: .chime(line: nil)), 12)
        XCTAssertEqual(GlassesPlanner.cardSeconds(for: nil), 60)
    }
}

final class TimeTextTests: XCTestCase {
    func testClockIsReadInThePlacesZoneNotTheDevices() {
        let instant = at("2026-12-06 13:37", london)
        XCTAssertEqual(TimeText.clock(instant, zone: london, use24Hour: false), "1:37 pm")
        XCTAssertEqual(TimeText.clock(instant, zone: jakarta, use24Hour: false), "8:37 pm")
        XCTAssertEqual(TimeText.clock(instant, zone: london, use24Hour: true), "13:37")
        XCTAssertEqual(TimeText.clock(at("2026-12-06 00:05"), zone: london, use24Hour: false), "12:05 am")
        XCTAssertEqual(TimeText.clock(at("2026-12-06 12:00"), zone: london, use24Hour: false), "12:00 pm")
        XCTAssertEqual(TimeText.clock(at("2026-12-06 06:05"), zone: london, use24Hour: true), "06:05")
    }

    func testCountdownWords() {
        XCTAssertEqual(TimeText.countdown(42), "in 42 min")
        XCTAssertEqual(TimeText.countdown(65), "in 1 h 05 min")
        XCTAssertEqual(TimeText.countdown(120), "in 2 h")
        XCTAssertEqual(TimeText.spokenCountdown(1), "in 1 minute")
        XCTAssertEqual(TimeText.spokenCountdown(65), "in 1 hour 5 minutes")
        XCTAssertEqual(TimeText.spokenCountdown(120), "in 2 hours")
    }

    func testMinutesRoundUpAndNeverShowZero() {
        let now = at("2026-12-06 12:55")
        XCTAssertEqual(TimeText.minutes(until: at("2026-12-06 13:37"), from: now), 42)
        XCTAssertEqual(TimeText.minutes(until: now.addingTimeInterval(30), from: now), 1)
        XCTAssertEqual(TimeText.minutes(until: now.addingTimeInterval(61), from: now), 2)
    }
}

final class LensCardTests: XCTestCase {
    func testGlanceShowsNextPrayerWithCountdownAndMosque() {
        let card = LensCards.glance(context("2026-12-06 12:55"))
        XCTAssertEqual(card.kind, .next)
        XCTAssertEqual(card.eyebrow, "Next prayer")
        XCTAssertEqual(card.heading, "Asr 1:37 pm")
        XCTAssertEqual(card.body, "in 42 min")
        XCTAssertEqual(card.footnotes, ["Times: \(regents)"])
        XCTAssertEqual(card.buttons.map(\.action), [.today, .close])
    }

    func testAfterIshaTheNextIsTomorrowsFajr() {
        let tomorrow = londonDay("2026-12-07", times: ["06:07", "07:49", "11:58", "13:36", "15:54", "17:32"])
        let card = LensCards.glance(context("2026-12-06 18:00", tomorrow: tomorrow))
        XCTAssertEqual(card.heading, "Fajr 6:07 am")
        XCTAssertEqual(card.body, "in 12 h 07 min")
    }

    func testNoSavedTimesGivesTheEmptyCard() {
        XCTAssertEqual(LensCards.glance(context("2026-12-06 12:55", today: nil)).kind, .empty)
        XCTAssertEqual(LensCards.glance(context("2026-12-06 18:00")).kind, .empty, "after Isha with no tomorrow saved")
        XCTAssertEqual(LensCards.today(context("2026-12-06 12:55", today: nil)).kind, .empty)
    }

    func testRamadanGlanceNamesIftarAndTheDay() {
        let day = londonDay("2027-02-19", ramadanDay: 12, times: ["05:27", "07:04", "12:19", "14:53", "17:25", "18:54"])
        let card = LensCards.glance(context("2027-02-19 16:20", today: day))
        XCTAssertEqual(card.eyebrow, "Ramadan 12")
        XCTAssertEqual(card.heading, "Iftar 5:25 pm")
        XCTAssertEqual(card.body, "in 1 h 05 min")
        XCTAssertEqual(card.footnotes, ["Maghrib · Times: \(regents)"])
        XCTAssertEqual(card.icon, .moon)
    }

    func testTodayMarksPastAndNextAndShowsQibla() {
        let card = LensCards.today(context("2026-12-06 12:55"))
        XCTAssertEqual(card.eyebrow, "Today · London")
        XCTAssertEqual(card.rows.map(\.label), ["Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha"])
        XCTAssertEqual(card.rows.map(\.state), [.past, .past, .past, .next, .upcoming, .upcoming])
        XCTAssertEqual(card.rows[3].time, "1:37 pm")
        XCTAssertEqual(card.footnotes.first, "Qibla 119° from north")
    }

    func testFridayReadsJumuah() {
        // 4 December 2026 is a Friday.
        let card = LensCards.today(context("2026-12-04 10:00", today: londonDay("2026-12-04")))
        XCTAssertEqual(card.rows[2].label, "Jumu'ah")
    }

    func testJakartaRamadanShowsImsakAndFajrAndUsesItsOwnZone() {
        let day = GlassesDayTimes(fajr: at("2027-02-19 04:41", jakarta), sunrise: at("2027-02-19 05:55", jakarta),
                                  dhuhr: at("2027-02-19 12:10", jakarta), asr: at("2027-02-19 15:20", jakarta),
                                  maghrib: at("2027-02-19 18:18", jakarta), isha: at("2027-02-19 19:28", jakarta),
                                  imsak: at("2027-02-19 04:31", jakarta), ramadanDay: 12)
        let card = LensCards.today(context("2027-02-19 16:00", today: day, zone: jakarta, place: "Jakarta", mosque: "Kemenag Indonesia"))
        XCTAssertEqual(card.eyebrow, "Ramadan 12 · Jakarta")
        XCTAssertEqual(card.rows.first, LensRow(label: "Imsak", note: "stop eating soon", time: "4:31 am", state: .past))
        XCTAssertEqual(card.rows[1].note, "suhoor ends")
        XCTAssertEqual(card.rows.first { $0.state == .next }?.label, "Iftar — Maghrib")
        XCTAssertEqual(card.footnotes.last, "Times: Kemenag Indonesia")
    }

    func testLondonRamadanHasNoSeparateImsakRow() {
        let day = londonDay("2027-02-19", ramadanDay: 12, times: ["05:27", "07:04", "12:19", "14:53", "17:25", "18:54"])
        let card = LensCards.today(context("2027-02-19 10:00", today: day))
        XCTAssertFalse(card.rows.contains { $0.label == "Imsak" })
        XCTAssertEqual(card.rows.first?.note, "suhoor ends")
    }

    func testTwentyFourHourClock() {
        let card = LensCards.glance(context("2026-12-06 12:55", h24: true))
        XCTAssertEqual(card.heading, "Asr 13:37")
    }

    func testAlertCardsMatchTheApprovedMockups() {
        let c = context("2026-12-06 13:37")
        let asr = LensCards.alert(prayerAlert(.asr, fire: at("2026-12-06 13:37")), c)
        XCTAssertEqual([asr.eyebrow, asr.heading, asr.body], ["Time to pray", "Asr", "1:37 pm"])
        XCTAssertEqual(asr.buttons.map(\.label), ["Stop", "Dismiss"])
        XCTAssertEqual(asr.icon, .bell)

        let friday = LensCards.alert(prayerAlert(.dhuhr, fire: at("2026-12-04 11:57"), jumuah: true), c)
        XCTAssertEqual([friday.eyebrow, friday.heading], ["Time to pray · Friday", "Jumu'ah"])

        let pre = LensCards.alert(GlassesAlert(kind: .preReminder(.maghrib, minutes: 15), fireDate: at("2026-12-06 15:40"),
                                               eventTime: at("2026-12-06 15:55"), fajr: at("2026-12-06 06:05")), c)
        XCTAssertEqual([pre.heading, pre.body, pre.buttons.map(\.label).joined(separator: "/")], ["Maghrib in 15 min", "3:55 pm", "OK/All today"])
    }

    func testRamadanAlertCards() {
        let day = londonDay("2027-02-19", ramadanDay: 12, times: ["05:27", "07:04", "12:19", "14:53", "17:25", "18:54"])
        let c = context("2027-02-19 17:25", today: day)
        let iftar = LensCards.alert(prayerAlert(.maghrib, fire: at("2027-02-19 17:25"), day: day, ramadan: true, iftar: true), c)
        XCTAssertEqual([iftar.eyebrow, iftar.heading, iftar.body], ["Ramadan 12", "Iftar — Maghrib", "5:25 pm"])
        let fajr = LensCards.alert(prayerAlert(.fajr, fire: at("2027-02-19 05:27"), day: day, ramadan: true), c)
        XCTAssertEqual([fajr.heading, fajr.body], ["Fajr", "5:27 am · suhoor has ended"])

        let imsak = at("2027-02-19 04:31")
        let s = GlassesAlert(kind: .suhoor(minutes: 30), fireDate: imsak.addingTimeInterval(-1800), eventTime: imsak, imsak: imsak,
                             fajr: at("2027-02-19 04:41"), isRamadan: true)
        let suhoor = LensCards.alert(s, c)
        XCTAssertEqual([suhoor.eyebrow, suhoor.heading, suhoor.body], ["Suhoor reminder", "Imsak in 30 min", "Imsak 4:31 am · Fajr 4:41 am"])
        let i = LensCards.alert(GlassesAlert(kind: .imsak, fireDate: imsak, eventTime: imsak, imsak: imsak, fajr: at("2027-02-19 04:41"), isRamadan: true), c)
        XCTAssertEqual([i.heading, i.body], ["Stop eating soon", "Fajr ends suhoor at 4:41 am"])
    }

    func testSpokenAnswerToHeyMeta() {
        XCTAssertEqual(SpokenLines.nextPrayer(context("2026-12-06 12:55")),
                       "Next prayer is Asr at 1:37, in 42 minutes. Times from Regent's Park Mosque.")
        let day = londonDay("2027-02-19", ramadanDay: 12, times: ["05:27", "07:04", "12:19", "14:53", "17:25", "18:54"])
        XCTAssertEqual(SpokenLines.nextPrayer(context("2027-02-19 16:20", today: day)), "Iftar is at 5:25, in 1 hour 5 minutes.")
        XCTAssertEqual(SpokenLines.nextPrayer(context("2026-12-06 12:55", today: nil)),
                       "I have no prayer times yet. Open MuslimSalat on your phone once.")
    }
}

final class AdhanRecordingTests: XCTestCase {
    func testFajrUsesItsOwnRecordingAndEveryOtherPrayerTheStandardOne() {
        let fire = at("2026-12-06 06:05")
        XCTAssertEqual(AdhanRecording.name(for: prayerAlert(.fajr, fire: fire), sound: .adhanOpening), "adhan-fajr-short")
        XCTAssertEqual(AdhanRecording.name(for: prayerAlert(.fajr, fire: fire), sound: .fullAdhan), "adhan-fajr")
        for p in [GlassesPrayer.dhuhr, .asr, .maghrib, .isha] {
            XCTAssertEqual(AdhanRecording.name(for: prayerAlert(p, fire: fire), sound: .adhanOpening), "adhan-short")
            XCTAssertEqual(AdhanRecording.name(for: prayerAlert(p, fire: fire), sound: .fullAdhan), "adhan")
        }
        XCTAssertNil(AdhanRecording.name(for: prayerAlert(.fajr, fire: fire), sound: .chime(line: nil)))
    }
}

package com.muslimsalat.glasses

import java.time.Instant
import java.time.LocalDateTime
import java.time.ZoneId
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull

private val london = ZoneId.of("Europe/London")
private val jakarta = ZoneId.of("Asia/Jakarta")
private const val REGENTS = "Regent's Park Mosque (London Central Mosque)"

/** "2026-12-06 13:37" in the given zone. */
private fun at(text: String, zone: ZoneId = london): Instant =
    LocalDateTime.parse(text.replace(' ', 'T')).atZone(zone).toInstant()

// London, Sunday 6 December 2026 (live API answer): imsak equals fajr.
private fun londonDay(
    date: String = "2026-12-06", ramadanDay: Int? = null,
    times: List<String> = listOf("06:05", "07:47", "11:57", "13:37", "15:55", "17:33"),
): GlassesDayTimes {
    fun d(i: Int) = at("$date ${times[i]}")
    return GlassesDayTimes(d(0), d(1), d(2), d(3), d(4), d(5), ramadanDay = ramadanDay)
}

private val ramadanLondon get() = londonDay("2027-02-19", 12, listOf("05:27", "07:04", "12:19", "14:53", "17:25", "18:54"))

private fun context(
    now: String, today: GlassesDayTimes? = londonDay(), tomorrow: GlassesDayTimes? = null, zone: ZoneId = london,
    place: String = "London", mosque: String = REGENTS, h24: Boolean = false,
) = GlassesContext(at(now, zone), zone, place, mosque, 118.99, h24, today, tomorrow)

private fun on(configure: (GlassesSettings) -> GlassesSettings = { it }) = configure(GlassesSettings(alertsOnGlasses = true))

private fun prayer(
    p: GlassesPrayer, fire: Instant, mode: PhoneAlertMode = PhoneAlertMode.Adhan, ramadan: Boolean = false,
    iftar: Boolean = false, jumuah: Boolean = false, imsak: Instant? = null,
) = GlassesAlert(GlassesAlert.Kind.Prayer(p), mode, fire, fire, imsak, at("2026-12-06 06:05"), ramadan, iftar, jumuah)

class SoundRulesTest {
    private fun sound(a: GlassesAlert, s: GlassesSettings, active: Boolean = true, now: Instant = a.fireDate) =
        GlassesPlanner.sound(a, s, active, now, london)

    @Test fun adhanPrayerPlaysTheOpening() =
        assertEquals(GlassesSound.AdhanOpening, sound(prayer(GlassesPrayer.Dhuhr, at("2026-12-06 11:57")), on()))

    @Test fun chimeModeChimesAndSpeaksTheName() =
        assertEquals(GlassesSound.Chime("It's time for Asr."), sound(prayer(GlassesPrayer.Asr, at("2026-12-06 13:37"), PhoneAlertMode.Chime), on()))

    @Test fun chimeChoiceReplacesTheAdhanForAdhanPrayers() =
        assertEquals(GlassesSound.Chime("It's time for Asr."),
            sound(prayer(GlassesPrayer.Asr, at("2026-12-06 13:37")), on { it.copy(sound = GlassesSoundChoice.Chime) }))

    @Test fun speakingCanBeSwitchedOff() =
        assertEquals(GlassesSound.Chime(null),
            sound(prayer(GlassesPrayer.Asr, at("2026-12-06 13:37")), on { it.copy(sound = GlassesSoundChoice.Chime, speakName = false) }))

    @Test fun fullAdhanOnlyWhenChosen() =
        assertEquals(GlassesSound.FullAdhan,
            sound(prayer(GlassesPrayer.Isha, at("2026-12-06 17:33")), on { it.copy(sound = GlassesSoundChoice.FullAdhan) }))

    @Test fun quietModesMakeNoSoundInTheGlasses() {
        for (mode in listOf(PhoneAlertMode.Vibrate, PhoneAlertMode.Silent, PhoneAlertMode.Off))
            assertNull(sound(prayer(GlassesPrayer.Dhuhr, at("2026-12-06 11:57"), mode), on()), "$mode")
    }

    @Test fun sunriseNeverSounds() {
        for (mode in listOf(PhoneAlertMode.Adhan, PhoneAlertMode.Chime))
            assertNull(sound(prayer(GlassesPrayer.Sunrise, at("2026-12-06 07:47"), mode), on()))
    }

    @Test fun offSwitchAndNoGlassesMeanSilence() {
        val a = prayer(GlassesPrayer.Dhuhr, at("2026-12-06 11:57"))
        assertNull(sound(a, GlassesSettings()))
        assertNull(sound(a, on(), active = false))
    }

    @Test fun asPhoneLeavesTheAlertAlone() {
        val s = on { it.copy(sound = GlassesSoundChoice.AsPhone) }
        assertNull(sound(prayer(GlassesPrayer.Dhuhr, at("2026-12-06 11:57")), s))
        assertNull(sound(prayer(GlassesPrayer.Dhuhr, at("2026-12-06 11:57"), PhoneAlertMode.Chime), s))
    }

    @Test fun lateAlertsPlayNothingButFiveMinutesIsStillFine() {
        val a = prayer(GlassesPrayer.Dhuhr, at("2026-12-06 11:57"))
        assertEquals(GlassesSound.AdhanOpening, sound(a, on(), now = at("2026-12-06 12:02")))
        assertNull(sound(a, on(), now = at("2026-12-06 12:03")))
    }

    @Test fun suhoorImsakAndRemindersAreChimesNeverAdhan() {
        val imsak = at("2027-02-19 04:31", jakarta)
        val fajr = at("2027-02-19 04:41", jakarta)
        val suhoor = GlassesAlert(GlassesAlert.Kind.Suhoor(30), fireDate = imsak.minusSeconds(1800), eventTime = imsak, imsak = imsak, fajr = fajr, isRamadan = true)
        val imsakAlert = GlassesAlert(GlassesAlert.Kind.Imsak, fireDate = imsak, eventTime = imsak, imsak = imsak, fajr = fajr, isRamadan = true)
        val asr = at("2027-02-19 15:20", jakarta)
        val pre = GlassesAlert(GlassesAlert.Kind.PreReminder(GlassesPrayer.Asr, 15), fireDate = asr.minusSeconds(900), eventTime = asr, fajr = fajr)
        fun s(a: GlassesAlert) = GlassesPlanner.sound(a, on(), true, a.fireDate, jakarta)
        assertEquals(GlassesSound.Chime("Suhoor reminder. Imsak is in 30 minutes, at 4:31."), s(suhoor))
        assertEquals(GlassesSound.Chime("Imsak. Stop eating soon. Fajr ends suhoor at 4:41."), s(imsakAlert))
        assertEquals(GlassesSound.Chime("Asr in 15 minutes."), s(pre))
    }

    @Test fun suhoorCountsFromFajrWhereImsakEqualsFajr() {
        val fajr = at("2027-02-19 05:27")
        val a = GlassesAlert(GlassesAlert.Kind.Suhoor(30), fireDate = fajr.minusSeconds(1800), eventTime = fajr, imsak = null, fajr = fajr, isRamadan = true)
        assertEquals("Suhoor reminder. Fajr is in 30 minutes, at 5:27.", SpokenLines.alert(a, london, false))
    }

    @Test fun iftarIsTheOneMaghribAlertAndSaysSo() {
        val fire = at("2027-02-19 17:25")
        assertEquals(GlassesSound.Chime("Iftar. It's time for Maghrib."),
            sound(prayer(GlassesPrayer.Maghrib, fire, PhoneAlertMode.Chime, ramadan = true, iftar = true), on { it.copy(sound = GlassesSoundChoice.Chime) }))
        assertEquals(GlassesSound.AdhanOpening, sound(prayer(GlassesPrayer.Maghrib, fire, ramadan = true, iftar = true), on()))
    }

    @Test fun fajrWhereImsakEqualsFajrSaysSuhoorHasEnded() =
        assertEquals(GlassesSound.Chime("It's time for Fajr. Suhoor has ended."),
            sound(prayer(GlassesPrayer.Fajr, at("2027-02-19 05:27"), PhoneAlertMode.Chime, ramadan = true), on()))

    @Test fun jumuahOnFriday() =
        assertEquals(GlassesSound.Chime("It's time for Jumu'ah."),
            sound(prayer(GlassesPrayer.Dhuhr, at("2026-12-04 11:57"), PhoneAlertMode.Chime, jumuah = true), on()))

    @Test fun cardStaysOpenAsLongAsTheSound() {
        assertEquals(20, GlassesPlanner.cardSeconds(GlassesSound.AdhanOpening))
        assertEquals(215, GlassesPlanner.cardSeconds(GlassesSound.FullAdhan))
        assertEquals(12, GlassesPlanner.cardSeconds(GlassesSound.Chime(null)))
        assertEquals(60, GlassesPlanner.cardSeconds(null))
    }
}

class TimeTextTest {
    @Test fun clockIsReadInThePlacesZoneNotTheDevices() {
        val instant = at("2026-12-06 13:37", london)
        assertEquals("1:37 pm", TimeText.clock(instant, london, false))
        assertEquals("8:37 pm", TimeText.clock(instant, jakarta, false))
        assertEquals("13:37", TimeText.clock(instant, london, true))
        assertEquals("12:05 am", TimeText.clock(at("2026-12-06 00:05"), london, false))
        assertEquals("12:00 pm", TimeText.clock(at("2026-12-06 12:00"), london, false))
        assertEquals("06:05", TimeText.clock(at("2026-12-06 06:05"), london, true))
    }

    @Test fun countdownWords() {
        assertEquals("in 42 min", TimeText.countdown(42))
        assertEquals("in 1 h 05 min", TimeText.countdown(65))
        assertEquals("in 2 h", TimeText.countdown(120))
        assertEquals("in 1 minute", TimeText.spokenCountdown(1))
        assertEquals("in 1 hour 5 minutes", TimeText.spokenCountdown(65))
        assertEquals("in 2 hours", TimeText.spokenCountdown(120))
    }

    @Test fun minutesRoundUpAndNeverShowZero() {
        val now = at("2026-12-06 12:55")
        assertEquals(42, TimeText.minutes(at("2026-12-06 13:37"), now))
        assertEquals(1, TimeText.minutes(now.plusSeconds(30), now))
        assertEquals(2, TimeText.minutes(now.plusSeconds(61), now))
    }
}

class LensCardTest {
    @Test fun glanceShowsNextPrayerWithCountdownAndMosque() {
        val card = LensCards.glance(context("2026-12-06 12:55"))
        assertEquals(LensCard.Kind.Next, card.kind)
        assertEquals("Next prayer", card.eyebrow)
        assertEquals("Asr 1:37 pm", card.heading)
        assertEquals("in 42 min", card.body)
        assertEquals(listOf("Times: $REGENTS"), card.footnotes)
        assertEquals(listOf(LensAction.Today, LensAction.Close), card.buttons.map { it.action })
    }

    @Test fun afterIshaTheNextIsTomorrowsFajr() {
        val tomorrow = londonDay("2026-12-07", times = listOf("06:07", "07:49", "11:58", "13:36", "15:54", "17:32"))
        val card = LensCards.glance(context("2026-12-06 18:00", tomorrow = tomorrow))
        assertEquals("Fajr 6:07 am", card.heading)
        assertEquals("in 12 h 07 min", card.body)
    }

    @Test fun noSavedTimesGivesTheEmptyCard() {
        assertEquals(LensCard.Kind.Empty, LensCards.glance(context("2026-12-06 12:55", today = null)).kind)
        assertEquals(LensCard.Kind.Empty, LensCards.glance(context("2026-12-06 18:00")).kind)
        assertEquals(LensCard.Kind.Empty, LensCards.today(context("2026-12-06 12:55", today = null)).kind)
    }

    @Test fun ramadanGlanceNamesIftarAndTheDay() {
        val card = LensCards.glance(context("2027-02-19 16:20", today = ramadanLondon))
        assertEquals("Ramadan 12", card.eyebrow)
        assertEquals("Iftar 5:25 pm", card.heading)
        assertEquals("in 1 h 05 min", card.body)
        assertEquals(listOf("Maghrib · Times: $REGENTS"), card.footnotes)
        assertEquals(LensIcon.Moon, card.icon)
    }

    @Test fun todayMarksPastAndNextAndShowsQibla() {
        val card = LensCards.today(context("2026-12-06 12:55"))
        assertEquals("Today · London", card.eyebrow)
        assertEquals(listOf("Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha"), card.rows.map { it.label })
        assertEquals(
            listOf(LensRow.State.Past, LensRow.State.Past, LensRow.State.Past, LensRow.State.Next, LensRow.State.Upcoming, LensRow.State.Upcoming),
            card.rows.map { it.state },
        )
        assertEquals("1:37 pm", card.rows[3].time)
        assertEquals("Qibla 119° from north", card.footnotes.first())
    }

    @Test fun fridayReadsJumuah() {
        // 4 December 2026 is a Friday.
        val card = LensCards.today(context("2026-12-04 10:00", today = londonDay("2026-12-04")))
        assertEquals("Jumu'ah", card.rows[2].label)
    }

    @Test fun jakartaRamadanShowsImsakAndFajrAndUsesItsOwnZone() {
        fun j(t: String) = at("2027-02-19 $t", jakarta)
        val day = GlassesDayTimes(j("04:41"), j("05:55"), j("12:10"), j("15:20"), j("18:18"), j("19:28"), imsak = j("04:31"), ramadanDay = 12)
        val card = LensCards.today(context("2027-02-19 16:00", today = day, zone = jakarta, place = "Jakarta", mosque = "Kemenag Indonesia"))
        assertEquals("Ramadan 12 · Jakarta", card.eyebrow)
        assertEquals(LensRow("Imsak", "stop eating soon", "4:31 am", LensRow.State.Past), card.rows.first())
        assertEquals("suhoor ends", card.rows[1].note)
        assertEquals("Iftar — Maghrib", card.rows.first { it.state == LensRow.State.Next }.label)
        assertEquals("Times: Kemenag Indonesia", card.footnotes.last())
    }

    @Test fun londonRamadanHasNoSeparateImsakRow() {
        val card = LensCards.today(context("2027-02-19 10:00", today = ramadanLondon))
        assertFalse(card.rows.any { it.label == "Imsak" })
        assertEquals("suhoor ends", card.rows.first().note)
    }

    @Test fun twentyFourHourClock() =
        assertEquals("Asr 13:37", LensCards.glance(context("2026-12-06 12:55", h24 = true)).heading)

    @Test fun alertCardsMatchTheApprovedMockups() {
        val c = context("2026-12-06 13:37")
        val asr = LensCards.alert(prayer(GlassesPrayer.Asr, at("2026-12-06 13:37")), c)
        assertEquals(listOf("Time to pray", "Asr", "1:37 pm"), listOf(asr.eyebrow, asr.heading, asr.body))
        assertEquals(listOf("Stop", "Dismiss"), asr.buttons.map { it.label })
        assertEquals(LensIcon.Bell, asr.icon)
        val friday = LensCards.alert(prayer(GlassesPrayer.Dhuhr, at("2026-12-04 11:57"), jumuah = true), c)
        assertEquals(listOf("Time to pray · Friday", "Jumu'ah"), listOf(friday.eyebrow, friday.heading))
        val pre = LensCards.alert(
            GlassesAlert(GlassesAlert.Kind.PreReminder(GlassesPrayer.Maghrib, 15), fireDate = at("2026-12-06 15:40"), eventTime = at("2026-12-06 15:55"), fajr = at("2026-12-06 06:05")), c,
        )
        assertEquals(listOf("Maghrib in 15 min", "3:55 pm", "OK/All today"), listOf(pre.heading, pre.body, pre.buttons.joinToString("/") { it.label }))
    }

    @Test fun ramadanAlertCards() {
        val c = context("2027-02-19 17:25", today = ramadanLondon)
        val iftar = LensCards.alert(prayer(GlassesPrayer.Maghrib, at("2027-02-19 17:25"), ramadan = true, iftar = true), c)
        assertEquals(listOf("Ramadan 12", "Iftar — Maghrib", "5:25 pm"), listOf(iftar.eyebrow, iftar.heading, iftar.body))
        val fajr = LensCards.alert(prayer(GlassesPrayer.Fajr, at("2027-02-19 05:27"), ramadan = true), c)
        assertEquals(listOf("Fajr", "5:27 am · suhoor has ended"), listOf(fajr.heading, fajr.body))
        val imsak = at("2027-02-19 04:31")
        val fajrTime = at("2027-02-19 04:41")
        val s = GlassesAlert(GlassesAlert.Kind.Suhoor(30), fireDate = imsak.minusSeconds(1800), eventTime = imsak, imsak = imsak, fajr = fajrTime, isRamadan = true)
        val suhoor = LensCards.alert(s, c)
        assertEquals(listOf("Suhoor reminder", "Imsak in 30 min", "Imsak 4:31 am · Fajr 4:41 am"), listOf(suhoor.eyebrow, suhoor.heading, suhoor.body))
        val i = LensCards.alert(GlassesAlert(GlassesAlert.Kind.Imsak, fireDate = imsak, eventTime = imsak, imsak = imsak, fajr = fajrTime, isRamadan = true), c)
        assertEquals(listOf("Stop eating soon", "Fajr ends suhoor at 4:41 am"), listOf(i.heading, i.body))
    }

    @Test fun spokenAnswerToHeyMeta() {
        assertEquals("Next prayer is Asr at 1:37, in 42 minutes. Times from Regent's Park Mosque.", SpokenLines.nextPrayer(context("2026-12-06 12:55")))
        assertEquals("Iftar is at 5:25, in 1 hour 5 minutes.", SpokenLines.nextPrayer(context("2027-02-19 16:20", today = ramadanLondon)))
        assertEquals("I have no prayer times yet. Open MuslimSalat on your phone once.", SpokenLines.nextPrayer(context("2026-12-06 12:55", today = null)))
    }
}

class AdhanRecordingTest {
    @Test fun fajrUsesItsOwnRecordingAndEveryOtherPrayerTheStandardOne() {
        val fire = at("2026-12-06 06:05")
        assertEquals("adhan-fajr-short", AdhanRecording.name(prayer(GlassesPrayer.Fajr, fire = fire), GlassesSound.AdhanOpening))
        assertEquals("adhan-fajr", AdhanRecording.name(prayer(GlassesPrayer.Fajr, fire = fire), GlassesSound.FullAdhan))
        for (p in listOf(GlassesPrayer.Dhuhr, GlassesPrayer.Asr, GlassesPrayer.Maghrib, GlassesPrayer.Isha)) {
            assertEquals("adhan-short", AdhanRecording.name(prayer(p, fire = fire), GlassesSound.AdhanOpening))
            assertEquals("adhan", AdhanRecording.name(prayer(p, fire = fire), GlassesSound.FullAdhan))
        }
        assertNull(AdhanRecording.name(prayer(GlassesPrayer.Fajr, fire = fire), GlassesSound.Chime(null)))
    }
}

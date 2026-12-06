package com.muslimsalat.glasses

import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.math.max
import kotlin.math.roundToInt

/** The six moments of a day. Sunrise ends Fajr and never has a sound in the glasses. */
enum class GlassesPrayer {
    Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha;

    val isPrayer get() = this != Sunrise
    val title get() = name

    companion object {
        val five = listOf(Fajr, Dhuhr, Asr, Maghrib, Isha)
    }
}

/** How the phone app alerts for one prayer (the phone's own setting; the glasses follow it). */
enum class PhoneAlertMode { Adhan, Chime, Vibrate, Silent, Off }

enum class GlassesSoundChoice {
    /** The 18 second opening of the adhan. */
    AdhanOpening,
    FullAdhan,
    Chime,

    /** Leave the alert exactly as the phone makes it. */
    AsPhone,
}

data class GlassesSettings(
    val alertsOnGlasses: Boolean = false,
    val sound: GlassesSoundChoice = GlassesSoundChoice.AdhanOpening,
    val speakName: Boolean = true,
    val lensCard: Boolean = false,
    val cardAtPrayerTime: Boolean = false,
    val use24Hour: Boolean = false,
)

/** One alert from the phone's schedule, as the phone app already plans it. */
data class GlassesAlert(
    val kind: Kind,
    val phoneMode: PhoneAlertMode = PhoneAlertMode.Adhan,
    val fireDate: Instant,
    /** The time being announced (the prayer, or Imsak/Fajr for a Suhoor reminder). */
    val eventTime: Instant,
    /** Imsak when it is its own time before Fajr; null where Imsak equals Fajr. */
    val imsak: Instant? = null,
    val fajr: Instant,
    val isRamadan: Boolean = false,
    val isIftar: Boolean = false,
    val isJumuah: Boolean = false,
) {
    sealed interface Kind {
        data class Prayer(val prayer: GlassesPrayer) : Kind
        data class PreReminder(val prayer: GlassesPrayer, val minutes: Int) : Kind
        data class Suhoor(val minutes: Int) : Kind
        data object Imsak : Kind
    }
}

/** One day's times at the place. */
data class GlassesDayTimes(
    val fajr: Instant, val sunrise: Instant, val dhuhr: Instant, val asr: Instant, val maghrib: Instant, val isha: Instant,
    val imsak: Instant? = null,
    /** 1..30 in Ramadan, null otherwise. */
    val ramadanDay: Int? = null,
) {
    operator fun get(prayer: GlassesPrayer): Instant = when (prayer) {
        GlassesPrayer.Fajr -> fajr
        GlassesPrayer.Sunrise -> sunrise
        GlassesPrayer.Dhuhr -> dhuhr
        GlassesPrayer.Asr -> asr
        GlassesPrayer.Maghrib -> maghrib
        GlassesPrayer.Isha -> isha
    }

    val isRamadan get() = ramadanDay != null
}

data class GlassesContext(
    val now: Instant,
    /** The place's time zone (`timezone_name`), never the device's. */
    val zone: ZoneId,
    val placeName: String,
    /** `prayer_method_name`, as the server answered. */
    val mosqueName: String,
    val qiblaDegrees: Double? = null,
    val use24Hour: Boolean = false,
    val today: GlassesDayTimes?,
    val tomorrow: GlassesDayTimes? = null,
) {
    val timesLine get() = "Times: $mosqueName"
    val isFriday get() = ZonedDateTime.ofInstant(now, zone).dayOfWeek.value == 5
}

/** Clock and countdown text. Times are always read in the place's own zone. */
object TimeText {
    fun clock(date: Instant, zone: ZoneId, use24Hour: Boolean, withMeridiem: Boolean = true): String {
        val t = ZonedDateTime.ofInstant(date, zone)
        val mm = t.minute.toString().padStart(2, '0')
        if (use24Hour) return t.hour.toString().padStart(2, '0') + ":" + mm
        val h12 = if (t.hour % 12 == 0) 12 else t.hour % 12
        return "$h12:$mm" + if (withMeridiem) (if (t.hour < 12) " am" else " pm") else ""
    }

    /** Whole minutes to go, rounded up, never below 1. */
    fun minutes(until: Instant, from: Instant): Int =
        max(1, Math.ceil((until.epochSecond - from.epochSecond) / 60.0).toInt())

    fun countdown(minutes: Int): String {
        if (minutes < 60) return "in $minutes min"
        val h = minutes / 60
        val m = minutes % 60
        return if (m == 0) "in $h h" else "in $h h ${m.toString().padStart(2, '0')} min"
    }

    fun spokenCountdown(minutes: Int): String {
        fun unit(n: Int, word: String) = "$n $word${if (n == 1) "" else "s"}"
        if (minutes < 60) return "in " + unit(minutes, "minute")
        val h = minutes / 60
        val m = minutes % 60
        return if (m == 0) "in " + unit(h, "hour") else "in " + unit(h, "hour") + " " + unit(m, "minute")
    }
}

sealed interface GlassesSound {
    data object AdhanOpening : GlassesSound
    data object FullAdhan : GlassesSound

    /** A chime and then, if wanted, one spoken line. */
    data class Chime(val line: String?) : GlassesSound
}

/** Which recording an adhan sound plays. Fajr has its own recording (apps/SPEC.md section 3); every other prayer keeps the standard one. */
object AdhanRecording {
    /** The file stem: the full recording, or its 18 second opening cut from the same file. Null when no adhan plays. */
    fun name(alert: GlassesAlert, sound: GlassesSound): String? {
        val kind = alert.kind as? GlassesAlert.Kind.Prayer ?: return null
        val stem = if (kind.prayer == GlassesPrayer.Fajr) "adhan-fajr" else "adhan"
        return when (sound) {
            GlassesSound.AdhanOpening -> "$stem-short"
            GlassesSound.FullAdhan -> stem
            is GlassesSound.Chime -> null
        }
    }
}

object GlassesPlanner {
    /** An alert later than this (the phone was off or asleep) plays nothing in the glasses. */
    const val LATE_LIMIT_SECONDS = 5 * 60L
    const val ADHAN_OPENING_SECONDS = 18L
    const val FULL_ADHAN_SECONDS = 213L
    const val SILENT_CARD_SECONDS = 60L

    /**
     * The sound for one alert, or null for silence in the glasses. [glassesActive] is "your glasses are connected" on Android.
     */
    fun sound(alert: GlassesAlert, settings: GlassesSettings, glassesActive: Boolean, now: Instant, zone: ZoneId): GlassesSound? {
        if (!settings.alertsOnGlasses || !glassesActive) return null
        if (now.epochSecond - alert.fireDate.epochSecond > LATE_LIMIT_SECONDS) return null
        val line = if (settings.speakName) SpokenLines.alert(alert, zone, settings.use24Hour) else null
        val asPhone = settings.sound == GlassesSoundChoice.AsPhone
        return when (val kind = alert.kind) {
            is GlassesAlert.Kind.Prayer -> {
                if (!kind.prayer.isPrayer) return null
                when (alert.phoneMode) {
                    PhoneAlertMode.Adhan -> when (settings.sound) {
                        GlassesSoundChoice.AdhanOpening -> GlassesSound.AdhanOpening
                        GlassesSoundChoice.FullAdhan -> GlassesSound.FullAdhan
                        GlassesSoundChoice.Chime -> GlassesSound.Chime(line)
                        GlassesSoundChoice.AsPhone -> null
                    }
                    PhoneAlertMode.Chime -> if (asPhone) null else GlassesSound.Chime(line)
                    PhoneAlertMode.Vibrate, PhoneAlertMode.Silent, PhoneAlertMode.Off -> null
                }
            }
            // Never an adhan.
            else -> if (asPhone) null else GlassesSound.Chime(line)
        }
    }

    /** How long the display session should stay open for an alert card. */
    fun cardSeconds(sound: GlassesSound?): Long = when (sound) {
        GlassesSound.AdhanOpening -> ADHAN_OPENING_SECONDS + 2
        GlassesSound.FullAdhan -> FULL_ADHAN_SECONDS + 2
        is GlassesSound.Chime -> 12
        null -> SILENT_CARD_SECONDS
    }
}

object SpokenLines {
    const val TEST = "MuslimSalat. Your prayer alerts will sound here."

    fun alert(alert: GlassesAlert, zone: ZoneId, use24Hour: Boolean): String {
        fun spoken(d: Instant) = TimeText.clock(d, zone, use24Hour, withMeridiem = false)
        fun name(p: GlassesPrayer) = when {
            alert.isIftar && p == GlassesPrayer.Maghrib -> "Iftar"
            alert.isJumuah && p == GlassesPrayer.Dhuhr -> "Jumu'ah"
            else -> p.title
        }
        return when (val kind = alert.kind) {
            is GlassesAlert.Kind.Prayer -> when {
                alert.isIftar && kind.prayer == GlassesPrayer.Maghrib -> "Iftar. It's time for Maghrib."
                kind.prayer == GlassesPrayer.Fajr && alert.isRamadan && alert.imsak == null -> "It's time for Fajr. Suhoor has ended."
                else -> "It's time for ${name(kind.prayer)}."
            }
            is GlassesAlert.Kind.PreReminder -> "${name(kind.prayer)} in ${kind.minutes} minutes."
            is GlassesAlert.Kind.Suhoor ->
                if (alert.imsak != null) "Suhoor reminder. Imsak is in ${kind.minutes} minutes, at ${spoken(alert.imsak)}."
                else "Suhoor reminder. Fajr is in ${kind.minutes} minutes, at ${spoken(alert.fajr)}."
            GlassesAlert.Kind.Imsak -> "Imsak. Stop eating soon. Fajr ends suhoor at ${spoken(alert.fajr)}."
        }
    }

    /** The answer after "Hey Meta, start MuslimSalat". */
    fun nextPrayer(c: GlassesContext): String {
        val next = LensCards.nextMoment(c) ?: return "I have no prayer times yet. Open MuslimSalat on your phone once."
        val whenText = TimeText.clock(next.time, c.zone, c.use24Hour, withMeridiem = false)
        val away = TimeText.spokenCountdown(TimeText.minutes(next.time, c.now))
        if (next.isIftar) return "Iftar is at $whenText, $away."
        return "Next prayer is ${next.prayer.title} at $whenText, $away. Times from ${shortMosque(c.mosqueName)}."
    }

    /** "Regent's Park Mosque (London Central Mosque)" is too long to say. */
    internal fun shortMosque(name: String): String {
        val paren = name.indexOf('(')
        return if (paren > 0) name.substring(0, paren).trim() else name
    }
}

enum class LensIcon { Clock, Bell, Moon, Compass }
enum class LensAction { Stop, Dismiss, Close, Today, Ok, Retry }
data class LensButton(val action: LensAction, val label: String, val primary: Boolean)
data class LensRow(val label: String, val note: String?, val time: String, val state: State) {
    enum class State { Past, Next, Upcoming }
}

/** A card for the 600x600 lens, as plain data. The Meta adapter turns it into the toolkit's FlexBox, Text, Icon and Button. */
data class LensCard(
    val kind: Kind, val icon: LensIcon, val eyebrow: String, val heading: String, val body: String,
    val rows: List<LensRow> = emptyList(), val footnotes: List<String> = emptyList(), val buttons: List<LensButton> = emptyList(),
) {
    enum class Kind { Next, Today, Alert, Reminder, Suhoor, Imsak, Empty }
}

data class Moment(val prayer: GlassesPrayer, val time: Instant, val isIftar: Boolean, val ramadanDay: Int?)

object LensCards {
    private fun clock(d: Instant, c: GlassesContext) = TimeText.clock(d, c.zone, c.use24Hour)
    private val close = LensButton(LensAction.Close, "Close", false)
    private val allToday = LensButton(LensAction.Today, "All today", false)

    /** The next of the five prayers after now: today's, else tomorrow's Fajr. Null when no times are saved. */
    fun nextMoment(c: GlassesContext): Moment? {
        for (day in listOfNotNull(c.today, c.tomorrow)) {
            for (p in GlassesPrayer.five) if (day[p] > c.now) {
                return Moment(p, day[p], day.isRamadan && p == GlassesPrayer.Maghrib, day.ramadanDay)
            }
        }
        return null
    }

    fun empty() = LensCard(
        LensCard.Kind.Empty, LensIcon.Clock, "MuslimSalat", "No times yet", "Open MuslimSalat on your phone once to choose a place.",
        buttons = listOf(LensButton(LensAction.Close, "Close", true), LensButton(LensAction.Retry, "Retry", false)),
    )

    /** Next prayer and countdown. */
    fun glance(c: GlassesContext): LensCard {
        val next = nextMoment(c) ?: return empty()
        val name = if (next.isIftar) "Iftar" else next.prayer.title
        val times = if (next.isIftar) "Maghrib · ${c.timesLine}" else c.timesLine
        return LensCard(
            LensCard.Kind.Next, if (next.ramadanDay == null) LensIcon.Clock else LensIcon.Moon,
            next.ramadanDay?.let { "Ramadan $it" } ?: "Next prayer",
            "$name ${clock(next.time, c)}", TimeText.countdown(TimeText.minutes(next.time, c.now)), footnotes = listOf(times),
            buttons = listOf(LensButton(LensAction.Today, "All today", true), close),
        )
    }

    /** Today's times. Past ones dimmed, the next marked. */
    fun today(c: GlassesContext): LensCard {
        val day = c.today ?: return empty()
        val next = nextMoment(c)
        fun state(p: GlassesPrayer, t: Instant) = when {
            next != null && next.prayer == p && next.time == t -> LensRow.State.Next
            t <= c.now -> LensRow.State.Past
            else -> LensRow.State.Upcoming
        }
        val rows = mutableListOf<LensRow>()
        if (day.isRamadan && day.imsak != null) {
            rows += LensRow("Imsak", "stop eating soon", clock(day.imsak, c), if (day.imsak <= c.now) LensRow.State.Past else LensRow.State.Upcoming)
        }
        for (p in GlassesPrayer.entries) {
            var label = p.title
            var note: String? = null
            if (p == GlassesPrayer.Fajr && day.isRamadan) note = "suhoor ends"
            if (p == GlassesPrayer.Dhuhr && c.isFriday) label = "Jumu'ah"
            if (p == GlassesPrayer.Maghrib && day.isRamadan) label = "Iftar — Maghrib"
            rows += LensRow(label, note, clock(day[p], c), state(p, day[p]))
        }
        val footnotes = listOfNotNull(c.qiblaDegrees?.let { "Qibla ${it.roundToInt()}° from north" }, c.timesLine)
        return LensCard(
            LensCard.Kind.Today, if (day.isRamadan) LensIcon.Moon else LensIcon.Clock,
            day.ramadanDay?.let { "Ramadan $it · ${c.placeName}" } ?: "Today · ${c.placeName}", "", "",
            rows = rows, footnotes = footnotes, buttons = listOf(close),
        )
    }

    /** The card that goes with an alert sound. */
    fun alert(alert: GlassesAlert, c: GlassesContext): LensCard {
        fun t(d: Instant) = clock(d, c)
        val ok = LensButton(LensAction.Ok, "OK", true)
        val ramadan = c.today?.ramadanDay?.let { "Ramadan $it" } ?: "Ramadan"
        return when (val kind = alert.kind) {
            is GlassesAlert.Kind.Prayer -> {
                val stop = listOf(LensButton(LensAction.Stop, "Stop", true), LensButton(LensAction.Dismiss, "Dismiss", false))
                when {
                    alert.isIftar -> LensCard(LensCard.Kind.Alert, LensIcon.Moon, ramadan, "Iftar — Maghrib", t(alert.eventTime), footnotes = listOf(c.timesLine), buttons = stop)
                    kind.prayer == GlassesPrayer.Fajr && alert.isRamadan && alert.imsak == null ->
                        LensCard(LensCard.Kind.Alert, LensIcon.Moon, ramadan, "Fajr", "${t(alert.eventTime)} · suhoor has ended", footnotes = listOf(c.timesLine), buttons = stop)
                    else -> LensCard(
                        LensCard.Kind.Alert, LensIcon.Bell, if (alert.isJumuah) "Time to pray · Friday" else "Time to pray",
                        if (alert.isJumuah) "Jumu'ah" else kind.prayer.title, t(alert.eventTime), footnotes = listOf(c.timesLine), buttons = stop,
                    )
                }
            }
            is GlassesAlert.Kind.PreReminder -> {
                val name = if (alert.isIftar) "Iftar" else if (alert.isJumuah) "Jumu'ah" else kind.prayer.title
                LensCard(LensCard.Kind.Reminder, LensIcon.Clock, "Reminder", "$name in ${kind.minutes} min", t(alert.eventTime), footnotes = listOf(c.timesLine), buttons = listOf(ok, allToday))
            }
            is GlassesAlert.Kind.Suhoor ->
                if (alert.imsak != null) LensCard(LensCard.Kind.Suhoor, LensIcon.Moon, "Suhoor reminder", "Imsak in ${kind.minutes} min",
                    "Imsak ${t(alert.imsak)} · Fajr ${t(alert.fajr)}", footnotes = listOf(c.timesLine), buttons = listOf(ok, allToday))
                else LensCard(LensCard.Kind.Suhoor, LensIcon.Moon, "Suhoor reminder", "Fajr in ${kind.minutes} min",
                    "Suhoor ends at Fajr, ${t(alert.fajr)}", footnotes = listOf(c.timesLine), buttons = listOf(ok, allToday))
            GlassesAlert.Kind.Imsak -> LensCard(LensCard.Kind.Imsak, LensIcon.Moon, "Imsak", "Stop eating soon",
                "Fajr ends suhoor at ${t(alert.fajr)}", footnotes = listOf(c.timesLine), buttons = listOf(ok, allToday))
        }
    }
}

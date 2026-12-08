// The Android app's side of the glasses module. It is compiled only with `-Pglasses` (testers); store builds compile the empty
// version in apps/android/app/src/noglasses instead and contain nothing of Meta's.
package com.muslimsalat.app.glasses

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.muslimsalat.app.App
import com.muslimsalat.app.alarm.AdhanService
import com.muslimsalat.app.app
import com.muslimsalat.app.core.AlarmEvent
import com.muslimsalat.app.core.EventKind
import com.muslimsalat.app.core.Prayer
import com.muslimsalat.app.core.Ramadan
import com.muslimsalat.app.core.TimesData
import com.muslimsalat.app.ui.AppButton
import com.muslimsalat.app.ui.ButtonLook
import com.muslimsalat.app.ui.Icons
import com.muslimsalat.app.ui.Line
import com.muslimsalat.app.ui.ListPanel
import com.muslimsalat.app.ui.LocalPalette
import com.muslimsalat.app.ui.Notice
import com.muslimsalat.app.ui.Page
import com.muslimsalat.app.ui.SectionLabel
import com.muslimsalat.app.ui.SwitchLine
import com.muslimsalat.app.ui.Words
import com.muslimsalat.glasses.GlassesAlert
import com.muslimsalat.glasses.GlassesContext
import com.muslimsalat.glasses.GlassesDayTimes
import com.muslimsalat.glasses.GlassesPrayer
import com.muslimsalat.glasses.GlassesSound
import com.muslimsalat.glasses.dat.GlassesCoordinator
import java.time.Instant
import java.time.LocalDate

object GlassesHook {
    const val AVAILABLE = true

    // Holds only the application context.
    @SuppressLint("StaticFieldLeak")
    private lateinit var coordinator: GlassesCoordinator

    fun start(app: App) {
        coordinator = GlassesCoordinator(app, app.scope)
        coordinator.context = { context(app) }
        coordinator.onStop = { AdhanService.stopNow(app) }
        coordinator.start()
    }

    fun launched(intent: Intent?) = coordinator.handle(intent)

    /** The adhan has started, possibly with the app closed. */
    fun prayerTime(context: Context, event: AlarmEvent) {
        if (event.kind != EventKind.PRAYER && event.kind != EventKind.TEST) return
        val data = context.app.repo.current.data ?: return
        val day = data.days[event.date] ?: return
        val fajr = day.fajr?.let(data::instant) ?: return
        val adjust = context.app.repo.current.settings.hijriAdjust
        val alert = GlassesAlert(
            kind = GlassesAlert.Kind.Prayer(event.prayer.toGlasses()),
            fireDate = event.at,
            eventTime = event.at,
            imsak = day.imsak?.let(data::instant)?.takeIf { it.isBefore(fajr) },
            fajr = fajr,
            isRamadan = Ramadan.day(data, event.date, adjust) != null,
            isIftar = event.iftar,
            isJumuah = event.jumuah,
        )
        coordinator.prayerTime(alert, GlassesSound.FullAdhan)
    }

    private fun Prayer.toGlasses() = GlassesPrayer.entries[ordinal]

    /** The saved times in the shape the lens cards read. Null before a place has been chosen. */
    private fun context(app: App): GlassesContext? {
        val state = app.repo.current
        val data: TimesData = state.data ?: return null
        val now = Instant.now()
        val today = data.dateAt(now)
        fun times(date: LocalDate): GlassesDayTimes? {
            val day = data.days[date] ?: return null
            val at = Prayer.entries.map { day.time(it)?.let(data::instant) ?: return null }
            return GlassesDayTimes(
                at[0], at[1], at[2], at[3], at[4], at[5],
                imsak = day.imsak?.let(data::instant)?.takeIf { it.isBefore(at[0]) },
                ramadanDay = Ramadan.day(data, date, state.settings.hijriAdjust),
            )
        }
        return GlassesContext(
            now = now,
            zone = data.meta.zone,
            placeName = data.meta.city,
            mosqueName = data.meta.methodName,
            qiblaDegrees = data.meta.qibla,
            use24Hour = Words.is24Hour(app, state.settings),
            today = times(today),
            tomorrow = times(today.plusDays(1)),
        )
    }

    /** The row after Ramadan in Settings. */
    @Composable
    fun SettingsRow(selected: Boolean, open: () -> Unit) {
        val state by coordinator.state.collectAsStateWithLifecycle()
        Line(
            "Glasses", if (state.link == GlassesCoordinator.Link.Connected) "On" else "Off",
            icon = Icons.glasses, onClick = open, last = true, selected = selected,
        )
    }

    /** Settings, Glasses: the "Lens and voice" board of the approved design. English only, as it is for testers. */
    @Composable
    fun Screen(onBack: (() -> Unit)?) {
        val state by coordinator.state.collectAsStateWithLifecycle()
        val activity = LocalContext.current as? Activity
        val allow = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
            coordinator.start()
            if (granted && activity != null) coordinator.connect(activity)
        }
        val connected = state.link == GlassesCoordinator.Link.Connected
        Page("Glasses", onBack) {
            SectionLabel("Test version")
            ListPanel {
                Line(
                    state.glassesName ?: "Meta glasses",
                    when {
                        state.needsBluetooth -> "Allow Nearby devices to find your glasses"
                        state.link == GlassesCoordinator.Link.Connected -> "Connected through Meta AI"
                        state.link == GlassesCoordinator.Link.Connecting -> "Waiting for Meta AI"
                        state.link == GlassesCoordinator.Link.Unavailable -> "Install or update the Meta AI app"
                        else -> "Pair your glasses in the Meta AI app first"
                    },
                    last = true,
                )
            }
            if (!connected) {
                AppButton("Connect through Meta AI", {
                    if (state.needsBluetooth && Build.VERSION.SDK_INT >= 31) allow.launch(Manifest.permission.BLUETOOTH_CONNECT)
                    else if (activity != null) coordinator.connect(activity)
                })
            }
            ListPanel(border = LocalPalette.current.line) {
                SwitchLine("Lens card", "Meta Ray-Ban Display only", state.lensCard, coordinator::setLensCard)
                SwitchLine("Card at prayer time", "Sent when the adhan plays", state.cardAtPrayerTime, coordinator::setCardAtPrayerTime)
                SwitchLine("“Hey Meta, start MuslimSalat”", "Speaks the next prayer", state.voiceLaunch, coordinator::setVoiceLaunch, last = true)
            }
            if (connected) {
                AppButton("Show on glasses now", { coordinator.showNext() }, enabled = state.lensCard)
                AppButton("Disconnect", { if (activity != null) coordinator.disconnect(activity) }, look = ButtonLook.TEXT)
            }
            state.message?.let { Notice(Icons.warn, "Glasses", it) }
            Notice(
                Icons.info, "Testing",
                "Meta may collect data about the connection; the toolkit's analytics are switched off.",
            )
        }
    }
}

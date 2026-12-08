package com.muslimsalat.glasses.dat

import com.meta.wearable.dat.core.Wearables
import com.meta.wearable.dat.core.selectors.AutoDeviceSelector
import com.meta.wearable.dat.core.session.DeviceSession
import com.meta.wearable.dat.core.session.DeviceSessionState
import com.meta.wearable.dat.core.types.DeviceSessionError
import com.meta.wearable.dat.display.Display
import com.meta.wearable.dat.display.addDisplay
import com.meta.wearable.dat.display.removeDisplay
import com.meta.wearable.dat.display.types.DisplayState
import com.muslimsalat.glasses.LensAction
import com.muslimsalat.glasses.LensCard
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.TimeoutCancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeout
import kotlinx.coroutines.withTimeoutOrNull
import kotlin.time.Duration
import kotlin.time.Duration.Companion.seconds

/**
 * Shows [LensCard]s on a Meta Ray-Ban Display and reports button taps. Beta (testers) builds only.
 *
 * Follows Meta's Display lifecycle: a device session on a display-capable device, wait for STARTED, add Display, wait for its STARTED, then
 * send. Each send replaces everything on the lens (it dims at 20 s and sleeps at 25 s; the wearer must start the display session on the
 * glasses, so a send can wait or fail; that shows in [status]). The host registers with Meta AI first (`Wearables.startRegistration`).
 */
class GlassesDisplayController(
    private val scope: CoroutineScope,
    private val connectTimeout: Duration = 15.seconds,
) {
    sealed interface Status {
        data object Idle : Status
        data object Connecting : Status
        data object Showing : Status
        /** No display-capable glasses are connected, or the toolkit reported an error. The text is for the settings screen. */
        data class Unavailable(val message: String) : Status
        /** The DAT app on the glasses needs an update (Meta AI app). */
        data object GlassesUpdateRequired : Status
    }

    private val _status = MutableStateFlow<Status>(Status.Idle)
    val status: StateFlow<Status> = _status

    /** Called when the wearer taps a button. [LensAction.Close] also closes the session here; the host decides what the others do. */
    var onAction: ((LensAction) -> Unit)? = null

    private var session: DeviceSession? = null
    private var display: Display? = null
    private var errorJob: Job? = null

    /** Sends one card, connecting first if needed. Returns whether the card reached the lens. */
    suspend fun show(card: LensCard): Boolean {
        val d = display ?: connect() ?: return false
        val result = d.sendContent(LensRenderer.content(card) { action -> scope.launch { handle(action) } })
        var ok = false
        result.fold(
            onSuccess = { _status.value = Status.Showing; ok = true },
            onFailure = { error, _ -> _status.value = Status.Unavailable(error.description) },
        )
        return ok
    }

    /** Clears the lens and ends the session. Safe to call when nothing is open. */
    fun close() {
        errorJob?.cancel(); errorJob = null
        val s = session
        if (s != null) {
            s.removeDisplay() // Display first, then its session
            s.stop()
        }
        display = null
        session = null
        _status.value = Status.Idle
    }

    private fun handle(action: LensAction) {
        onAction?.invoke(action)
        if (action == LensAction.Close) close()
    }

    private suspend fun connect(): Display? {
        _status.value = Status.Connecting
        var created: DeviceSession? = null
        val selector = AutoDeviceSelector(filter = { it.isDisplayCapable() })
        // The selector fills in from the device stream; wait for it to pick a pair before creating the session.
        if (withTimeoutOrNull(connectTimeout) { selector.activeDeviceFlow().first { it != null } } == null) {
            fail(DeviceSessionError.NO_ELIGIBLE_DEVICE)
            return null
        }
        Wearables.createSession(selector).fold(
            onSuccess = { created = it },
            onFailure = { error, _ -> fail(error) },
        )
        val s = created ?: return null
        session = s
        errorJob = scope.launch { s.errors.collect { fail(it) } }
        return try {
            s.start()
            withTimeout(connectTimeout) { s.state.first { it == DeviceSessionState.STARTED } }
            var attached: Display? = null
            s.addDisplay().fold(onSuccess = { attached = it }, onFailure = { error, _ -> fail(error) })
            val d = attached ?: return null
            display = d
            withTimeout(connectTimeout) { d.state.first { it == DisplayState.STARTED } }
            d
        } catch (_: TimeoutCancellationException) {
            tearDown(Status.Unavailable(
                if (display == null) "The glasses did not start a session." else "The lens did not start. Start the display session on your glasses.",
            ))
            null
        }
    }

    private fun fail(error: DeviceSessionError) {
        _status.value = when (error) {
            DeviceSessionError.DAT_APP_ON_THE_GLASSES_UPDATE_REQUIRED -> Status.GlassesUpdateRequired
            DeviceSessionError.NO_ELIGIBLE_DEVICE -> Status.Unavailable("No glasses with a display are connected.")
            else -> Status.Unavailable(error.description)
        }
    }

    private fun tearDown(final: Status) {
        close()
        _status.value = final
    }
}

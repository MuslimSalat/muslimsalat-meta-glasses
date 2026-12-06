package com.muslimsalat.glasses.dat

import android.content.Intent
import com.meta.wearable.dat.core.Wearables
import com.meta.wearable.dat.core.selectors.AutoDeviceSelector
import com.meta.wearable.dat.core.voiceinvocations.VoiceInvocationsStream
import com.meta.wearable.dat.core.voiceinvocations.isVoiceInvocationsIntent
import com.meta.wearable.dat.core.voiceinvocations.startVoiceInvocationsStream
import com.meta.wearable.dat.core.voiceinvocations.types.actions.LaunchApp
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

/**
 * "Hey Meta, start MuslimSalat": the glasses ask the phone app to open, and the app answers once. Experimental in the toolkit, so
 * testers only; it cannot go to a production release channel yet.
 *
 * Two ways in: the app was cold-started by the request (check [isLaunchIntent] in `onCreate` and `onNewIntent`), or it is running and the
 * stream delivers a [LaunchApp] ([onLaunch]).
 */
class GlassesVoiceLaunch(private val scope: CoroutineScope) {
    /** Called for each launch request. Show the next-prayer card here (`LensCards.glance`). */
    var onLaunch: (() -> Unit)? = null
    var onError: ((String) -> Unit)? = null

    private var stream: VoiceInvocationsStream? = null
    private var jobs = emptyList<Job>()

    val isRunning: Boolean get() = stream != null

    fun start() {
        stop()
        val s = Wearables.startVoiceInvocationsStream(AutoDeviceSelector())
        stream = s
        jobs = listOf(
            scope.launch {
                s.invocations.collect { invocation ->
                    // LaunchApp is the only invocation the toolkit delivers today; anything else has no handle to answer.
                    if (invocation is LaunchApp) {
                        onLaunch?.invoke()
                        // Every delivered invocation must be answered exactly once.
                        invocation.responseHandle.sendSuccess(actionOutput = null)
                    }
                }
            },
            scope.launch { s.errors.collect { onError?.invoke(it.toString()) } },
        )
    }

    fun stop() {
        jobs.forEach { it.cancel() }
        jobs = emptyList()
        stream?.close()
        stream = null
    }

    companion object {
        /** True when this intent is the cold or warm launch from "Hey Meta, start ...". Use the toolkit's check, never the extras. */
        fun isLaunchIntent(intent: Intent?): Boolean = intent != null && isVoiceInvocationsIntent(intent)
    }
}

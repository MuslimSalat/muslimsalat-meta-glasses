package com.muslimsalat.glasses.dat

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.speech.tts.TextToSpeech
import com.meta.wearable.dat.core.Wearables
import com.meta.wearable.dat.core.types.Device
import com.meta.wearable.dat.core.types.DeviceIdentifier
import com.meta.wearable.dat.core.types.LinkState
import com.meta.wearable.dat.core.types.RegistrationState
import com.muslimsalat.glasses.GlassesAlert
import com.muslimsalat.glasses.GlassesContext
import com.muslimsalat.glasses.GlassesPlanner
import com.muslimsalat.glasses.GlassesSound
import com.muslimsalat.glasses.LensAction
import com.muslimsalat.glasses.LensCard
import com.muslimsalat.glasses.LensCards
import com.muslimsalat.glasses.SpokenLines
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlin.time.Duration.Companion.seconds

/**
 * Everything the phone app's "Lens and voice" screen needs, in one object, so the app never touches Meta's toolkit itself.
 *
 * The app calls [start] at launch, passes launch intents to [handle], supplies [context] from its saved times and calls [prayerTime]
 * when it plays an alert. Testers' builds only. Use from the main thread.
 */
class GlassesCoordinator(appContext: Context, private val scope: CoroutineScope) {
    enum class Link { Unavailable, NotConnected, Connecting, Connected }

    data class State(
        val link: Link = Link.NotConnected,
        /** Android will not let the toolkit start until "Nearby devices" is allowed. */
        val needsBluetooth: Boolean = true,
        val glassesName: String? = null,
        val hasDisplay: Boolean = false,
        /** The last problem, in words for the settings screen. */
        val message: String? = null,
        val lensCard: Boolean = true,
        val cardAtPrayerTime: Boolean = true,
        val voiceLaunch: Boolean = true,
    )

    private val app = appContext.applicationContext
    private val prefs = app.getSharedPreferences("glasses", Context.MODE_PRIVATE)
    private val _state = MutableStateFlow(
        State(
            lensCard = prefs.getBoolean("lensCard", true),
            cardAtPrayerTime = prefs.getBoolean("cardAtPrayerTime", true),
            voiceLaunch = prefs.getBoolean("voiceLaunch", true),
        ),
    )
    val state: StateFlow<State> = _state

    /** The times to show, read fresh each time. Null when the app has none saved. */
    var context: () -> GlassesContext? = { null }

    /** The wearer tapped Stop on the lens. */
    var onStop: () -> Unit = {}

    private var started = false
    private var controller: GlassesDisplayController? = null
    private var voice: GlassesVoiceLaunch? = null
    private var closing: Job? = null
    private val deviceJobs = mutableMapOf<DeviceIdentifier, Job>()
    private val devices = mutableMapOf<DeviceIdentifier, Device>()
    private var speech: TextToSpeech? = null
    private var lastVoice = 0L

    /** Starts the toolkit once Bluetooth is allowed. Safe to call again, for example right after the user allows it. */
    fun start() {
        val allowed = app.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED ||
            android.os.Build.VERSION.SDK_INT < 31
        _state.update { it.copy(needsBluetooth = !allowed) }
        if (!allowed || started) return
        started = true
        GlassesDat.initialize(app)
        controller = GlassesDisplayController(scope).also { c ->
            c.onAction = ::act
            scope.launch {
                c.status.collect { status ->
                    when (status) {
                        is GlassesDisplayController.Status.Unavailable -> say(status.message)
                        GlassesDisplayController.Status.GlassesUpdateRequired -> say("Update your glasses in the Meta AI app, then try again.")
                        else -> {}
                    }
                }
            }
        }
        scope.launch {
            Wearables.registrationState.collect { registration ->
                _state.update {
                    it.copy(
                        link = when (registration) {
                            RegistrationState.UNAVAILABLE -> Link.Unavailable
                            RegistrationState.AVAILABLE -> Link.NotConnected
                            RegistrationState.REGISTERING, RegistrationState.UNREGISTERING -> Link.Connecting
                            RegistrationState.REGISTERED -> Link.Connected
                        },
                    )
                }
                syncVoice()
            }
        }
        scope.launch { Wearables.registrationErrorStream.collect { say(it.description) } }
        scope.launch { Wearables.devices.collect(::devicesChanged) }
    }

    /** "Hey Meta, start MuslimSalat" can also start the app from cold: pass every launch intent here. */
    fun handle(intent: Intent?) {
        if (!GlassesVoiceLaunch.isLaunchIntent(intent)) return
        launchedByVoice()
    }

    /** Opens Meta AI so the wearer can allow this app. */
    fun connect(activity: Activity) {
        start()
        if (!started) return
        _state.update { it.copy(message = null) }
        Wearables.startRegistration(activity)
    }

    fun disconnect(activity: Activity) {
        if (!started) return
        controller?.close()
        Wearables.startUnregistration(activity)
    }

    fun setLensCard(on: Boolean) {
        prefs.edit().putBoolean("lensCard", on).apply()
        _state.update { it.copy(lensCard = on) }
        if (!on) close()
    }

    fun setCardAtPrayerTime(on: Boolean) {
        prefs.edit().putBoolean("cardAtPrayerTime", on).apply()
        _state.update { it.copy(cardAtPrayerTime = on) }
    }

    fun setVoiceLaunch(on: Boolean) {
        prefs.edit().putBoolean("voiceLaunch", on).apply()
        _state.update { it.copy(voiceLaunch = on) }
        syncVoice()
    }

    /** The next-prayer card. */
    fun showNext() = show(context()?.let(LensCards::glance) ?: LensCards.empty(), GlassesPlanner.SILENT_CARD_SECONDS)

    fun showToday() = show(context()?.let(LensCards::today) ?: LensCards.empty(), GlassesPlanner.SILENT_CARD_SECONDS)

    /** The phone is sounding an alert: send its card, if the wearer asked for that. */
    fun prayerTime(alert: GlassesAlert, sound: GlassesSound?) {
        val s = _state.value
        if (s.link != Link.Connected || !s.hasDisplay || !s.lensCard || !s.cardAtPrayerTime) return
        val c = context() ?: return
        show(LensCards.alert(alert, c), GlassesPlanner.cardSeconds(sound))
    }

    fun close() {
        closing?.cancel()
        controller?.close()
    }

    private fun show(card: LensCard, seconds: Long) {
        val c = controller ?: return
        _state.update { it.copy(message = null) }
        closing?.cancel()
        closing = scope.launch {
            if (!c.show(card)) return@launch
            delay(seconds.seconds)
            c.close()
        }
    }

    private fun act(action: LensAction) {
        when (action) {
            LensAction.Today -> showToday()
            LensAction.Retry -> showNext()
            LensAction.Stop -> {
                onStop()
                close()
            }
            LensAction.Dismiss, LensAction.Ok, LensAction.Close -> close()
        }
    }

    private fun devicesChanged(identifiers: Set<DeviceIdentifier>) {
        (deviceJobs.keys - identifiers).toList().forEach {
            deviceJobs.remove(it)?.cancel()
            devices.remove(it)
        }
        for (id in identifiers - deviceJobs.keys) {
            val metadata = Wearables.devicesMetadata[id] ?: continue
            deviceJobs[id] = scope.launch {
                metadata.collect {
                    devices[id] = it
                    describe()
                }
            }
        }
        describe()
    }

    private fun describe() {
        // A pair with a display wins over one without, a connected pair over one in its case.
        val best = devices.values.maxByOrNull { (if (it.isDisplayCapable()) 2 else 0) + (if (it.linkState == LinkState.CONNECTED) 1 else 0) }
        _state.update { it.copy(glassesName = best?.name, hasDisplay = best?.isDisplayCapable() == true) }
    }

    /** Listens while registered and switched on. The toolkit follows whichever pair is connected. */
    private fun syncVoice() {
        val wanted = _state.value.voiceLaunch && _state.value.link == Link.Connected
        if (wanted == (voice != null)) return
        if (!wanted) {
            voice?.stop()
            voice = null
            return
        }
        voice = GlassesVoiceLaunch(scope).also {
            it.onLaunch = ::launchedByVoice
            it.onError = ::say
            it.start()
        }
    }

    private fun launchedByVoice() {
        if (!_state.value.voiceLaunch) return
        // A cold start can arrive both as the intent and on the stream; answer once.
        val now = android.os.SystemClock.elapsedRealtime()
        if (lastVoice != 0L && now - lastVoice < 8_000) return
        lastVoice = now
        speak(context()?.let(SpokenLines::nextPrayer) ?: "I have no prayer times yet. Open MuslimSalat on your phone once.")
        if (_state.value.lensCard && _state.value.hasDisplay) showNext()
    }

    /** Spoken as media, which Android plays through the glasses while they are the Bluetooth speaker. */
    private fun speak(line: String) {
        val ready = speech
        if (ready != null) {
            ready.speak(line, TextToSpeech.QUEUE_FLUSH, null, "glasses")
            return
        }
        speech = TextToSpeech(app) { status ->
            if (status != TextToSpeech.SUCCESS) {
                speech = null
                return@TextToSpeech
            }
            speech?.setAudioAttributes(
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build(),
            )
            speech?.speak(line, TextToSpeech.QUEUE_FLUSH, null, "glasses")
        }
    }

    private fun say(message: String) = _state.update { it.copy(message = message) }
}

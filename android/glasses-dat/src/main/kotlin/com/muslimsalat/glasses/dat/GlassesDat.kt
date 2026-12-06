package com.muslimsalat.glasses.dat

import android.content.Context
import com.meta.wearable.dat.core.Wearables

/** One place for the toolkit set-up the host app does at launch. */
object GlassesDat {
    /**
     * Call once at launch, after the Bluetooth runtime permissions are granted. With the manifest meta-data left at "0" the toolkit stays
     * in Developer Mode, which is what testers use. Registration with Meta AI (`Wearables.startRegistration(activity)`) is the host's step.
     */
    fun initialize(context: Context) {
        Wearables.initialize(context)
    }
}

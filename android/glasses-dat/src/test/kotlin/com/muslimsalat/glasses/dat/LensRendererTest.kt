package com.muslimsalat.glasses.dat

import com.meta.wearable.dat.display.views.IconName
import com.muslimsalat.glasses.LensIcon
import com.muslimsalat.glasses.LensRow
import kotlin.test.Test
import kotlin.test.assertEquals

class LensRendererTest {
    @Test fun iconsMapToTheToolkitsOwnIcons() {
        assertEquals(IconName.CLOCK, LensRenderer.icon(LensIcon.Clock))
        assertEquals(IconName.BELL, LensRenderer.icon(LensIcon.Bell))
        assertEquals(IconName.CLOUD_CRESCENT_MOON, LensRenderer.icon(LensIcon.Moon))
        assertEquals(IconName.COMPASS_NORTH_UP_RED, LensRenderer.icon(LensIcon.Compass))
    }

    @Test fun aRowWithANoteShowsItAfterTheLabel() {
        assertEquals("Fajr · suhoor ends", LensRenderer.rowLabel(LensRow("Fajr", "suhoor ends", "6:05 am", LensRow.State.Upcoming)))
        assertEquals("Asr", LensRenderer.rowLabel(LensRow("Asr", null, "1:37 pm", LensRow.State.Next)))
    }
}

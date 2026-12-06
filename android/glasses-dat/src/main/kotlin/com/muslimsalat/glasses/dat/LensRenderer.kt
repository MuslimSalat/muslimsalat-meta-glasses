package com.muslimsalat.glasses.dat

import com.meta.wearable.dat.display.views.ActionRole
import com.meta.wearable.dat.display.views.Alignment
import com.meta.wearable.dat.display.views.ButtonStyle
import com.meta.wearable.dat.display.views.ContentScope
import com.meta.wearable.dat.display.views.Direction
import com.meta.wearable.dat.display.views.FlexBoxBackground
import com.meta.wearable.dat.display.views.IconName
import com.meta.wearable.dat.display.views.IconStyle
import com.meta.wearable.dat.display.views.TextColor
import com.meta.wearable.dat.display.views.TextStyle
import com.muslimsalat.glasses.LensAction
import com.muslimsalat.glasses.LensCard
import com.muslimsalat.glasses.LensIcon
import com.muslimsalat.glasses.LensRow

/**
 * Turns a [LensCard] (plain data from glasses-core) into the toolkit's Display DSL. The lens takes one root flex box per send; black is
 * see-through, so the card uses the lens's own card background and the three text styles instead of custom colours.
 */
object LensRenderer {
    fun icon(icon: LensIcon): IconName = when (icon) {
        LensIcon.Clock -> IconName.CLOCK
        LensIcon.Bell -> IconName.BELL
        LensIcon.Moon -> IconName.CLOUD_CRESCENT_MOON
        LensIcon.Compass -> IconName.COMPASS_NORTH_UP_RED
    }

    /** The card as a send block. [onAction] gets the button's action when the wearer taps it (on the toolkit's callback thread). */
    fun content(card: LensCard, onAction: (LensAction) -> Unit): ContentScope.() -> Unit = {
        flexBox(direction = Direction.COLUMN, gap = 10, padding = 24, background = FlexBoxBackground.CARD) {
            flexBox(direction = Direction.ROW, gap = 8, crossAlignment = Alignment.CENTER) {
                icon(name = icon(card.icon), style = IconStyle.FILLED)
                text(card.eyebrow, style = TextStyle.META, color = TextColor.SECONDARY)
            }
            if (card.heading.isNotEmpty()) text(card.heading, style = TextStyle.HEADING)
            if (card.body.isNotEmpty()) text(card.body, style = TextStyle.BODY)
            for (row in card.rows) {
                val next = row.state == LensRow.State.Next
                val color = if (row.state == LensRow.State.Past) TextColor.SECONDARY else TextColor.PRIMARY
                val style = if (next) TextStyle.HEADING else TextStyle.BODY
                flexBox(direction = Direction.ROW, gap = 8, crossAlignment = Alignment.CENTER) {
                    flexBox(direction = Direction.COLUMN, flexGrow = 1f) {
                        text(rowLabel(row), style = style, color = color)
                    }
                    text(row.time, style = style, color = color)
                }
            }
            for (line in card.footnotes) text(line, style = TextStyle.META, color = TextColor.SECONDARY)
            if (card.buttons.isNotEmpty()) {
                buttonGroup {
                    for (b in card.buttons) {
                        button(
                            b.label,
                            style = if (b.primary) ButtonStyle.PRIMARY else ButtonStyle.SECONDARY,
                            onClick = { onAction(b.action) },
                            actionRole = if (b.primary) ActionRole.PRIMARY else null,
                        )
                    }
                }
            }
        }
    }

    internal fun rowLabel(row: LensRow): String = row.note?.let { "${row.label} · $it" } ?: row.label
}

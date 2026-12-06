import GlassesCore
import MWDATDisplay

/// Turns a `LensCard` (plain data from GlassesCore) into the toolkit's Display components.
/// Meta's lens takes one root `FlexBox` per send; black is see-through, so the card uses the lens's own card background and text
/// styles rather than custom colours (the toolkit offers only heading, body and meta text, primary and secondary colour).
public enum LensRenderer {
    public static func icon(_ icon: LensIcon) -> IconName {
        switch icon {
        case .clock: .clock
        case .bell: .bell
        case .moon: .cloudCrescentMoon
        case .compass: .compassNorthUpRed
        }
    }

    /// `onAction` is called with the button's action when the wearer taps it. It runs on the toolkit's callback thread.
    public static func view(for card: LensCard, onAction: @escaping @Sendable (LensAction) -> Void) -> FlexBox {
        FlexBox(direction: .column, spacing: 10, alignment: .start, crossAlignment: .stretch) {
            FlexBox(direction: .row, spacing: 8, crossAlignment: .center) {
                Icon(name: icon(card.icon), style: .filled)
                Text(card.eyebrow, style: .meta, color: .secondary)
            }
            if !card.heading.isEmpty {
                Text(card.heading, style: .heading)
            }
            if !card.body.isEmpty {
                Text(card.body, style: .body)
            }
            for row in card.rows {
                FlexBox(direction: .row, spacing: 8, alignment: .start, crossAlignment: .center) {
                    Text(row.note.map { "\(row.label) · \($0)" } ?? row.label,
                         style: row.state == .next ? .heading : .body, color: row.state == .past ? .secondary : .primary)
                        .flexGrow(1)
                    Text(row.time, style: row.state == .next ? .heading : .body, color: row.state == .past ? .secondary : .primary)
                }
            }
            for line in card.footnotes {
                Text(line, style: .meta, color: .secondary)
            }
            if !card.buttons.isEmpty {
                ButtonGroup(alignment: .center) {
                    for button in card.buttons {
                        makeButton(button, onAction)
                    }
                }
            }
        }
        .padding(24)
        .background(.card)
    }

    private static func makeButton(_ button: LensButton, _ onAction: @escaping @Sendable (LensAction) -> Void) -> Button {
        let action = button.action
        let made = Button(label: button.label, style: button.primary ? .primary : .secondary, onClick: { onAction(action) })
        return button.primary ? made.actionRole(.primary) : made // the toolkit has one role: the default action
    }
}

import MetroPocketCore
import SwiftUI

/// DEMO chip (top bar, settings). Always visible for Mock data.
struct DemoChip: View {
    var l: L10n
    var size: CGFloat = 12
    var body: some View {
        Text(l.t("demo"))
            .font(.sys(size, weight: .bold))
            .tracking(1)
            .foregroundStyle(Palette.lcd)
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(Capsule().fill(Palette.pixelPrimary))
            .fixedSize()
            .help(l.t("demoData"))
            .accessibilityLabel(l.t("demoData"))
            .accessibilityIdentifier("demo-badge")
    }
}

/// Line chip: M6 dark on LCD green, RER on pixel secondary with paper text.
struct LineChip: View {
    var line: String
    var size: CGFloat = 13
    var isRER: Bool { line.uppercased().hasPrefix("RER") }
    var body: some View {
        Text(line)
            .font(.sys(size, weight: .bold))
            .foregroundStyle(isRER ? Palette.paper : Palette.lcd)
            .padding(.horizontal, 7).padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 6).fill(isRER ? Palette.pixelSecondary : Palette.pixelPrimary))
            .fixedSize()
    }
}

/// "HH:mm" with a superscript "+1" when the time is on the next day relative to `now`.
func timeText(_ date: Date, now: Date?, size: CGFloat, weight: Font.Weight = .bold, l: L10n) -> Text {
    let base = Text(ServiceTime.hm(date)).font(Fonts.body(size, weight))
    guard ServiceTime.isNextDay(date, relativeTo: now) else { return base }
    let sup = max(9, (size * 0.55).rounded())
    return base + Text("+1").font(.sys(sup, weight: .bold)).baselineOffset(size * 0.42)
}

struct Card<Content: View>: View {
    /// Stretch to the row height (wide layout: both home cards equal, like the prototype grid).
    var fillHeight = false
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(Spacing.m)
            .frame(maxWidth: .infinity, maxHeight: fillHeight ? .infinity : nil, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: Radius.card).fill(Palette.paper))
            .overlay(RoundedRectangle(cornerRadius: Radius.card).strokeBorder(Palette.shellDark, lineWidth: 2))
    }
}

struct CardTitle: View {
    var text: String
    var body: some View {
        Text(text).font(Fonts.pixel(17)).foregroundStyle(Palette.pixelPrimary)
            .padding(.bottom, 6)
            .accessibilityAddTraits(.isHeader)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var fullWidth = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.sys(15, weight: .bold))
            .foregroundStyle(Palette.lcd)
            .padding(.horizontal, 14)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: 44)
            .background(RoundedRectangle(cornerRadius: Radius.button).fill(Palette.pixelPrimary))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(Rectangle())
    }
}

struct GhostButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.sys(15, weight: .bold))
            .foregroundStyle(Palette.pixelPrimary)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(RoundedRectangle(cornerRadius: Radius.button).strokeBorder(Palette.pixelPrimary, lineWidth: 2))
            .opacity(isEnabled ? 1 : 0.55)
            .contentShape(Rectangle())
    }
}

/// A feature that is not connected yet: dashed muted outline, muted text, never looks tappable.
struct UnavailableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.sys(15, weight: .semibold))
            .foregroundStyle(Palette.shellInk)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(RoundedRectangle(cornerRadius: Radius.button).fill(Palette.shell))
            .overlay(RoundedRectangle(cornerRadius: Radius.button)
                .strokeBorder(Palette.shellInk, style: StrokeStyle(lineWidth: 2, dash: [5, 4])))
            .lineLimit(1)
            .fixedSize()
    }
}

/// Square 44×44 icon button (gear, compact).
struct IconButton: View {
    var icon: String
    var label: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            PixelIcon(icon, size: 20)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12).fill(Palette.paper))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.shellDark, lineWidth: 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Catch badge: shape + text, never colour alone.
struct CatchBadge: View {
    var status: CatchStatus
    var l: L10n
    var body: some View {
        let shape = Capsule(style: .circular)
        Text(l.catchLabel(status))
            .font(.sys(12, weight: .bold))
            .foregroundStyle(status == .tooLate ? Palette.alert : Palette.pixelPrimary)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(shape.fill(status == .catchable ? Palette.lcd : status == .tight ? Palette.lcdHighlight : Palette.paper))
            .overlay(
                shape.strokeBorder(status == .tooLate ? Palette.alert : Palette.pixelPrimary,
                                   style: StrokeStyle(lineWidth: 2, dash: status == .tight ? [4, 3] : []))
            )
            .fixedSize()
    }
}

/// Note under the LCD (alert left border, paper background).
struct AlertNote: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.sys(14))
            .foregroundStyle(Palette.pixelPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 6).padding(.leading, 14).padding(.trailing, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 6).fill(Palette.paper)
                    .overlay(alignment: .leading) { Rectangle().fill(Palette.alert).frame(width: 4) }
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            )
    }
}

struct SmallNote: View {
    var text: String
    var size: CGFloat = 12
    var body: some View {
        Text(text).font(.sys(size)).foregroundStyle(Palette.pixelSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Origin → Home row.
struct OriginDestRow: View {
    var origin: String
    var dest: String
    var leadingIcon: String? = "pin"
    var body: some View {
        HStack(spacing: 6) {
            if let leadingIcon { PixelIcon(leadingIcon, size: 18) }
            Text(origin)
            Text("→").foregroundStyle(Palette.pixelSecondary).accessibilityHidden(true)
            Text(dest)
        }
        .font(.sys(16, weight: .semibold))
        .foregroundStyle(Palette.pixelPrimary)
        .padding(.bottom, 8)
    }
}

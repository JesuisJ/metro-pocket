import MetroPocketCore
import SwiftUI

struct Countdown {
    var big: String, unit: String, label: String

    init(_ st: HomeStatus, _ l: L10n) {
        if st.mochi == .unknown { big = "--"; unit = ""; label = l.t("unknownLbl"); return }
        if st.mochi == .missed { big = "--"; unit = ""; label = l.t("missedLbl"); return }
        guard let r = st.remainingMinutes else { big = "--"; unit = ""; label = l.t("unknownLbl"); return }
        if r < 0 { big = "+\(-r)"; unit = l.t("min"); label = l.t("lateBy") } else { big = "\(r)"; unit = l.t("min"); label = l.t("leaveIn") }
    }
}

/// Speech bubble with a pixel border and a tail (left, up or none).
struct Bubble: View {
    enum Tail { case left, up, none }
    var text: String
    var tail: Tail
    var size: CGFloat = 16
    var body: some View {
        Text(text)
            .font(Fonts.pixel(size))
            .foregroundStyle(Palette.pixelPrimary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 8).fill(Palette.lcdHighlight))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.pixelPrimary, lineWidth: 2))
            .overlay(alignment: tail == .left ? .leading : .top) {
                switch tail {
                case .left: Triangle(direction: .left).fill(Palette.pixelPrimary).frame(width: 8, height: 12).offset(x: -8, y: -3)
                case .up: Triangle(direction: .up).fill(Palette.pixelPrimary).frame(width: 12, height: 8).offset(y: -8)
                case .none: EmptyView()
                }
            }
            .accessibilityAddTraits(.updatesFrequently)
            .accessibilityIdentifier("mochi-bubble")
    }
}

struct Triangle: Shape {
    enum Direction { case left, up }
    var direction: Direction
    func path(in r: CGRect) -> Path {
        var p = Path()
        switch direction {
        case .left: p.move(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX, y: r.midY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        case .up: p.move(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.midX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        }
        p.closeSubpath()
        return p
    }
}

/// Cream device → dark bezel → green LCD with Mochi, bubble, countdown and "Leave by".
struct LCDDeviceView: View {
    enum Style { case row, column, mini }
    var status: HomeStatus
    var l: L10n
    var style: Style
    var animated = true

    var mochiWidth: CGFloat { style == .column ? 192 : style == .row ? 112 : 96 }
    var digitSize: CGFloat { style == .column ? 60 : style == .row ? 40 : 36 }

    var detail: String? {
        switch status.mochi {
        case .deadlinePassed: return status.routeStart.map { l.t("d_DEADLINE_PASSED", ["t": ServiceTime.hm($0)]) }
        case .missed: return l.t("d_MISSED")
        case .unknown: return status.reason.map(l.reason) ?? l.t("d_UNKNOWN")
        default: return nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            lcd
                .padding(8)
                .background(RoundedRectangle(cornerRadius: Radius.bezel).fill(Palette.shellInk))
            if style != .mini {
                if let detail { AlertNote(text: detail).padding(.horizontal, 2) }
                if status.isStale, let age = status.dataAgeMinutes { AlertNote(text: l.t("stale", ["n": "\(age)"])).padding(.horizontal, 2) }
            }
        }
        .padding(style == .mini ? 0 : 8)
        .background(style == .mini ? nil : RoundedRectangle(cornerRadius: Radius.device).fill(Palette.shell))
        .overlay(style == .mini ? nil : RoundedRectangle(cornerRadius: Radius.device).strokeBorder(Palette.shellDark, lineWidth: 2))
    }

    var mochi: some View {
        MochiView(state: status.mochi, label: "Mochi : \(l.bubble(status.mochi))", animated: animated)
            .frame(width: mochiWidth, height: mochiWidth * 23 / 32)
    }

    @ViewBuilder var lcd: some View {
        let cd = Countdown(status, l)
        let content = Group {
            if style == .row {
                HStack(alignment: .center, spacing: 10) {
                    mochi
                    info(cd, align: .leading)
                }
            } else {
                VStack(spacing: 8) {
                    mochi
                    info(cd, align: .center)
                }
                .frame(maxWidth: .infinity)
            }
        }
        content
            .padding(.top, style == .column ? 18 : 24)
            .padding(.horizontal, style == .column ? 14 : 10)
            .padding(.bottom, style == .column ? 18 : 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Radius.lcd).fill(Palette.lcd))
            .overlay(alignment: .topTrailing) {
                if style != .mini {
                    Text(l.t("demo"))
                        .font(.sys(10, weight: .bold)).tracking(1)
                        .foregroundStyle(Palette.lcd)
                        .padding(.horizontal, 5).padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 3).fill(Palette.pixelPrimary))
                        .padding(.top, 5).padding(.trailing, 8)
                        .accessibilityLabel(l.t("demoData"))
                }
            }
            .accessibilityElement(children: .contain)
    }

    func info(_ cd: Countdown, align: HorizontalAlignment) -> some View {
        VStack(alignment: align, spacing: 4) {
            Bubble(text: l.bubble(status.mochi), tail: style == .row ? .left : style == .column ? .up : .none)
                .padding(.bottom, 2)
            Text(cd.label).font(.sys(13, weight: .semibold))
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(cd.big).font(Fonts.digit(digitSize)).minimumScaleFactor(0.6).lineLimit(1)
                if !cd.unit.isEmpty { Text(cd.unit).font(.sys(16, weight: .bold)) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("countdown")
            leaveBy
            if style == .mini { miniNext.padding(.top, 2) }
        }
        .foregroundStyle(Palette.pixelPrimary)
        .multilineTextAlignment(align == .center ? .center : .leading)
    }

    @ViewBuilder var leaveBy: some View {
        if let rec = status.recommendedDeparture, status.mochi != .missed {
            let main = Text(l.t("leaveBy") + " ").font(.sys(14)) + timeText(rec, now: status.now, size: 16, l: l)
            if style == .mini {
                main
            } else {
                main + Text(" · " + l.t("margin")).font(.sys(12))
            }
        } else {
            Text(" ").font(.sys(14))
        }
    }

    @ViewBuilder var miniNext: some View {
        HStack(spacing: 6) {
            if let n = status.upcoming.first, let deps = status.nextDepartures {
                LineChip(line: deps.line)
                Text(l.t("inMin", ["n": "\(n.inMinutes)"]))
            } else {
                Text(status.isKnown ? l.t("serviceEnded") : l.t("noData"))
            }
        }
        .font(.sys(14, weight: .semibold))
    }
}

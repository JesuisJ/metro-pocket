import MetroPocketCore
import SwiftUI

struct StatCell: View {
    var label: String
    var value: Text
    var struck = false
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 12)).foregroundStyle(Palette.pixelSecondary)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            value.foregroundStyle(Palette.pixelPrimary).strikethrough(struck).opacity(struck ? 0.75 : 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct LineChips: View {
    var journey: Journey
    var struck = false
    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(journey.transitLegs.enumerated()), id: \.offset) { i, leg in
                if i > 0 { Text("›").foregroundStyle(Palette.pixelPrimary).accessibilityHidden(true) }
                LineChip(line: leg.line ?? leg.mode.rawValue)
            }
        }
        .opacity(struck ? 0.75 : 1)
        .padding(.bottom, 8)
    }
}

/// "Dernier trajet / Last ride home": route start, last boarding, arrival (+1 legend).
struct LastRideCard: View {
    var status: HomeStatus
    var l: L10n
    var origin: String
    var fillHeight = false
    var onSeeRoute: () -> Void

    var body: some View {
        let gone = status.mochi == .missed
        Card(fillHeight: fillHeight) {
            CardTitle(text: l.t("lastRide"))
            OriginDestRow(origin: origin, dest: l.t("home"))
            if let j = status.journey {
                LineChips(journey: j, struck: gone)
                HStack(alignment: .top, spacing: 8) {
                    StatCell(label: l.t("routeStart"), value: timeText(j.departure, now: status.now, size: 20, l: l), struck: gone)
                    if let b = j.lastBoarding {
                        StatCell(label: l.t("lastBoard", ["l": b.line ?? ""]), value: timeText(b.departure, now: status.now, size: 20, l: l), struck: gone)
                    }
                    StatCell(label: l.t("arrival"), value: timeText(j.arrival, now: status.now, size: 20, l: l), struck: gone)
                }
                .padding(.bottom, 10)
                if status.showsPlusOneLegend { SmallNote(text: l.t("plusOne")).padding(.bottom, 8) }
            } else {
                SmallNote(text: l.t("noData"), size: 14).padding(.bottom, 10)
            }
            Button(l.t("seeRoute"), action: onSeeRoute).buttonStyle(PrimaryButtonStyle())
        }
    }
}

/// "Prochain passage / Next departure" with the separate 2-min catch margin and the SIMULATED track.
struct NextDepartureCard: View {
    var status: HomeStatus
    var l: L10n
    var animated = true
    var fillHeight = false

    var body: some View {
        Card(fillHeight: fillHeight) {
            CardTitle(text: l.t("nextTitle"))
            if let d = status.nextDepartures {
                HStack(spacing: 6) {
                    LineChip(line: d.line)
                    Text(d.stop)
                    Text("→").foregroundStyle(Palette.pixelSecondary).accessibilityHidden(true)
                    Text(d.direction)
                }
                .font(.system(size: 16, weight: .semibold)).foregroundStyle(Palette.pixelPrimary)
                .padding(.bottom, 8)
            }
            content
        }
    }

    @ViewBuilder var content: some View {
        if !status.isKnown {
            SmallNote(text: l.t("noData"), size: 14)
        } else if let n = status.upcoming.first, let d = status.nextDepartures {
            HStack(spacing: 8) {
                Text(l.t("inMin", ["n": "\(n.inMinutes)"])).font(.system(size: 24, weight: .heavy))
                CatchBadge(status: n.catchStatus, l: l)
            }
            .foregroundStyle(Palette.pixelPrimary)
            HStack(spacing: 6) {
                PixelIcon("walk", size: 20)
                Text(l.t("walkTo", ["n": "\(d.walkMinutes)"])).font(.system(size: 14))
            }
            .foregroundStyle(Palette.pixelPrimary)
            .padding(.vertical, 6)
            if let track = d.track, let idx = d.trackStopIndex {
                TrackView(stops: track, stopIndex: idx, inMinutes: n.inMinutes, l: l, animated: animated)
            }
            if status.upcoming.count > 1 {
                let n2 = status.upcoming[1]
                (Text(l.t("then") + " ") + timeText(n2.time, now: status.now, size: 14, weight: .regular, l: l)
                    + Text(" (" + l.t("inMin", ["n": "\(n2.inMinutes)"]) + ")"))
                    .font(.system(size: 14)).foregroundStyle(Palette.pixelSecondary).padding(.top, 6)
            }
            SmallNote(text: l.t("catchRule", ["m": "\(Rules.catchMarginMinutes)"])).padding(.top, 4)
        } else {
            SmallNote(text: l.t("serviceEnded"), size: 14)
            if let d = status.nextDepartures, let track = d.track, let idx = d.trackStopIndex {
                TrackView(stops: track, stopIndex: idx, inMinutes: nil, l: l, animated: false)
            }
        }
    }
}

/// Pixel track. The train position is SIMULATED (Mock only) and always labelled as such.
struct TrackView: View {
    var stops: [String]
    var stopIndex: Int
    var inMinutes: Int?
    var l: L10n
    var animated = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func pos(_ i: Double) -> Double { 0.10 + i * 0.266 * (3.0 / Double(max(1, stops.count - 1))) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 10).fill(Palette.lcd)
                    Path { p in p.move(to: CGPoint(x: w * 0.06, y: 23.5)); p.addLine(to: CGPoint(x: w * 0.94, y: 23.5)) }
                        .stroke(Palette.pixelPrimary, style: StrokeStyle(lineWidth: 3, dash: [3, 3]))
                    ForEach(Array(stops.enumerated()), id: \.offset) { i, name in
                        VStack(spacing: 3) {
                            Rectangle().fill(i == stopIndex ? Palette.pixelPrimary : Palette.lcd)
                                .frame(width: 12, height: 12)
                                .overlay(Rectangle().strokeBorder(Palette.pixelPrimary, lineWidth: 3))
                            Text(name).font(.system(size: 10, weight: i == stopIndex ? .bold : .regular)).fixedSize()
                        }
                        .foregroundStyle(Palette.pixelPrimary)
                        .position(x: w * pos(Double(i)), y: 30)
                    }
                    if let inMinutes { train(w: w, inMinutes: inMinutes) }
                }
            }
            .frame(height: 54)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .accessibilityElement()
            .accessibilityLabel(l.t("simPos"))
            SmallNote(text: l.t("simPos"))
        }
        .padding(.top, 8)
    }

    @ViewBuilder func train(w: CGFloat, inMinutes: Int) -> some View {
        // 2 min between stops (mock assumption), animated in 24 steps over 6 s like the prototype.
        let from = max(0, Double(stopIndex) - Double(inMinutes) / 2)
        let to = Double(stopIndex)
        let icon = PixelIcon("metro", size: 18).background(Palette.lcd)
        if animated && !reduceMotion {
            TimelineView(.periodic(from: .distantPast, by: 0.25)) { ctx in
                let phase = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 6) / 6
                let step = (phase * 24).rounded(.down) / 24
                icon.position(x: w * pos(from + (to - from) * step), y: 3 + 9)
            }
        } else {
            icon.position(x: w * pos(to), y: 3 + 9)
        }
    }
}

/// Whole route as a proportional strip (wide windows only).
struct RouteStripCard: View {
    var status: HomeStatus
    var l: L10n

    var body: some View {
        if let j = status.journey {
            let gone = status.mochi == .missed
            Card {
                CardTitle(text: "\(l.t("lastRide")) · \(j.durationMinutes) \(l.t("min"))")
                GeometryReader { geo in
                    let weights = j.legs.map { CGFloat(max($0.durationMinutes, 6)) }
                    let total = weights.reduce(0, +)
                    let avail = geo.size.width - CGFloat(j.legs.count - 1) * 4
                    HStack(alignment: .top, spacing: 4) {
                        ForEach(Array(j.legs.enumerated()), id: \.offset) { i, leg in
                            segment(leg).frame(width: avail * weights[i] / total, alignment: .leading)
                        }
                    }
                }
                .frame(height: 48)
                .opacity(gone ? 0.75 : 1)
                (Text(l.t("demoData") + " · " + l.t("arrival") + " ") + timeText(j.arrival, now: status.now, size: 12, weight: .regular, l: l))
                    .font(.system(size: 12)).foregroundStyle(Palette.pixelSecondary).padding(.top, 2)
            }
        }
    }

    func segment(_ leg: Leg) -> some View {
        let solid = leg.mode.isTransit
        let rer = leg.mode == .rer
        let fg = solid ? (rer ? Palette.paper : Palette.lcd) : Palette.pixelPrimary
        let bg = solid ? (rer ? Palette.pixelSecondary : Palette.pixelPrimary) : Palette.lcdHighlight
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                if leg.mode == .walk { PixelIcon("walk", size: 16, color: fg) }
                if leg.mode == .transfer { PixelIcon("transfer", size: 16, color: fg) }
                Text(solid ? "\(leg.line ?? "") · \(leg.durationMinutes)′" : "\(leg.durationMinutes)′")
                    .font(.system(size: 13, weight: .bold)).lineLimit(1)
            }
            .foregroundStyle(fg)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 26, maxHeight: 26, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 6).fill(bg))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(solid ? bg : Palette.pixelSecondary,
                                                                     style: StrokeStyle(lineWidth: 2, dash: solid ? [] : [2, 2])))
            .clipped()
            Text(ServiceTime.hm(leg.departure)).font(Fonts.body(12)).foregroundStyle(Palette.pixelSecondary).lineLimit(1)
        }
        .help("\(ServiceTime.hm(leg.departure))–\(ServiceTime.hm(leg.arrival))")
    }
}

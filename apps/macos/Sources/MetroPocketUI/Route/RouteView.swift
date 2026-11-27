import MetroPocketCore
import SwiftUI

/// One row of the route timeline: a node (place + time) or a leg (walk / ride / transfer).
public struct TimelineRow: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case node, walk, ride, transfer, end }
    public var kind: Kind
    public var time: Date?
    public var icon: String
    public var title: String
    public var subtitle: String?
    public var line: String?          // chip shown before the title (ride) or after the subtitle (boarding node)
    public var chipInSubtitle = false

    /// Builds the rows exactly like the prototype: origin → walk → station (board) → ride → station (get off) → … → home.
    public static func build(_ j: Journey, l: L10n, origin: String) -> [TimelineRow] {
        var rows: [TimelineRow] = []
        let first = j.legs.first!
        rows.append(TimelineRow(kind: .node, time: first.departure, icon: "pin", title: origin))
        let minutes = { (n: Int) in "\(n) \(l.t("min"))" }
        for leg in j.legs {
            switch leg.mode {
            case .walk:
                rows.append(TimelineRow(kind: .walk, icon: "walk", title: "\(l.t("walk")) · \(minutes(leg.durationMinutes))",
                                        subtitle: leg.distanceMeters.map { "\($0) m" }))
            case .transfer:
                rows.append(TimelineRow(kind: .transfer, icon: "transfer", title: "\(l.t("transfer")) · \(minutes(leg.durationMinutes))",
                                        subtitle: "\(l.t("walk")) \(minutes(leg.walkMinutes ?? 0)) + \(l.t("wait")) \(minutes(leg.waitMinutes ?? 0))"))
            default:
                let stops = leg.stops.map { "\($0) \($0 == 1 ? l.t("stop1") : l.t("stops")) · " } ?? ""
                rows.append(TimelineRow(kind: .node, time: leg.departure, icon: "station", title: leg.from.name ?? "",
                                        subtitle: l.t("board"), line: leg.line, chipInSubtitle: true))
                rows.append(TimelineRow(kind: .ride, icon: leg.mode == .rer ? "rer" : "metro",
                                        title: "\(l.t("dir")) \(leg.direction ?? "")", subtitle: stops + minutes(leg.durationMinutes), line: leg.line))
                rows.append(TimelineRow(kind: .node, time: leg.arrival, icon: "station", title: leg.to.name ?? "", subtitle: l.t("alight")))
            }
        }
        let homeTown = j.legs.last?.to.name.map { " · \($0)" } ?? ""
        rows.append(TimelineRow(kind: .end, time: j.arrival, icon: "home", title: l.t("arrivalHome"), subtitle: l.t("home") + homeTown))
        return rows
    }
}

struct RouteView: View {
    var status: HomeStatus
    var l: L10n
    var origin: String

    var body: some View {
        VStack(spacing: 10) {
            if let j = status.journey {
                summary(j)
                timeline(j)
            } else {
                Card {
                    CardTitle(text: l.t("lastRide"))
                    Text(l.t("routeUnknown")).font(.sys(16)).foregroundStyle(Palette.pixelPrimary)
                    if let r = status.reason { SmallNote(text: l.reason(r), size: 14).padding(.top, 6) }
                }
            }
        }
    }

    func summary(_ j: Journey) -> some View {
        let gone = status.mochi == .missed
        let rec = Rules.recommendedDeparture(for: j)
        return Card {
            CardTitle(text: l.t("lastRide"))
            OriginDestRow(origin: origin, dest: l.t("home"))
            HStack(alignment: .top, spacing: 8) {
                StatCell(label: l.t("routeStart"), value: timeText(j.departure, now: status.now, size: 20, l: l), struck: gone)
                StatCell(label: l.t("arrival"), value: timeText(j.arrival, now: status.now, size: 20, l: l), struck: gone)
                StatCell(label: l.t("duration"), value: Text("\(j.durationMinutes) \(l.t("min"))").font(Fonts.body(20, .bold)), struck: gone)
            }
            .padding(.bottom, 10)
            (Text("\(l.transfers(j.transferCount)) · \(l.t("walking")) \(j.walkingMinutes) \(l.t("min")) · \(l.t("leaveBy")) ")
                + timeText(rec, now: status.now, size: 14, weight: .regular, l: l) + Text(" (\(l.t("margin")))"))
                .font(.sys(14)).foregroundStyle(Palette.pixelSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if status.showsPlusOneLegend { SmallNote(text: l.t("nextDay"), size: 14).padding(.top, 6) }
            if gone { AlertNote(text: l.t("routeMissed")).padding(.top, 8) }
        }
    }

    func timeline(_ j: Journey) -> some View {
        let rows = TimelineRow.build(j, l: l, origin: origin)
        let gone = status.mochi == .missed
        return Card {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                    TimelineRowView(row: row, isFirst: i == 0, now: status.now, l: l, struck: gone)
                }
            }
            .opacity(gone ? 0.85 : 1)
            SmallNote(text: l.t("demoData")).padding(.top, 4)
        }
    }
}

struct TimelineRowView: View {
    var row: TimelineRow
    var isFirst: Bool
    var now: Date?
    var l: L10n
    var struck: Bool

    var isLeg: Bool { row.kind == .walk || row.kind == .ride || row.kind == .transfer }
    /// "00:12+1" at 16 pt needs ~58 pt; grows with Dynamic Type on iOS (58 on macOS).
    var timeWidth: CGFloat { Fonts.scaled(58) }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Group {
                if let t = row.time { timeText(t, now: now, size: 16, l: l).strikethrough(struck) } else { Text("") }
            }
            .foregroundStyle(Palette.pixelPrimary)
            .padding(.top, 3)
            .lineLimit(1)
            .fixedSize()
            .frame(width: timeWidth, alignment: .leading)

            iconColumn
            bodyColumn
        }
        .padding(.vertical, 5)
        .background(alignment: .leading) { rail.frame(width: 30).offset(x: timeWidth + 8) }
        .accessibilityElement(children: .combine)
    }

    /// Vertical connector: dotted for walking/transfers, solid for rides.
    var rail: some View {
        GeometryReader { g in
            let h = g.size.height
            let top: CGFloat = isFirst ? h / 2 : 0
            let bottom: CGFloat = row.kind == .end ? h / 2 : h
            Path { p in p.move(to: CGPoint(x: 15, y: top)); p.addLine(to: CGPoint(x: 15, y: bottom)) }
                .stroke(row.kind == .ride ? Palette.pixelPrimary : Palette.pixelSecondary,
                        style: StrokeStyle(lineWidth: row.kind == .ride ? 4 : 3, dash: row.kind == .ride ? [] : [3, 3]))
        }
    }

    var iconColumn: some View {
        let node = !isLeg
        return PixelIcon(row.icon, size: 18)
            .padding(3)
            .background(RoundedRectangle(cornerRadius: node ? 4 : 0).fill(node ? Palette.lcd : Palette.paper))
            .overlay(node ? RoundedRectangle(cornerRadius: 4).strokeBorder(Palette.pixelPrimary, lineWidth: 2) : nil)
            .frame(width: 30)
            .padding(.top, 2)
    }

    var bodyColumn: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                if row.kind == .ride, let line = row.line { LineChip(line: line) }
                Text(row.title).font(.sys(isLeg ? 15 : 16, weight: isLeg ? .semibold : .bold))
            }
            if let sub = row.subtitle {
                HStack(spacing: 6) {
                    Text(sub).font(.sys(14)).foregroundStyle(Palette.pixelSecondary)
                    if row.chipInSubtitle, let line = row.line { LineChip(line: line) }
                }
            }
        }
        .foregroundStyle(Palette.pixelPrimary)
        .padding(row.kind == .transfer ? 8 : 0)
        .padding(.horizontal, row.kind == .transfer ? 0 : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(row.kind == .transfer ? RoundedRectangle(cornerRadius: 8).fill(Palette.lcdHighlight) : nil)
    }
}

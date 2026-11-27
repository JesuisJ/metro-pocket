import MetroPocketCore
import SwiftUI

/// Main window: top bar + screen + (narrow) bottom tabs. Layout follows the window width (DESIGN.md).
public struct MainView: View {
    @ObservedObject var model: AppModel
    var animated: Bool
    var onCompact: () -> Void

    public init(model: AppModel, animated: Bool = true, onCompact: @escaping () -> Void = {}) {
        self.model = model
        self.animated = animated
        self.onCompact = onCompact
    }

    public var body: some View {
        GeometryReader { geo in
            let layout = LayoutClass(width: geo.size.width)
            VStack(spacing: 0) {
                TopBar(model: model, layout: layout, onCompact: onCompact)
                ScrollView(.vertical) {
                    content(layout)
                        .padding(.horizontal, layout == .narrow ? 12 : 20)
                        .padding(.bottom, layout == .narrow ? 12 : 20)
                        .frame(maxWidth: .infinity)
                }
                if layout == .narrow { BottomTabs(model: model) }
            }
            .background(Palette.shell)
        }
    }

    @ViewBuilder func content(_ layout: LayoutClass) -> some View {
        let st = model.status, l = model.l
        switch model.screen {
        case .home:
            HomeView(status: st, l: l, origin: model.originLabel, layout: layout, animated: animated) { model.go(.route) }
        case .route:
            RouteView(status: st, l: l, origin: model.originLabel).frame(maxWidth: layout == .narrow ? .infinity : 820)
        case .settings:
            SettingsView(model: model).frame(maxWidth: layout == .narrow ? .infinity : 640)
        }
    }
}

struct HomeView: View {
    var status: HomeStatus
    var l: L10n
    var origin: String
    var layout: LayoutClass
    var animated: Bool
    var onSeeRoute: () -> Void

    var body: some View {
        switch layout {
        case .narrow:
            VStack(spacing: 10) {
                LCDDeviceView(status: status, l: l, style: .row, animated: animated)
                LastRideCard(status: status, l: l, origin: origin, onSeeRoute: onSeeRoute)
                NextDepartureCard(status: status, l: l, animated: animated)
            }
        case .regular:
            HStack(alignment: .top, spacing: 10) {
                LCDDeviceView(status: status, l: l, style: .column, animated: animated).frame(width: 340)
                VStack(spacing: 10) {
                    LastRideCard(status: status, l: l, origin: origin, onSeeRoute: onSeeRoute)
                    NextDepartureCard(status: status, l: l, animated: animated)
                }
            }
            .frame(maxWidth: 1180)
        case .wide:
            HStack(alignment: .top, spacing: 10) {
                LCDDeviceView(status: status, l: l, style: .column, animated: animated).frame(width: 400)
                VStack(spacing: 10) {
                    HStack(alignment: .top, spacing: 10) {
                        LastRideCard(status: status, l: l, origin: origin, fillHeight: true, onSeeRoute: onSeeRoute)
                        NextDepartureCard(status: status, l: l, animated: animated, fillHeight: true)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    RouteStripCard(status: status, l: l)
                }
            }
            .frame(maxWidth: 1180)
        }
    }
}

struct TopBar: View {
    @ObservedObject var model: AppModel
    var layout: LayoutClass
    var onCompact: () -> Void

    var body: some View {
        let l = model.l
        HStack(spacing: layout == .narrow ? 8 : 12) {
            Text("Métro Pocket").font(Fonts.pixel(20, weight: 700)).foregroundStyle(Palette.pixelPrimary).fixedSize()
            if layout != .narrow {
                HStack(spacing: 4) {
                    ForEach(AppScreen.allCases, id: \.self) { s in TopTab(screen: s, model: model) }
                }
                .padding(.leading, 12)
            }
            Spacer(minLength: 4)
            Text(model.demoNow.map(ServiceTime.hm) ?? "--:--")
                .font(Fonts.digit(11)).foregroundStyle(Palette.pixelPrimary).fixedSize()
                .accessibilityLabel("\(l.t("now")) \(model.demoNow.map(ServiceTime.hm) ?? "--:--")")
            if model.showsDemoBadge { DemoChip(l: l) }
            if layout == .narrow {
                IconButton(icon: "settings", label: l.t("openSettings")) { model.go(.settings) }
            } else {
                IconButton(icon: "mini", label: l.t("compact"), action: onCompact)
            }
        }
        .padding(.horizontal, layout == .narrow ? 12 : 20)
        .padding(.vertical, layout == .narrow ? 8 : 12)
    }
}

struct TopTab: View {
    var screen: AppScreen
    @ObservedObject var model: AppModel
    var body: some View {
        let on = model.screen == screen
        Button { model.go(screen) } label: {
            HStack(spacing: 8) {
                PixelIcon(screen.icon, size: 20, color: on ? Palette.pixelPrimary : Palette.pixelSecondary)
                    .background(on ? RoundedRectangle(cornerRadius: 4).fill(Palette.lcd).padding(-2) : nil)
                Text(model.l.t(screen.titleKey)).font(.sys(14, weight: on ? .bold : .regular))
            }
            .foregroundStyle(on ? Palette.pixelPrimary : Palette.pixelSecondary)
            .padding(.horizontal, 12)
            .frame(minHeight: 40)
            .background(on ? RoundedRectangle(cornerRadius: 10).fill(Palette.paper) : nil)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? [.isSelected] : [])
        .accessibilityIdentifier("toptab-\(screen.rawValue)")
    }
}

struct BottomTabs: View {
    @ObservedObject var model: AppModel
    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppScreen.allCases, id: \.self) { s in
                let on = model.screen == s
                Button { model.go(s) } label: {
                    VStack(spacing: 2) {
                        PixelIcon(s.icon, size: 20, color: on ? Palette.pixelPrimary : Palette.pixelSecondary)
                            .background(on ? RoundedRectangle(cornerRadius: 4).fill(Palette.lcd).padding(-4) : nil)
                        Text(model.l.t(s.titleKey)).font(.sys(12, weight: on ? .bold : .regular))
                    }
                    .foregroundStyle(on ? Palette.pixelPrimary : Palette.pixelSecondary)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isSelected] : [])
                .accessibilityIdentifier("tab-\(s.rawValue)")
            }
        }
        .background(Palette.paper)
        .overlay(alignment: .top) { Rectangle().fill(Palette.shellDark).frame(height: 2) }
    }
}

/// Compact mini window (~280 pt): Mochi, bubble, countdown, Leave by, next train, Expand.
public struct CompactView: View {
    @ObservedObject var model: AppModel
    var animated: Bool
    var onExpand: () -> Void

    public init(model: AppModel, animated: Bool = true, onExpand: @escaping () -> Void = {}) {
        self.model = model
        self.animated = animated
        self.onExpand = onExpand
    }

    public var body: some View {
        let l = model.l
        VStack(spacing: 10) {
            HStack {
                Text("Métro Pocket").font(Fonts.pixel(15, weight: 700)).foregroundStyle(Palette.pixelPrimary)
                Spacer()
                if model.showsDemoBadge { DemoChip(l: l) }
            }
            LCDDeviceView(status: model.status, l: l, style: .mini, animated: animated)
            Button(l.t("expand"), action: onExpand).buttonStyle(PrimaryButtonStyle())
        }
        .padding(10)
        .frame(width: 280)
        .background(Palette.shell)
    }
}

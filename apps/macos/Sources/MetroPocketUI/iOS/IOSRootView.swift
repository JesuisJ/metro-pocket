#if os(iOS)
import MetroPocketCore
import SwiftUI
import UIKit

/// iPhone layout of Concept D (the approved "mobile 390" design): top bar with gear, LCD in row style,
/// cards stacked, bottom tabs inside the Safe Area. No Compact Mode on iOS.
/// Shared components (LCD, cards, timeline, settings) come from this module; only the composition is iOS-specific.
public struct IOSRootView: View {
    @ObservedObject var model: AppModel
    var animated: Bool
    /// The tab bar is hidden while the keyboard is up (it would otherwise float above the keyboard).
    @State private var keyboardVisible = false

    public init(model: AppModel, animated: Bool = true) {
        self.model = model
        self.animated = animated
    }

    public var body: some View {
        VStack(spacing: 0) {
            IOSTopBar(model: model)
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    content
                        .padding(.horizontal, 12)
                        .padding(.bottom, 16)
                        .id("top")
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: model.screen) { proxy.scrollTo("top", anchor: .top) }
            }
        }
        .background(Palette.shell.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !keyboardVisible {
                BottomTabs(model: model)
                    .background(Palette.paper.ignoresSafeArea(edges: .bottom))
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardVisible = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardVisible = false }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .preferredColorScheme(.light)
    }

    @ViewBuilder var content: some View {
        let st = model.status, l = model.l
        switch model.screen {
        case .home:
            HomeView(status: st, l: l, origin: model.originLabel, layout: .narrow, animated: animated) { model.go(.route) }
        case .route:
            RouteView(status: st, l: l, origin: model.originLabel)
        case .settings:
            VStack(spacing: 10) {
                SettingsView(model: model)
                DemoToolsCard(model: model)
            }
        }
    }
}

/// Top bar: logo, DEMO clock, DEMO chip, settings gear (44×44).
struct IOSTopBar: View {
    @ObservedObject var model: AppModel
    var body: some View {
        let l = model.l
        HStack(spacing: 8) {
            Text("Métro Pocket").font(Fonts.pixel(20, weight: 700)).foregroundStyle(Palette.pixelPrimary)
                .lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            Text(model.demoNow.map(ServiceTime.hm) ?? "--:--")
                .font(Fonts.digit(11)).foregroundStyle(Palette.pixelPrimary).fixedSize()
                .accessibilityLabel("\(l.t("now")) \(model.demoNow.map(ServiceTime.hm) ?? "--:--")")
            if model.showsDemoBadge { DemoChip(l: l) }
            IconButton(icon: "settings", label: l.t("openSettings")) { model.go(.settings) }
                .accessibilityIdentifier("gear")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

/// iOS replacement for the macOS "Démo" menu: the 10 DEMO scenarios + clock controls, clearly labelled DEMO.
struct DemoToolsCard: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let l = model.l
        Card {
            HStack(spacing: 8) {
                CardTitle(text: l.t("demoTools"))
                Spacer()
                DemoChip(l: l)
            }
            SmallNote(text: l.t("demoToolsHint"), size: 13).padding(.bottom, 10)
            group(l.t("demoStates"), DemoScenario.mochiStates)
            group(l.t("demoSituations"), DemoScenario.situations).padding(.top, 10)
            SmallNote(text: model.clock.isPaused ? l.t("demoClockPaused") : l.t("demoClockRunning"), size: 13)
                .padding(.top, 12).padding(.bottom, 6)
                .accessibilityIdentifier("demo-clock-status")
            HStack(spacing: 8) {
                Button(model.clock.isPaused ? l.t("menuResume") : l.t("menuPause")) { model.togglePause() }
                    .buttonStyle(GhostButtonStyle())
                    .accessibilityIdentifier("demo-pause")
                Button(l.t("menuRestart")) { model.restartScenarioTime() }
                    .buttonStyle(GhostButtonStyle())
                    .accessibilityIdentifier("demo-restart")
            }
        }
    }

    func group(_ title: String, _ items: [DemoScenario]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.sys(14, weight: .bold)).foregroundStyle(Palette.pixelPrimary)
            ForEach(items) { sc in
                let on = model.scenario == sc
                Button { model.load(sc) } label: {
                    HStack(spacing: 8) {
                        Text(on ? "●" : "○").font(.sys(14, weight: .bold)).accessibilityHidden(true)
                        Text(model.l.t("sc_" + sc.id)).font(.sys(15, weight: on ? .bold : .regular))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Palette.pixelPrimary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(RoundedRectangle(cornerRadius: 10).fill(on ? Palette.lcd : Palette.paper))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(on ? Palette.pixelPrimary : Palette.shellDark, lineWidth: 2))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isSelected] : [])
                .accessibilityIdentifier("scenario-\(sc.id)")
            }
        }
    }
}
#endif

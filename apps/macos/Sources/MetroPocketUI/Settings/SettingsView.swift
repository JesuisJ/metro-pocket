import MetroPocketCore
import SwiftUI

struct RetroSwitch: View {
    @Binding var isOn: Bool
    var label: String
    var body: some View {
        Button { isOn.toggle() } label: {
            RoundedRectangle(cornerRadius: 15, style: .circular).fill(isOn ? Palette.lcd : Palette.shellDark)
                .overlay(RoundedRectangle(cornerRadius: 15, style: .circular).strokeBorder(Palette.pixelPrimary, lineWidth: 2))
                .overlay(alignment: .leading) {
                    Circle().fill(Palette.pixelPrimary).frame(width: 20, height: 20).offset(x: isOn ? 27 : 5)
                }
                .frame(width: 52, height: 30)
                .frame(width: 56, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "1" : "0")
        .accessibilityAddTraits(.isToggle)
        .accessibilityIdentifier("settings-location")
    }
}

struct RetroTextField: View {
    var placeholder: String
    @Binding var text: String
    var id: String = ""
    var body: some View {
        TextField(placeholder, text: $text)
            .accessibilityIdentifier(id)
            .submitLabel(.done)
            .textFieldStyle(.plain)
            .font(.sys(15))
            .foregroundStyle(Palette.pixelPrimary)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(RoundedRectangle(cornerRadius: 10).fill(Palette.field))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.shellDark, lineWidth: 2))
    }
}

struct LanguageSegment: View {
    var selected: AppLanguage
    var onSelect: (AppLanguage) -> Void
    var body: some View {
        HStack(spacing: 0) {
            ForEach([(AppLanguage.fr, "Français"), (.en, "English")], id: \.0) { lang, name in
                Button { onSelect(lang) } label: {
                    Text(name)
                        .font(.sys(14, weight: .bold))
                        .foregroundStyle(selected == lang ? Palette.lcd : Palette.pixelPrimary)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(selected == lang ? Palette.pixelPrimary : Color.clear)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected == lang ? [.isSelected] : [])
                .accessibilityIdentifier("lang-\(lang.rawValue)")
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.pixelPrimary, lineWidth: 2))
        .fixedSize()
    }
}

struct SettingsView: View {
    @ObservedObject var model: AppModel

    var l: L10n { model.l }

    func label(_ s: String) -> some View {
        Text(s).font(.sys(14, weight: .bold)).foregroundStyle(Palette.pixelPrimary).padding(.bottom, 6)
    }

    var addressField: some View {
        RetroTextField(placeholder: l.t("homePlaceholder"), text: $model.draft.homeAddress, id: "settings-address")
    }

    /// Address search is not connected (no geocoding API in DEMO). The control stays disabled, like the
    /// prototype, but it must read as unavailable: dashed muted outline and an explicit label, plus the
    /// instruction to type the address and save (manual entry + save work).
    var searchButton: some View {
        Button(l.t("searchUnavailable")) {}.buttonStyle(UnavailableButtonStyle()).disabled(true)
            .help(l.t("searchHow"))
            .accessibilityHint(l.t("searchHow"))
            .accessibilityIdentifier("settings-search")
    }

    var body: some View {
        Card {
            CardTitle(text: l.t("setTitle"))
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 0) {
                    label(l.t("homeAddr"))
                    // Like the prototype (flex-wrap, input ≥ 240): the button goes below the field on narrow screens.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) {
                            addressField.frame(minWidth: 240)
                            searchButton
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            addressField
                            searchButton
                        }
                    }
                    Text(l.t("searchHow"))
                        .font(.sys(13, weight: .semibold)).foregroundStyle(Palette.pixelPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)
                        .accessibilityIdentifier("settings-search-note")
                    SmallNote(text: l.t("addrLocal"), size: 13).padding(.top, 2)
                }
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(l.t("useLoc")).font(.sys(14, weight: .bold)).foregroundStyle(Palette.pixelPrimary)
                        Spacer()
                        RetroSwitch(isOn: $model.draft.useLocation, label: l.t("useLoc"))
                    }
                    SmallNote(text: l.t("locNote"), size: 13)
                }
                if !model.draft.useLocation {
                    VStack(alignment: .leading, spacing: 0) {
                        label(l.t("manual"))
                        RetroTextField(placeholder: l.t("manualPlaceholder"), text: $model.draft.manualStation, id: "settings-manual")
                        SmallNote(text: l.t("manualHint"), size: 13).padding(.top, 6)
                    }
                }
                VStack(alignment: .leading, spacing: 0) {
                    label(l.t("language"))
                    LanguageSegment(selected: model.settings.language) { model.setLanguage($0) }
                }
                VStack(alignment: .leading, spacing: 6) {
                    label(l.t("dataSrc")).padding(.bottom, -6)
                    HStack(spacing: 8) {
                        if model.showsDemoBadge { DemoChip(l: l) }
                        Text(l.t("dataDemo")).font(.sys(15, weight: .semibold)).foregroundStyle(Palette.pixelPrimary)
                    }
                    SmallNote(text: l.t("prim"), size: 13)
                }
                Button(l.t("save")) { model.saveSettings() }.buttonStyle(PrimaryButtonStyle())
                    .keyboardShortcut("s", modifiers: .command)
                    .accessibilityIdentifier("settings-save")
                Text(model.hasUnsavedChanges ? l.t("unsaved") : (model.toast ?? " "))
                    .font(.sys(14)).foregroundStyle(Palette.pixelPrimary)
                    .accessibilityAddTraits(.updatesFrequently)
                    .accessibilityIdentifier("settings-status")
            }
        }
    }
}

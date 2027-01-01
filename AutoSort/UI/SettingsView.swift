import SwiftUI
import AutoSortCore

struct SettingsView: View {
    @Bindable var model: AppModel
    @State private var selection: SettingsTab = .rules

    enum SettingsTab: String, CaseIterable, Identifiable {
        case rules
        case activity
        case general

        var id: String { rawValue }
        var title: String {
            switch self {
            case .rules: return "Rules"
            case .activity: return "Activity"
            case .general: return "General"
            }
        }
        var symbol: String {
            switch self {
            case .rules: return "list.bullet"
            case .activity: return "clock"
            case .general: return "gearshape"
            }
        }
    }

    var body: some View {
        TabView(selection: $selection) {
            RulesView(model: model)
                .tabItem { Label(SettingsTab.rules.title, systemImage: SettingsTab.rules.symbol) }
                .tag(SettingsTab.rules)

            ActivityView(model: model)
                .tabItem { Label(SettingsTab.activity.title, systemImage: SettingsTab.activity.symbol) }
                .tag(SettingsTab.activity)

            GeneralSettingsView(model: model)
                .tabItem { Label(SettingsTab.general.title, systemImage: SettingsTab.general.symbol) }
                .tag(SettingsTab.general)
        }
        .frame(width: Layout.settingsWidth, height: Layout.settingsHeight)
        .presentedErrorAlert(model)
        .task { await model.refreshActivity() }
    }
}

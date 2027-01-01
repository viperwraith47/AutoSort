import SwiftUI
import AutoSortCore

struct SettingsView: View {
    @Bindable var model: AppModel
    @State private var selection: SettingsTab = .rules

    enum SettingsTab: String, CaseIterable, Identifiable {
        case rules
        case activity
        case general
        case credits

        var id: String { rawValue }
        var title: String {
            switch self {
            case .rules: return "Rules"
            case .activity: return "Activity"
            case .general: return "General"
            case .credits: return "Credits"
            }
        }
        var symbol: String {
            switch self {
            case .rules: return "list.bullet"
            case .activity: return "clock"
            case .general: return "gearshape"
            case .credits: return "heart"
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

            CreditsView()
                .tabItem { Label(SettingsTab.credits.title, systemImage: SettingsTab.credits.symbol) }
                .tag(SettingsTab.credits)
        }
        .frame(width: Layout.settingsWidth, height: Layout.settingsHeight)
        .presentedErrorAlert(model)
        .task { await model.refreshActivity() }
    }
}

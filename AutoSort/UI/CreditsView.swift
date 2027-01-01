import AppKit
import SwiftUI
import AutoSortCore

/// Who made AutoSort. Kept separate from General so the privacy and behaviour
/// settings stay focused on how the app works.
struct CreditsView: View {
    private let profileURL = URL(string: "https://github.com/viperwraith47")!

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
    }

    var body: some View {
        Form {
            headerSection
            peopleSection
            licenseSection
        }
        .formStyle(.grouped)
    }

    private var headerSection: some View {
        Section {
            VStack(spacing: Layout.tight) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .frame(width: 72, height: 72)
                    .accessibilityHidden(true)
                Text("AutoSort")
                    .font(.system(size: 20, weight: .semibold))
                Text("Version \(version)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Layout.tight)
        }
    }

    private var peopleSection: some View {
        Section {
            LabelledRow(label: "Author") {
                VStack(alignment: .leading, spacing: Layout.unit / 2) {
                    Link("Tanush Kulkarni", destination: profileURL)
                        .accessibilityLabel("Tanush Kulkarni on GitHub, profile \(profileURL.absoluteString)")
                    Link("@viperwraith47", destination: profileURL)
                        .font(.system(size: 11))
                        .accessibilityLabel("GitHub profile, viperwraith47")
                }
            }
            LabelledRow(label: "Codex") {
                VStack(alignment: .leading, spacing: Layout.unit / 2) {
                    Text("OpenAI's coding agent")
                    Text("Built in collaboration with the author, who directed the design and verified every change.")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } header: {
            SectionHeading(title: "Credits")
        } footer: {
            Text("Opening a GitHub link leaves AutoSort and uses your browser. The app itself never makes a network connection.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var licenseSection: some View {
        Section {
            LabelledRow(label: "License") {
                Text("MIT")
            }
            LabelledRow(label: "Source") {
                Link("github.com/viperwraith47/AutoSort", destination: URL(string: "https://github.com/viperwraith47/AutoSort")!)
            }
        } header: {
            SectionHeading(title: "Open source")
        } footer: {
            Text("The source is published so the privacy and filesystem behaviour can be checked, not taken on trust.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

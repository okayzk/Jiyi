// Modified by Targo contributors.
import AppKit
import SwiftUI

struct SettingsAboutPage: View {
    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: Branding.icon)
                .resizable()
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)

            Text(Branding.appName)
                .font(.title2.weight(.semibold))
                .padding(.top, 8)
            Text(Branding.versionDisplay)
                .foregroundStyle(.secondary)
                .padding(.top, 4)

            Text(Branding.tagline)
                .padding(.top, 16)
            if let url = Branding.repositoryURL {
                Link(L.pick("View on GitHub", "在 GitHub 查看"), destination: url)
                    .accessibilityIdentifier("settings.about.source")
                    .padding(.top, 12)
            }
            if let email = Branding.contactEmail, let url = URL(string: "mailto:\(email)") {
                Link(email, destination: url)
                    .accessibilityIdentifier("settings.about.email")
                    .padding(.top, 12)
            }

            Text(L.pick("\(Branding.englishName) contributions: MIT · Based on atst by itaober (Apache 2.0)",
                        "\(Branding.chineseName)原创及修改：MIT · 基于 itaober 的 atst（Apache 2.0）"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 20)
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, 28)
        .frame(width: SettingsStyle.paneWidth)
    }
}

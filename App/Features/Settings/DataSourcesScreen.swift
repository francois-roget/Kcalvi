import Domain
import Reference
import SwiftUI

/// Settings > "Sources de données": credit, edition and licence of the embedded Ciqual table.
/// The Licence Ouverte v2.0 requires the source name and the date of the last update.
struct DataSourcesScreen: View {
    @Environment(AppEnvironment.self) private var env
    @State private var edition: ReferenceEdition?
    @State private var failed = false

    private let licenceURL = URL(string: "https://www.etalab.gouv.fr/licence-ouverte-open-licence/")

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: KSpace.blockGap) {
                section("sources.ciqual.title") {
                    KCard(tone: .light) {
                        VStack(alignment: .leading, spacing: 10) {
                            if let edition {
                                Text("sources.ciqual.credit \(edition.edition) \(Text(Self.date(edition.date)))")
                                    .font(KFont.body).foregroundStyle(KColor.textPrimary)
                                Text("sources.ciqual.count \(edition.foodCount)")
                                    .font(KFont.caption).foregroundStyle(KColor.textSecondary)
                            } else if failed {
                                Text("sources.unavailable")
                                    .font(KFont.caption).foregroundStyle(KColor.terracotta600)
                            }
                            Text("sources.ciqual.adapted")
                                .font(KFont.caption).foregroundStyle(KColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                section("sources.licence.title") {
                    KCard(tone: .light) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("sources.licence.text")
                                .font(KFont.body).foregroundStyle(KColor.textPrimary)
                            if let licenceURL {
                                Link("sources.licence.link", destination: licenceURL).font(KFont.body)
                            }
                            Text("sources.disclaimer")
                                .font(KFont.caption).foregroundStyle(KColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, KSpace.screenH)
            .padding(.vertical, 16)
        }
        .background(KColor.sand100.ignoresSafeArea())
        .navigationTitle("sources.title")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            do throws(DomainError) { edition = try await env.reference.edition() } catch { failed = true }
        }
    }

    /// "2025-11-03" as a long French date; falls back to the raw text if it does not parse.
    private static func date(_ iso: String) -> String {
        guard let date = try? Date(iso, strategy: .iso8601.year().month().day()) else { return iso }
        return date.formatted(.dateTime.day().month(.wide).year())
    }

    private func section(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(KFont.overline).textCase(.uppercase).tracking(1.2).foregroundStyle(KColor.textSecondary)
            content()
        }
    }
}

#Preview {
    NavigationStack { DataSourcesScreen() }
        .environment(AppEnvironment.preview())
}

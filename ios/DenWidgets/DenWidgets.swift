import WidgetKit
import SwiftUI

struct CareEntry: TimelineEntry { let date: Date }
struct CareProvider: TimelineProvider {
    func placeholder(in context: Context) -> CareEntry { CareEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (CareEntry) -> Void) { completion(CareEntry(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<CareEntry>) -> Void) { completion(Timeline(entries: [CareEntry(date: .now)], policy: .never)) }
}
struct QuickCareWidget: Widget {
    let kind = "QuickCare"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CareProvider()) { _ in QuickCareWidgetView().containerBackground(.fill.tertiary, for: .widget) }
            .configurationDisplayName("A little care").description("Open directly into a meal, litter update, or voice note.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}
struct QuickCareWidgetView: View {
    @Environment(\.widgetFamily) var family
    var body: some View {
        if family == .accessoryCircular { Link(destination: URL(string: "dencare://capture")!) { Image(systemName: "mic.fill").font(.title2) } }
        else if family == .accessoryRectangular { Link(destination: URL(string: "dencare://capture")!) { VStack(alignment: .leading) { Text("den").font(.headline); Label("Tell us what happened", systemImage: "waveform").font(.caption) } } }
        else {
            VStack(alignment: .leading, spacing: 14) {
                Text("A little care.").font(.system(.title3, design: .rounded, weight: .bold))
                HStack(spacing: 12) {
                    action("Food", "fork.knife", "food")
                    action("Litter", "sparkles", "litter")
                    if family == .systemMedium { action("Capture", "mic.fill", "capture") }
                }
                if family == .systemSmall { Link("Tell den what happened", destination: URL(string: "dencare://capture")!).font(.caption) }
            }.tint(Color(red: 0.25, green: 0.37, blue: 0.30))
        }
    }
    private func action(_ name: String, _ symbol: String, _ route: String) -> some View {
        Link(destination: URL(string: "dencare://\(route)")!) { VStack(spacing: 6) { Image(systemName: symbol).font(.title3); Text(name).font(.caption) }.frame(maxWidth: .infinity).padding(.vertical, 9).background(.quaternary, in: RoundedRectangle(cornerRadius: 17)) }
    }
}
@main struct DenWidgetBundle: WidgetBundle { var body: some Widget { QuickCareWidget() } }

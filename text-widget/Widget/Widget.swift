import WidgetKit
import SwiftUI
import AppIntents
import os

struct Entry: TimelineEntry {
    let date: Date
    let text: String
    let font: FontChoice
}

struct Provider: AppIntentTimelineProvider {
    func texts(_ config: TextConfig) -> [String] {
        let typed = (config.texts ?? []).filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return typed.isEmpty ? ["Your words here"] : typed
    }

    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, text: "Your words here", font: .baskerville)
    }

    func snapshot(for config: TextConfig, in context: Context) async -> Entry {
        Entry(date: .now, text: texts(config)[0], font: config.font)
    }

    func timeline(for config: TextConfig, in context: Context) async -> Timeline<Entry> {
        Logger(subsystem: "local.textwidget", category: "debug").notice("font=\(config.font.rawValue, privacy: .public) rotation=\(config.rotation.rawValue, privacy: .public) family=\(context.family.description, privacy: .public)")
        let all = texts(config)
        let step = Double(config.rotation.minutes * 60)
        // Count slots from the clock so reloading does not restart the cycle
        let offset = Double(TimeZone.current.secondsFromGMT())
        let slot = Int((Date.now.timeIntervalSince1970 + offset) / step)
        let entries = (0..<48).map { i in
            Entry(date: Date(timeIntervalSince1970: Double(slot + i) * step - offset),
                  text: all[(slot + i) % all.count], font: config.font)
        }
        return Timeline(entries: entries, policy: .atEnd)
    }
}

struct TextView: View {
    @Environment(\.widgetFamily) var family
    let entry: Entry

    var body: some View {
        Text(entry.text)
            .font(entry.font.font(family == .systemSmall ? 22 : family == .systemMedium ? 26 : 34))
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .containerBackground(.background, for: .widget)
    }
}

@main
struct TextWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "Text", intent: TextConfig.self, provider: Provider()) {
            TextView(entry: $0)
        }
        .configurationDisplayName("Text")
        .description("Your own words, in a nice font.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

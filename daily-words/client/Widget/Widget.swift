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
    // Server words first; typed texts when there is no server or nothing on it.
    func texts(_ config: TextConfig, cached: Bool = false) async -> [String] {
        if Server.url != nil {
            var words = cached ? Server.saved.map(\.text) : []
            if words.isEmpty { words = (try? await Server.call().map(\.text)) ?? Server.saved.map(\.text) }
            if !words.isEmpty { return words }
        }
        let typed = (config.texts ?? []).filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return typed.isEmpty ? ["Your words here"] : typed
    }

    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, text: "Your words here", font: .baskerville)
    }

    func snapshot(for config: TextConfig, in context: Context) async -> Entry {
        Entry(date: .now, text: await texts(config)[0], font: config.font)
    }

    func timeline(for config: TextConfig, in context: Context) async -> Timeline<Entry> {
        Logger(subsystem: "local.textwidget", category: "debug").notice("font=\(config.font.rawValue, privacy: .public) rotation=\(config.rotation.rawValue, privacy: .public) family=\(context.family.description, privacy: .public)")
        // After a tap on the arrow, skip the server so the next text shows at once.
        let tapped = UserDefaults.standard.bool(forKey: "tapped")
        UserDefaults.standard.removeObject(forKey: "tapped")
        let all = await texts(config, cached: tapped)
        let step = Double(config.rotation.minutes * 60)
        // Count slots from the clock so reloading does not restart the cycle
        let offset = Double(TimeZone.current.secondsFromGMT())
        let slot = Int((Date.now.timeIntervalSince1970 + offset) / step)
        let skip = UserDefaults.standard.integer(forKey: "skip")
        let entries = (0..<max(48, 1440 / config.rotation.minutes + 1)).map { i in
            Entry(date: Date(timeIntervalSince1970: Double(slot + i) * step - offset),
                  text: all[(slot + i + skip) % all.count], font: config.font)
        }
        // Ask the server again a day after the last answer. Login, opening the app and the refresh button ask sooner.
        let fetched = tapped ? UserDefaults.standard.object(forKey: "fetched") as? Date ?? .now : .now
        return Timeline(entries: entries, policy: Server.url == nil ? .atEnd : .after(fetched + 86400))
    }
}

// Tapping the button makes macOS reload the widget, which asks the server again.
struct Refresh: AppIntent {
    static var title: LocalizedStringResource = "Refresh"
    func perform() async throws -> some IntentResult { .result() }
}

// Moves the cycle one text ahead; the reload that follows a tap shows it.
struct Next: AppIntent {
    static var title: LocalizedStringResource = "Next"
    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(UserDefaults.standard.integer(forKey: "skip") + 1, forKey: "skip")
        UserDefaults.standard.set(true, forKey: "tapped")
        return .result()
    }
}

struct TextView: View {
    @Environment(\.widgetFamily) var family
    let entry: Entry

    var body: some View {
        Text(entry.text)
            .invalidatableContent() // shows the system's loading effect while a tap is handled
            .font(entry.font.font(family == .systemSmall ? 22 : family == .systemMedium ? 26 : 34))
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .bottomTrailing) {
                HStack(spacing: 10) {
                    if Server.url != nil {
                        Button(intent: Refresh()) { Image(systemName: "arrow.clockwise") }
                    }
                    Button(intent: Next()) { Image(systemName: "arrow.right") }
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .offset(y: 8)
            }
            .containerBackground(.background, for: .widget)
    }
}

@main
struct TextWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "Text", intent: TextConfig.self, provider: Provider()) {
            TextView(entry: $0)
        }
        .configurationDisplayName("Daily Words")
        .description("Your own words, in a nice font.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

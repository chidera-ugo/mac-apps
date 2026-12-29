import SwiftUI
import WidgetKit
import AppIntents

// Plain text values: enum settings were not decoded on this Mac and fell back to the default.
enum FontChoice: String, CaseIterable {
    case newYork = "New York", snell = "Snell Script", baskerville = "Baskerville", rounded = "Rounded"

    func font(_ size: CGFloat) -> Font {
        switch self {
        case .newYork: return .system(size: size, weight: .medium, design: .serif)
        case .snell: return .custom("SnellRoundhand-Bold", size: size * 1.2)
        case .baskerville: return .custom("Baskerville-Italic", size: size * 1.1)
        case .rounded: return .system(size: size, weight: .semibold, design: .rounded)
        }
    }
}

enum Rotation: String, CaseIterable {
    case quarterHour = "15 minutes", hour = "Hour", day = "Day"

    var minutes: Int {
        switch self {
        case .quarterHour: return 15
        case .hour: return 60
        case .day: return 1440
        }
    }
}

struct FontOptions: DynamicOptionsProvider {
    func results() async throws -> [String] { FontChoice.allCases.map(\.rawValue) }
    func defaultResult() async -> String? { FontChoice.baskerville.rawValue }
}

struct RotationOptions: DynamicOptionsProvider {
    func results() async throws -> [String] { Rotation.allCases.map(\.rawValue) }
    func defaultResult() async -> String? { Rotation.hour.rawValue }
}

struct TextConfig: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Text"
    static var description = IntentDescription("Show your own words.")

    @Parameter(title: "Texts") var texts: [String]?
    @Parameter(title: "Font", optionsProvider: FontOptions()) var fontName: String?
    @Parameter(title: "Change Every", optionsProvider: RotationOptions()) var every: String?

    var font: FontChoice { fontName.flatMap(FontChoice.init) ?? .baskerville }
    var rotation: Rotation { every.flatMap(Rotation.init) ?? .hour }
}


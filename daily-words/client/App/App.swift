import SwiftUI
import WidgetKit

@main
struct DailyWordsApp: App {
    var body: some Scene {
        Window("Daily Words", id: "main") { Words() }
            .windowResizability(.contentSize)
    }
}

struct Words: View {
    @State private var words = Server.saved.map { Word(text: $0) }
    @State private var draft = ""
    @State private var editing: String?
    @State private var changed = ""
    @State private var problem = ""
    @State private var refreshing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if Server.url == nil {
                Text("No server set. Add WORDS_URL and WORDS_KEY to ~/.config/mac-apps/words.env, then run install.sh.\n\nUntil then, right-click the widget and choose Edit to type your words.")
            } else {
                editor($draft)
                HStack {
                    Text("⌘↩ to add").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button(action: refresh) {
                        // The angle comes from the clock, so it stops as soon as refreshing does.
                        // A repeatForever animation can carry on after it should have ended.
                        TimelineView(.animation(paused: !refreshing)) { context in
                            let turn = context.date.timeIntervalSinceReferenceDate / 0.8
                            // Symmetrical and square, so it turns about its own centre
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .frame(width: 16, height: 16)
                                .rotationEffect(.degrees(refreshing ? turn.truncatingRemainder(dividingBy: 1) * 360 : 0))
                        }
                    }
                        .accessibilityLabel("Refresh")
                        .disabled(refreshing)
                        .help("Refresh")
                        .buttonStyle(Pill())
                    Button("Add", systemImage: "plus", action: add)
                        .keyboardShortcut(.return, modifiers: .command)
                        .labelStyle(.iconOnly)
                        .help("Add")
                        .buttonStyle(Pill(color: .indigo, solid: true))
                        .disabled(editing != nil || clean(draft).isEmpty)
                }
                // Not a List, which insets its rows from the edges of the input above.
                ScrollView {
                VStack(spacing: 0) {
                        ForEach(words, id: \.text) { word in
                            Group {
                                if editing == word.text {
                                    VStack(alignment: .trailing) {
                                        editor($changed)
                                        HStack {
                                            Button("Cancel", systemImage: "xmark") { editing = nil }
                                            .keyboardShortcut(.cancelAction)
                                            .labelStyle(.iconOnly)
                                            .help("Cancel")
                                            .buttonStyle(Pill())
                                            Button("Save", systemImage: "checkmark") { save(word.text) }
                                                .keyboardShortcut(.return, modifiers: .command)
                                                .labelStyle(.iconOnly)
                                                .help("Save")
                                                .buttonStyle(Pill(color: .indigo, solid: true))
                                            .disabled(clean(changed).isEmpty)
                                        }
                                    }
                                } else {
                                    HStack(alignment: .top) {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(word.text)
                                            if let note = word.note {
                                                Text(note).font(.caption).foregroundStyle(.secondary)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        Button("Edit", systemImage: "pencil") { changed = word.text; editing = word.text }
                                        .labelStyle(.iconOnly)
                                        .help("Edit")
                                        .buttonStyle(Pill())
                                        Button("Remove", systemImage: "trash") { send("DELETE", word.text) }
                                        .labelStyle(.iconOnly)
                                        .help("Remove")
                                        .buttonStyle(Pill(color: .red))
                                    }
                                }
                            }
                            .padding(.vertical, 8)
                            Divider()
                        }
                }
                }
                if !problem.isEmpty { Text(problem).foregroundStyle(.red) }
            }
        }
        .tint(.indigo)
        .padding(20)
        .frame(width: 500, height: Server.url == nil ? 180 : 480)
        .task {
            // Every launch refreshes the widget. At login the app then quits again.
            WidgetCenter.shared.reloadAllTimelines()
            if CommandLine.arguments.contains("--background") {
                try? await Task.sleep(for: .seconds(5))
                NSApp.terminate(nil)
            } else if Server.url != nil {
                send("GET", nil)
            }
        }
    }

    func editor(_ text: Binding<String>) -> some View {
        TextEditor(text: text)
            .font(.body)
            .frame(height: 80)
            .scrollContentBackground(.hidden)
            .padding(8)
            .background(.background, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator))
    }

    func clean(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    func refresh() {
        refreshing = true
        Task {
            async let turn: Void? = try? Task.sleep(for: .seconds(0.8)) // at least one full turn
            do {
                words = try await Server.call()
                problem = ""
                WidgetCenter.shared.reloadAllTimelines()
            } catch {
                problem = "Could not reach the server."
            }
            _ = await turn
            refreshing = false
        }
    }

    func add() {
        send("POST", clean(draft)) { draft = "" }
    }

    func save(_ old: String) {
        let new = clean(changed)
        if new == old { editing = nil; return }
        send("PUT", new, old: old) { editing = nil }
    }

    func send(_ method: String, _ text: String?, old: String? = nil, then: @escaping () -> Void = {}) {
        Task {
            do {
                words = try await Server.call(method, text: text, old: old)
                problem = ""
                WidgetCenter.shared.reloadAllTimelines()
                then()
            } catch {
                problem = "That did not save. Check your connection, and keep a text under 1000 bytes."
            }
        }
    }
}

// A button that darkens under the pointer.
struct Pill: ButtonStyle {
    var color: Color = .primary
    var solid = false

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, color: color, solid: solid)
    }

    struct Face: View {
        let configuration: Configuration
        let color: Color
        let solid: Bool
        @State private var over = false
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            let active = enabled && (over || configuration.isPressed)
            configuration.label
                .foregroundStyle(solid ? .white : color)
                .frame(width: 32, height: 24) // the icons differ in height
                .background(color.opacity(solid ? (active ? 0.8 : 1) : (active ? 0.22 : 0.1)),
                            in: RoundedRectangle(cornerRadius: 6))
                .opacity(enabled ? 1 : 0.4)
                .onHover { over = $0 }
        }
    }
}

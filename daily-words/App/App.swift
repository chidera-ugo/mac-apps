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
    @State private var words = Server.saved
    @State private var draft = ""
    @State private var editing: String?
    @State private var changed = ""
    @State private var problem = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if Server.url == nil {
                Text("No server set. Add WORDS_URL and WORDS_KEY to ~/.config/mac-apps/words.env, then run install.sh.\n\nUntil then, right-click the widget and choose Edit to type your words.")
            } else {
                editor($draft)
                HStack {
                    Text("⌘↩ to add").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Refresh") { send("GET", nil) }
                    Button("Add", action: add)
                        .keyboardShortcut(.return, modifiers: .command)
                        .buttonStyle(.borderedProminent)
                        .disabled(editing != nil || clean(draft).isEmpty)
                }
                List(words, id: \.self) { word in
                    Group {
                        if editing == word {
                            VStack(alignment: .trailing) {
                                editor($changed)
                                HStack {
                                    Button("Cancel") { editing = nil }.keyboardShortcut(.cancelAction)
                                    Button("Save") { save(word) }
                                        .keyboardShortcut(.return, modifiers: .command)
                                        .disabled(clean(changed).isEmpty)
                                }
                            }
                        } else {
                            HStack(alignment: .top) {
                                Text(word).frame(maxWidth: .infinity, alignment: .leading)
                                Button("Edit") { changed = word; editing = word }
                                Button { send("DELETE", word) } label: {
                                Text("Remove")
                                    .foregroundStyle(.red)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 3)
                                    .background(.red.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
                            }
                            .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 8)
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
            .padding(4)
            .background(.background)
            .border(.separator)
    }

    func clean(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    func add() {
        send("POST", clean(draft)) { draft = "" }
    }

    // The server has no update, so add the new text first and only then remove the old one.
    func save(_ old: String) {
        let new = clean(changed)
        if new == old { editing = nil; return }
        send("POST", new) {
            editing = nil
            send("DELETE", old)
        }
    }

    func send(_ method: String, _ text: String?, then: @escaping () -> Void = {}) {
        Task {
            do {
                words = try await Server.call(method, text: text)
                problem = ""
                WidgetCenter.shared.reloadAllTimelines()
                then()
            } catch {
                problem = "That did not save. Check your connection, and keep a text under 1000 bytes."
            }
        }
    }
}

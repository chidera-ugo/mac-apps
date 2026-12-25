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
    @State private var problem = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if Server.url == nil {
                Text("No server set. Add WORDS_URL and WORDS_KEY to ~/.config/mac-apps/words.env, then run install.sh.\n\nUntil then, right-click the widget and choose Edit to type your words.")
            } else {
                HStack {
                    TextField("New words", text: $draft).onSubmit(add)
                    Button("Add", action: add)
                    Button("Refresh") { send("GET", nil) }
                }
                List(words, id: \.self) { word in
                    HStack {
                        Text(word)
                        Spacer()
                        Button("Remove") { send("DELETE", word) }
                    }
                }
                if !problem.isEmpty { Text(problem).foregroundStyle(.red) }
            }
        }
        .padding(20)
        .frame(width: 440, height: Server.url == nil ? 180 : 360)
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

    func add() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty { send("POST", text) }
    }

    func send(_ method: String, _ text: String?) {
        Task {
            do {
                words = try await Server.call(method, text: text)
                problem = ""
                if method == "POST" { draft = "" }
                WidgetCenter.shared.reloadAllTimelines()
            } catch {
                problem = "Could not reach the server. Check the address and key."
            }
        }
    }
}

import SwiftUI

@main
struct TextWidgetApp: App {
    var body: some Scene {
        Window("Text Widget", id: "main") {
            VStack(spacing: 12) {
                Text("Add your widget").font(.system(.title, design: .serif))
                Text("Right-click the desktop, choose Edit Widgets, and search for Text.\nThen right-click the widget and choose Edit “Text” to type your words.")
                    .multilineTextAlignment(.center)
            }
            .padding(32)
        }
        .windowResizability(.contentSize)
    }
}

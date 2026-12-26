import SwiftUI

@main
struct DALXApp: App {
    @AppStorage("showEdgeRulers") private var showEdgeRulers = false
    var body: some Scene {
        WindowGroup("DALX · Synthetic viewer") {
            ViewerView().preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 820)
        .commands {
            CommandGroup(after: .toolbar) {
                Toggle("Ruler View", isOn: $showEdgeRulers).keyboardShortcut("r")
            }
        }
    }
}

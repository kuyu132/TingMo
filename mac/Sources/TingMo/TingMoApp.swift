import SwiftUI

@main
struct TingMoApp: App {
  @State private var store = BookStore()

  var body: some Scene {
    WindowGroup {
      ContentView()
        .environment(store)
    }
    .defaultSize(width: 1180, height: 760)
    .commands {
      CommandGroup(replacing: .newItem) {}
    }
  }
}

import SwiftUI

@main
struct TingMoApp: App {
  @State private var store = BookStore()

  var body: some Scene {
    WindowGroup {
      ContentView()
        .environment(store)
    }
    .defaultSize(width: 960, height: 720)
    .commands {
      CommandGroup(replacing: .newItem) {}
    }
  }
}

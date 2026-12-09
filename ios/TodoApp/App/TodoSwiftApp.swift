import SwiftUI

@main
struct TodoSwiftApp: App {
    @State private var app = AppModel.live()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
        }
    }
}

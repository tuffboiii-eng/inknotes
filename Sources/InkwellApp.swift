import SwiftUI

@main
struct InkwellApp: App {
    var body: some Scene {
        WindowGroup {
            // Placeholder root view — proves the toolchain (XcodeGen -> xcodebuild ->
            // simulator boot/install/launch) end to end before the real UI lands.
            Text("Inkwell")
                .font(.largeTitle.bold())
        }
    }
}

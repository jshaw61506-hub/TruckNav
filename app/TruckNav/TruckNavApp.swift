import SwiftUI

@main
struct TruckNavApp: App {
    @State private var settings = AppSettings()
    @State private var location = LocationService()

    var body: some Scene {
        WindowGroup {
            Group {
                if settings.hasAcceptedDisclaimer {
                    DriveScreen()
                } else {
                    DisclaimerView()
                }
            }
            .environment(settings)
            .environment(location)
        }
    }
}

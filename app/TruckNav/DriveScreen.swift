import SwiftUI
import TruckRules

/// The main screen: full-screen map, speedometer, and big buttons.
struct DriveScreen: View {
    @Environment(AppSettings.self) private var settings
    @Environment(LocationService.self) private var location
    @Environment(\.colorScheme) private var colorScheme
    @State private var isFollowing = true
    @State private var showingSettings = false

    var body: some View {
        ZStack {
            TruckMapView(isFollowing: $isFollowing, colorScheme: colorScheme)
                .ignoresSafeArea()

            VStack(spacing: 10) {
                if let problem = locationProblem {
                    Banner(text: problem, systemImage: "location.slash.fill", color: .red)
                }
                if settings.frostLawsActive {
                    Banner(text: "Frost laws ON: seasonal roads avoided, 35 mph on them",
                           systemImage: "snowflake", color: .blue)
                }
                Spacer()
                HStack(alignment: .bottom) {
                    // Speed limits arrive with on-phone routing (next update);
                    // until then the sign shows "?" rather than guessing.
                    SpeedometerView(speed: location.speed, limit: nil)
                    Spacer()
                    VStack(spacing: 14) {
                        if !isFollowing {
                            BigButton(systemImage: "location.north.line.fill", label: "Recenter") {
                                isFollowing = true
                            }
                        }
                        BigButton(systemImage: "gearshape.fill", label: "Settings") {
                            showingSettings = true
                        }
                    }
                }
            }
            .padding()
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
        .onAppear {
            location.start()
            UIApplication.shared.isIdleTimerDisabled = true   // keep the screen on while driving
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private var locationProblem: String? {
        switch location.authorization {
        case .denied, .restricted:
            return "Location is off. Turn it on in Settings > Privacy > Location Services > TruckNav."
        default:
            return nil
        }
    }
}

/// A round, 72-pt button: easy to hit with a glance.
struct BigButton: View {
    var systemImage: String
    var label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 28, weight: .semibold))
                .frame(width: 72, height: 72)
                .background(.regularMaterial, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct Banner: View {
    var text: String
    var systemImage: String
    var color: Color

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

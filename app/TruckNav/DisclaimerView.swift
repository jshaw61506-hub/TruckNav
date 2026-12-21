import SwiftUI

/// Shown on first launch (and whenever the text changes). Must be accepted.
struct DisclaimerView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 56))
                .foregroundStyle(.orange)
            Text("Before you drive")
                .font(.largeTitle.bold())
            VStack(alignment: .leading, spacing: 14) {
                Text("TruckNav **supplements** posted signs and your own judgment. It does **not replace** them.")
                Text("Bridge heights, weight limits and truck restrictions come from public map and government data. That data can be wrong, old, or missing.")
                Text("When the app isn't sure about a road, it avoids it and tells you. **Always obey posted signs**, even when the app says a road is clear.")
                Text("Don't touch the phone while moving. Controls lock above 5 mph.")
            }
            .font(.title3)
            Spacer()
            Button {
                settings.acceptedDisclaimerVersion = AppSettings.disclaimerVersion
            } label: {
                Text("I understand")
                    .font(.title2.bold())
                    .frame(maxWidth: .infinity, minHeight: 64)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(28)
    }
}

import SwiftUI

/// Covers a screen with a "stop to change this" panel while the truck is
/// moving, so nothing can be typed or adjusted above 5 mph.
struct LockedWhileMoving: ViewModifier {
    @Environment(LocationService.self) private var location

    func body(content: Content) -> some View {
        content
            .disabled(location.isMoving)
            .overlay {
                if location.isMoving {
                    VStack(spacing: 16) {
                        Image(systemName: "hand.raised.fill").font(.system(size: 54))
                        Text("Stop the truck to change this")
                            .font(.title2.bold())
                            .multilineTextAlignment(.center)
                        Text("Controls unlock when you're stopped.")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                    .padding(32)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.ultraThickMaterial)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: location.isMoving)
    }
}

extension View {
    func lockedWhileMoving() -> some View { modifier(LockedWhileMoving()) }
}

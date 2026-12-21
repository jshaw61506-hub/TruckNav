import SwiftUI
import TruckRules

/// Big GPS speed readout with the truck speed limit beside it. Turns red when
/// over the limit.
struct SpeedometerView: View {
    /// Nil when the GPS can't measure speed reliably.
    var speed: Speed?
    /// The truck limit for this road, or nil when no limit data is available.
    var limit: Speed?

    private var isOver: Bool {
        guard let speed, let limit else { return false }
        return SpeedRules.isOver(speed, limit: limit)
    }

    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: -4) {
                Text(speed.map { "\(Int($0.mph.rounded()))" } ?? "--")
                    .font(.system(size: 64, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("mph").font(.headline)
            }
            .foregroundStyle(isOver ? .white : .primary)
            .frame(minWidth: 110)

            LimitSign(limit: limit)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(isOver ? AnyShapeStyle(Color.red) : AnyShapeStyle(.regularMaterial),
                    in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .animation(.easeInOut(duration: 0.2), value: isOver)
        .accessibilityElement(children: .combine)
    }
}

/// A US-style speed limit sign. Shows "?" when there is no limit data, so a
/// missing limit is never mistaken for "no limit".
private struct LimitSign: View {
    var limit: Speed?

    var body: some View {
        VStack(spacing: 0) {
            Text("SPEED\nLIMIT")
                .font(.system(size: 11, weight: .heavy))
                .multilineTextAlignment(.center)
            Text(limit.map { "\(Int($0.mph.rounded()))" } ?? "?")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .monospacedDigit()
        }
        .foregroundStyle(.black)
        .frame(width: 66, height: 82)
        .background(.white, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(.black, lineWidth: 3).padding(3))
        .accessibilityLabel(limit == nil ? "Speed limit unknown" : "Truck speed limit")
    }
}

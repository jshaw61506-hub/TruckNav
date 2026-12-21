import MapLibre
import SwiftUI

/// The MapLibre map: OpenFreeMap tiles (free, no key), light or dark to match
/// the phone, following the truck heading-up with a tilted camera.
struct TruckMapView: UIViewRepresentable {
    @Binding var isFollowing: Bool
    var colorScheme: ColorScheme

    static let lightStyle = URL(string: "https://tiles.openfreemap.org/styles/liberty")!
    static let darkStyle = URL(string: "https://tiles.openfreemap.org/styles/dark")!
    static let muskegon = CLLocationCoordinate2D(latitude: 43.2342, longitude: -86.2484)
    static let followPitch: CGFloat = 50
    static let followZoom: Double = 16

    private var styleURL: URL { colorScheme == .dark ? Self.darkStyle : Self.lightStyle }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MLNMapView {
        let map = MLNMapView(frame: .zero, styleURL: styleURL)
        map.delegate = context.coordinator
        map.showsUserLocation = true
        map.showsUserHeadingIndicator = true
        map.automaticallyAdjustsContentInset = false
        map.setCenter(Self.muskegon, zoomLevel: 11, animated: false)
        return map
    }

    func updateUIView(_ map: MLNMapView, context: Context) {
        context.coordinator.parent = self
        if map.styleURL != styleURL { map.styleURL = styleURL }
        // Keep the truck in the lower part of the screen so more road ahead shows.
        let inset = UIEdgeInsets(top: map.bounds.height * 0.35, left: 0, bottom: 0, right: 0)
        if map.contentInset != inset { map.setContentInset(inset, animated: false, completionHandler: nil) }
        if isFollowing, map.userTrackingMode != .followWithCourse {
            context.coordinator.follow(map)
        }
    }

    final class Coordinator: NSObject, MLNMapViewDelegate {
        var parent: TruckMapView
        private var startingFollow = false
        init(_ parent: TruckMapView) { self.parent = parent }

        /// Tilt first, then follow: tracking keeps the current pitch.
        func follow(_ map: MLNMapView) {
            startingFollow = true
            defer { startingFollow = false }
            let camera = map.camera
            camera.pitch = TruckMapView.followPitch
            map.setCamera(camera, animated: false)
            if map.zoomLevel < TruckMapView.followZoom - 2 { map.zoomLevel = TruckMapView.followZoom }
            map.setUserTrackingMode(.followWithCourse, animated: true, completionHandler: nil)
        }

        func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
            if parent.isFollowing { follow(mapView) }
        }

        /// A pan or pinch stops following; the Recenter button brings it back.
        func mapView(_ mapView: MLNMapView, didChange mode: MLNUserTrackingMode, animated: Bool) {
            guard !startingFollow, mode != .followWithCourse, parent.isFollowing else { return }
            DispatchQueue.main.async { self.parent.isFollowing = false }
        }
    }
}

# iOS platform pieces for a personal truck turn-by-turn app (own routes, Swift/SwiftUI, free Apple ID, no Mac, $0/month)

Research date: 2026-12-21. Many Apple pages failed to render their availability tables when fetched, so some membership facts rest on Apple Developer Forums answers and on project reports rather than on Apple's tables. This is noted wherever it applies.

## 1. Map renderer: MapKit for SwiftUI vs MapLibre Native iOS

### Takeaway
MapLibre Native iOS, used through MapLibre's SwiftUI DSL (or through Ferrostar's MapLibre UI module), is the best fit. It is BSD-licensed and free. It supports custom vector styles and PMTiles, and it pairs with free tiles from OpenFreeMap, which needs no API key and allows commercial use. MapKit looks more polished out of the box, but you cannot restyle its vector map. Note too that Apple says that without paid membership you "can't provide routing directions" through the Maps capability.

### Cited Findings
- MapLibreSwiftUI (repo `maplibre/swiftui-dsl`) is a set of Swift DSLs that wrap MapLibre Native. It is pre-1.0, so the API is not yet stable. It needs iOS 15.5+ with MapLibre Native 7 and is BSD-3-Clause. It supports center, bounds, showcase and **tracking** cameras, shows user location (`mapUserLocationVisible(true)`), and draws polylines through shape sources and line style layers. It moved from Stadia Maps to the MapLibre org. Ferrostar's MapLibre UI module was "the impetus for building this package". — [maplibre/swiftui-dsl](https://github.com/maplibre/swiftui-dsl)
- MapLibre iOS added PMTiles support in 6.10.0, using the `pmtiles://` prefix (the URL after the prefix must be a full URL). — [MapLibre Newsletter Jan 2025](https://maplibre.org/news/2025-02-03-maplibre-newsletter-january-2025/); [flutter-maplibre-gl PMTiles docs](https://maplibre.org/flutter-maplibre-gl/advanced/pmtiles/)
- **Caveat:** MapLibre's Android docs say PMTiles sources do **not** support offline pack downloads or caching. I found no iOS doc confirming or denying the same limit. — [MapLibre Android PMTiles example](https://maplibre.org/maplibre-native/android/examples/data/PMTiles/)
- The newest MapLibre iOS release seen is ios-v6.28.0. MapLibre iOS has used a Metal backend since 2024. — [newreleases ios-v6.28.0](https://newreleases.io/project/github/maplibre/maplibre-native/release/ios-v6.28.0); [Metal support announcement](https://maplibre.org/news/2024-01-19-metal-support-for-maplibre-native-ios-is-here/)
- OpenFreeMap's public instance is free, has no limits on map views or requests, and needs no API key or registration. Commercial use is allowed, with no SLA. Styles include Positron, Bright, Liberty, Dark, Fiord and 3D. You must credit OpenMapTiles and OpenStreetMap (MapLibre adds this automatically). Offline downloads are capped at **3,000 tiles and 50 MB per download**, at most 4 parallel requests (or MapLibre Native's default offline settings), with a unique User-Agent. Weekly full-planet downloads are offered in MBTiles and PMTiles. The project is MIT and can be self-hosted. — [openfreemap.org](https://openfreemap.org/)
- Apple's supported-capabilities page says that without Apple Developer Program membership "you can use the MapKit framework but can't provide routing directions". The table cells did not render for the other rows. — [Apple supported capabilities (iOS)](https://developer.apple.com/help/account/reference/supported-capabilities-ios)

### Inferences
- The MapKit restriction above most likely refers to the "Maps" capability, which registers an app as a routing app for Apple Maps. It probably does not stop you from drawing your own `MapPolyline` on a MapKit map. This is unverified. Either way, MapKit cannot restyle its base map (for example, to show truck-relevant data), and it has no built-in offline mode. MapLibre avoids both problems.
- For offline use, two routes look workable on $0. One is to bundle or side-download regional PMTiles extracts from OpenFreeMap's planet files or Protomaps. The other is MapLibre offline packs against OpenFreeMap, within its 3,000-tile / 50 MB per-download cap, split into several regions. Test on iOS whether PMTiles can be used offline as a local `file://`-based pmtiles URL.
- For "Apple Maps-level polish", Ferrostar's prebuilt `DynamicallyOrientingNavigationView` (MapLibre-based) gives a head start. Polish beyond that means style work, such as a custom MapLibre style JSON.

### Gaps
- I could not fetch MapKit docs on whether `MKTileOverlay` can serve cached tiles offline, or on Apple's terms for showing third-party routes on Apple maps.
- I found no iOS-specific confirmation of how PMTiles and offline packs interact.
- I did not verify Protomaps' or Stadia's free-tier terms. Stadia's free tier is generally non-commercial and needs an account, but this is unverified.

## 2. Turn-by-turn layer: Ferrostar vs Mapbox Navigation SDK v3 vs DIY; lane data from Valhalla

### Takeaway
Ferrostar is the clear choice. It is BSD-licensed with no extra restrictions, has a Rust core and a SwiftUI UI, and its iOS library is beta but described as production-ready. It parses Valhalla's and OSRM's responses natively and allows custom/offline route providers and custom off-route logic. Valhalla can output OSRM-format `bannerInstructions` and `voiceInstructions`, plus lane bitmasks (`turn_lanes`), and it has full truck costing. Mapbox Nav SDK v3 bills per monthly active user or per trip and is built around Mapbox's own services, so it is a poor fit for $0 and your own routes.

### Cited Findings
- Ferrostar is an open-source navigation SDK with a Rust core, licensed BSD "with no additional restrictions". Its iOS and Android libraries are beta and described as "ready for production". Its SwiftUI UI is composable. Voice uses platform-native text-to-speech. You can replace any layer, including "bring your own offline routing" and "your own off-route detection logic". Ferrostar is not a routing engine. — [Ferrostar guide](https://stadiamaps.github.io/ferrostar/)
- Ferrostar supports Valhalla APIs out of the box and bundles an OSRM response parser, including Mapbox's common extensions. Its Valhalla adapter pairs a request generator with the OSRM response parser. — [Ferrostar route providers](https://stadiamaps.github.io/ferrostar/route-providers.html); [ferrostar crate routing_adapters](https://docs.rs/crate/ferrostar/0.51.0/source/src/routing_adapters/mod.rs)
- iOS setup:
  - **Package:** the SPM package is `https://github.com/stadiamaps/ferrostar`; pin it to a tag.
  - **Location:** `CoreLocationProvider` wraps `CLLocationManager`, and `SimulatedLocationProvider` replays routes. Background use requires the location-updates background mode.
  - **Routing and UI:** `FerrostarCore` takes a route provider (`WellKnownRouteProvider` for Valhalla, or a custom one for local/offline routing), a location provider and a navigation config. `DynamicallyOrientingNavigationView` is the ready-made UI.
  - **Voice:** `SpokenInstructionObserver` uses `AVSpeechSynthesizer` by default; set `managesAudioSession: false` to handle the audio session yourself.
  - **Screen:** set `UIApplication.shared.isIdleTimerDisabled = true` while navigating.
  
  — [Ferrostar iOS getting started](https://stadiamaps.github.io/ferrostar/ios-getting-started.html)
- Valhalla output options:
  - `format: "osrm"` returns OSRM-compatible JSON. `banner_instructions: true` adds `bannerInstructions` to each step, and `voice_instructions: true` adds `voiceInstructions`; both work only with OSRM format.
  - `turn_lanes: true` adds a `lanes` array to each maneuver, with `directions`, `valid` and `active` bitmasks. The bit values are 1 None, 2 Through, 4 SharpLeft, 8 Left, 16 SlightLeft, 32 SlightRight, 64 Right, 128 SharpRight, 256 Reverse, 512 MergeToLeft, 1024 MergeToRight.
  
  — [Valhalla route API reference](https://valhalla.github.io/valhalla/api/route/api-reference/)
- Valhalla truck costing options and defaults:

  | Option | Default |
  |---|---|
  | `height` | 4.11 m |
  | `width` | 2.6 m |
  | `length` | 21.64 m |
  | `weight` | 21.77 t |
  | `axle_load` | 9.07 t |
  | `axle_count` | 5 |
  | `hazmat` | false |
  | `use_truck_route` | 0–1 scale; 1 means avoid streets not tagged `hgv=designated`, but truck routes are still not guaranteed |

  — [Valhalla route API reference](https://valhalla.github.io/valhalla/api/route/api-reference/)
- Lane data comes from OSM `turn:lanes` tags. Coverage is patchy: one GraphHopper maintainer notes turn lanes are often "just missing because they are not mapped". — [OSM wiki turn:lanes](https://wiki.openstreetmap.org/wiki/Key:turn:lanes:forward); [GraphHopper PR 2954](https://github.com/graphhopper/graphhopper/pull/2954)
- Mapbox Navigation SDK v3 pricing has two options:
  - **Unlimited trips:** a flat fee per monthly active user, meant for more than 200 trips a month.
  - **Metered trips:** a fee per trip plus a smaller per-user fee, meant for fewer than 50 trips a month.
  
  Free Drive and Active Guidance sessions both count as trips. There is a free tier for monthly active users, but the docs don't give the number. — [Mapbox Nav SDK iOS pricing](https://docs.mapbox.com/ios/navigation/guides/pricing/)

### Inferences
- Recommended stack: Valhalla with `costing=truck`, `format=osrm`, `banner_instructions`, `voice_instructions` and `turn_lanes`, feeding Ferrostar's OSRM parser and its SwiftUI MapLibre UI. Whether Ferrostar's parser passes lane data through to its banner UI should be checked in its source.
- Building navigation yourself (snapping, deviation detection, instruction timing) would duplicate what Ferrostar already provides under a permissive license. It is not recommended.
- A single personal user would probably fit Mapbox's free tier. But Mapbox needs an account and token, ties you to its services, and its pricing can change. Ferrostar removes that dependency.

### Gaps
- I did not confirm Ferrostar's minimum iOS version, its current release number, or whether it supports CarPlay. The repo pages did not show this.
- I did not confirm whether Ferrostar renders Valhalla's lane bitmasks in its banner.

## 3. Voice guidance over music while backgrounded

### Takeaway
Use `AVSpeechSynthesizer` with an `AVAudioSession` set to `.playback`, mode `.voicePrompt` and `.duckOthers` (with the audio background mode). Deactivate the session with `.notifyOthersOnDeactivation` when speech ends. Forum reports show lock-screen speech can be unreliable, so test on a real device.

### Cited Findings
- Apple's `duckOthers` option is the documented fit for short prompts over other audio. `spokenAudio` mode is meant for continuous speech such as podcasts. — [Apple duckOthers](https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions-swift.struct/duckothers.md); [Apple spokenAudio](https://developer.apple.com/tutorials/data/documentation/avfaudio/avaudiosession/mode-swift.struct/spokenaudio.md)
- `AVSpeechSynthesizer` activates the audio session but does not deactivate it, which can leave music ducked. Developers deactivate the session in the "did finish" callback. — [Forums 759553](https://developer.apple.com/forums/thread/759553)
- A 2026 report says background speech paused when the device locked, even with an active `.playback` session; this is unresolved. In an older thread, switching to `duckOthers` fixed a lock-screen audio-queue failure. — [Forums 849627](https://developer.apple.com/forums/thread/849627); [Forums 115812](https://developer.apple.com/forums/thread/115812)
- Ducked `AVSpeechUtterance` output can sound too quiet. Apple Maps has a driving-volume setting that third-party apps don't get. — [Forums 126501](https://developer.apple.com/forums/thread/126501)
- Ferrostar's `SpokenInstructionObserver` handles the audio session unless you pass `managesAudioSession: false`. — [Ferrostar iOS getting started](https://stadiamaps.github.io/ferrostar/ios-getting-started.html)

### Inferences
- The location background mode keeps the app running while it navigates, so speech can be triggered from location callbacks. Also adding the `audio` background mode is common practice for navigation apps. Both background modes are plain Info.plist keys, not paid entitlements, so they should work on a free team. This is unverified because Apple's table did not render.
- Give users a voice-volume boost setting (`AVSpeechUtterance.volume`, or prompts that pause music instead of ducking it).

### Gaps
- I found no official Apple statement on reliable lock-screen text-to-speech, beyond the forum anecdotes above.

## 4. Background location, speedometer accuracy, battery

### Takeaway
Use the `UIBackgroundModes` → `location` key with `CLLocationManager` (`allowsBackgroundLocationUpdates = true`, `activityType = .automotiveNavigation`, best-for-navigation accuracy). Or use the iOS 17+ `CLLocationUpdate.liveUpdates(.automotiveNavigation)` together with `CLBackgroundActivitySession`. Ferrostar's `CoreLocationProvider` uses `CLLocationManager`.

### Cited Findings
- `CLLocationUpdate.liveUpdates` returns an AsyncSequence. Its configurations are default, automotiveNavigation, otherNavigation, fitness and airborne. `automotiveNavigation` arrived in iOS 17.0 and is for "an automobile following a road network". — [Apple automotiveNavigation](https://developer.apple.com/documentation/corelocation/cllocationupdate/liveconfiguration/automotivenavigation.md); [WWDC23 10180](https://developer.apple.com/videos/play/wwdc2023/10180)
- An Apple DTS engineer says the live configuration changes the type of updates, not their rate. After the app is terminated and relaunched, a new `CLBackgroundActivitySession` must be created. — [Forums 772076](https://developer.apple.com/forums/thread/772076); [Forums 810433](https://developer.apple.com/forums/thread/810433)
- Anecdotal problems:
  - The automotiveNavigation configuration sent updates when a stationary device was touched.
  - After relaunch, updates were flagged `insufficientlyInUse`.
  - Some users' background tracking broke after an iOS 18 update.
  
  — [Forums 758704](https://developer.apple.com/forums/thread/758704); [Forums 765063](https://developer.apple.com/forums/thread/765063); [Forums 773639](https://developer.apple.com/forums/thread/773639)
- A Live Activity does not stand in for `CLBackgroundActivitySession` (per the thread's title). — [Forums 788647](https://developer.apple.com/forums/thread/788647)
- Ferrostar needs `NSLocationWhenInUseUsageDescription` and the location-updates background mode for background use. — [Ferrostar iOS getting started](https://stadiamaps.github.io/ferrostar/ios-getting-started.html)

### Inferences
- For the speedometer, use `CLLocation.speed` (m/s, negative when invalid) and show it only when `speedAccuracy` is valid and reasonably small. Smooth it lightly. These are standard API facts; I did not fetch the pages.
- Battery: continuous best-for-navigation GPS with the screen kept on (`isIdleTimerDisabled`) uses a lot of power. Assume the phone is mounted and charging during drives.
- Background location is not a paid entitlement, so it should work on a free Personal Team (inference; the Apple table did not render).

### Gaps
- I did not fetch Apple's `speedAccuracy` docs or any battery measurements.

## 5. Live Activities / Dynamic Island under a free Personal Team; push notifications

### Takeaway
Push notifications (APNs) are **not available** to free Personal Teams, which forum answers from Apple DTS confirm. **Local** Live Activities, started and updated from the running app with no push token, have been reported working on a free team. One requirement: request **no** push token (`pushType: nil`). Since navigation keeps the app running in the background, local updates are enough for a next-turn Lock Screen / Dynamic Island display.

### Cited Findings
- Xcode errors with "Your development team … does not support the Push Notifications capability" for free teams. Push is supported for paid (ADP) and Enterprise accounts, "but not Apple Developer (that is, free provisioning, aka a Personal Team)". Apple DTS's Quinn calls Personal Team limits "significant". — [Forums 718388](https://developer.apple.com/forums/thread/718388?page=1); [Forums 768748](https://developer.apple.com/forums/thread/768748)
- A project's spike reports that a Live Activity provisioned, started and appeared on the Lock Screen on a free personal team, with `NSSupportsLiveActivities` set on both the app and the widget extension. — [lerio/oronzo PR 6](https://github.com/lerio/oronzo/pull/6)
- LoopKit's Loop issue #2532 says its Live Activity fails on Personal Team builds because it requests `pushType: .token` without the APNs entitlement. — [LoopKit/Loop #2532](https://github.com/LoopKit/Loop/issues/2532)
- A free Personal Team reportedly cannot sign an App Group. Widgets that rely on shared data are blocked, but a Live Activity does not need an App Group. — [akhilrs/capstan PR 58](https://github.com/akhilrs/capstan/pull/58)
- Live Activities live in a widget extension and are started and updated with ActivityKit locally or by push. The combined data limit is 4 KB. — [Apple: Displaying live data with Live Activities](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities.md)
- Free Personal Team limits: up to 10 App IDs and 3 devices, both expiring after 7 days; 3 apps per device; provisioning profiles expire 7 days after issue. — [Apple compare memberships](https://developer.apple.com/support/compare-memberships/)

### Inferences
- The widget extension counts as a second App ID and one of the 3 apps on the device. With the 10-App-ID-per-7-days limit, avoid changing bundle IDs often.
- Pass the next-turn data (icon, distance, road name) inside the ActivityKit content state; no App Group is needed. A home-screen widget showing shared data would need an App Group, which may not work on a free team.
- Without a Mac, signing the widget extension and app with a free-account profile depends on the CI/sideload toolchain (covered by other researchers).

### Gaps
- I found no official Apple statement that Live Activities work on Personal Teams; the evidence is project reports, which are consistent once the push-token cause is accounted for.

## 6. CarPlay feasibility

### Takeaway
**Not feasible** under the constraints. The `com.apple.developer.carplay-maps` entitlement is granted by Apple to a developer account after review, which requires a paid membership. Free teams cannot get it. The only reported workaround is the Xcode CarPlay Simulator, and that needs a Mac. Sources even disagree on whether that works.

### Cited Findings
- `com.apple.developer.carplay-maps` is for CarPlay apps that give turn-by-turn route guidance. — [Apple entitlement doc](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.carplay-maps)
- To get it, you request it via CarPlay Contact Us and agree to the CarPlay Entitlement Addendum. Apple reviews the request and, if approved, "will assign a CarPlay app entitlement to your Apple Developer account". You then enable it on your App ID and profile. — [Apple: Requesting CarPlay entitlements](https://developer.apple.com/documentation/carplay/requesting-carplay-entitlements.md)
- A 2026 forum post describes a Navigation entitlement request with no decision after multiple support cases. — [Forums 860940](https://developer.apple.com/forums/thread/860940)
- Free Personal Teams can't get the managed capability. Some devs add the key only to Simulator builds, but device builds fail signing. — [NAVIBORI PR 108](https://github.com/eagarcia77/NAVIBORI/pull/108)
- A 2018 write-up says the key alone worked in the Xcode CarPlay Simulator, but MapMap's docs say the entitlement gates the simulator too, so sources conflict. Bitrig claims its own simulator runs CarPlay apps without the entitlement, while Xcode's simulator and real cars still need it. — [Flitsmeister Medium](https://medium.com/flitsmeister/start-developing-your-navigation-app-for-carplay-6e4c6c2b4e47); [MapMap docs](https://mapmap.ai/docs/car); [Bitrig blog](https://bitrig.com/blog/bitrig-builds-carplay-apps)

### Inferences
- With a free Apple ID and no Mac, CarPlay cannot run on a real car and cannot even be tested in Xcode's simulator. Drop CarPlay from scope; revisit only if the user later pays $99/yr and Apple approves the request.

### Gaps
- I did not verify current Xcode simulator behavior without the entitlement; it is moot without a Mac.

## 7. Safety UX while driving

### Takeaway
Use large tap targets, minimal glanceable screens, voice-first guidance, and speed-gated text entry: disable destination search and keyboard input above a low speed (for example 5–8 km/h), allowing only preset destinations or voice. This follows common navigation-app practice. I could not fetch Apple's HIG pages to cite them directly.

### Cited Findings
- Apple asks navigation apps to actually provide turn-by-turn guidance; its CarPlay guide covers driver-distraction rules for CarPlay templates. — [CarPlay Developer Guide (PDF)](https://developer.apple.com/download/files/CarPlay-Developer-Guide.pdf)
- Ferrostar's UI is composable SwiftUI, so its banners and controls can be enlarged or replaced. — [Ferrostar guide](https://stadiamaps.github.io/ferrostar/)

### Inferences
- Gate input on the smoothed `CLLocation.speed`, with hysteresis so it doesn't flicker at stoplights. Make buttons at least 44 pt (Apple's general minimum; use much larger, for example 60–80 pt, for driving). Use high-contrast day and night map styles, which OpenFreeMap Dark/Positron can serve as bases.

### Gaps
- I did not retrieve Apple HIG text on driving or the 44 pt minimum. These inferences rest on prior knowledge and should be checked against the HIG.

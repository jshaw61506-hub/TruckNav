# Truck routing engines, truck routing APIs and live traffic for a personal truck-safe iPhone GPS ($0/month)

Research date: 2026-12-21. Target vehicle: 13'6" (4.11 m) tall, 72' (21.95 m) long, 80,000 lb (36.3 t) gross, 8'6" (2.59 m) wide, optional hazmat. US, Michigan first (Muskegon). No server that depends on the user's home PC.

## Valhalla truck costing: parameters, OSM data, and on-device iOS feasibility

### Takeaway
Valhalla has the most complete open-source truck costing (height, width, length, weight, axle load, axle count, hazmat, truck-route preference, toll/ferry/highway/unpaved controls) and can be set per request. Its default truck values already match a US 53' tractor-trailer almost exactly. It can run on-device on iOS through Rallista's valhalla-mobile (MIT, Swift Package). That pairs with Ferrostar's `CustomRouteProvider`, so it is the only realistic $0 truck router with no server.

### Cited Findings
- Truck costing options and defaults: `height` 4.11 m, `width` 2.6 m, `length` 21.64 m, `weight` 21.77 t, `axle_load` 9.07 t, `axle_count` 5, `hazmat` false — [Valhalla route API reference](https://valhalla.github.io/valhalla/api/route/api-reference/)
- Preference controls: `use_tolls` (0–1, default 0.5), `use_ferry` (0.5), `use_highways` (0.5), `use_living_streets` (0), `use_truck_route` (default 0; 1 avoids streets not marked as truck routes), `exclude_unpaved` (false), `exclude_cash_only_tolls` (false), `hgv_no_access_penalty` (43200 s; lower values allow HGV-no roads with a penalty), `low_class_penalty` 30 s, `top_speed` default 120 kph (range 10–252) — [Valhalla route API reference](https://valhalla.github.io/valhalla/api/route/api-reference/)
- Restriction overrides: `ignore_restrictions`, `ignore_oneways`, `ignore_access`, `ignore_non_vehicular_restrictions` (keeps weight and size restrictions), `ignore_construction`. Closures: `ignore_closures`, `closure_factor` default 9.0 (1–10), `search_filter.exclude_closures` default true — [Valhalla route API reference](https://valhalla.github.io/valhalla/api/route/api-reference/)
- Time and traffic inputs: `date_time` (type 0 current, 1 depart-at, 2 arrive-by, 3 invariant), and `speed_types` from `freeflow`, `constrained`, `predicted`, `current` (live traffic, where it exists in the tiles) — [Valhalla route API reference](https://valhalla.github.io/valhalla/api/route/api-reference/)
- valhalla-mobile builds Valhalla for iOS and Android for offline on-device routing against local, pre-parsed tiles. It supports `route` (with OSRM-format output), `trace_route`/`trace_attributes`, `height`, and `sources_to_targets`. `isochrone`, `optimized_route`, `locate` and `expansion` are not implemented. It ships as a Swift Package (product `Valhalla`) after you prebuild the xcframework with `./build.sh ios clean`, which needs a Mac or macOS CI. It is MIT-licensed, uses a Valhalla fork as a submodule, and the latest version shown is 0.6.1 — [Rallista/valhalla-mobile](https://github.com/Rallista/valhalla-mobile)
- Valhalla maintainers described on-device use through valhalla-mobile integrating with nav SDKs ("Ferrostar in this case"), with pre-generated tiles shipped and a config pointing at them — [valhalla Discussion #4746](https://github.com/valhalla/valhalla/discussions/4746); see also [Discussion #4509 on official iOS/Android build artifacts](https://github.com/valhalla/valhalla/discussions/4509)
- Community examples of the valhalla-mobile → Ferrostar → MapLibre offline chain exist (for example [JbmbAb PR #6](https://github.com/JbmbAb/Pundarens-Guide-till-galaxen-/pull/6) and [karlgroves/bugrout PR #385, in-process offline Valhalla on iOS](https://github.com/karlgroves/bugrout/pull/385))
- Tile size data points, all community-reported rather than official: Israel is about 140 MB as a tar ([IsraelHikingMap #1636](https://github.com/IsraelHikingMap/Site/issues/1636)). A small Swedish area is 4.5 MB, and a six-municipality polygon package is about 95 MB ([JbmbAb PR #6](https://github.com/JbmbAb/Pundarens-Guide-till-galaxen-/pull/6)). All of Europe is reported at 31.4 GB `valhalla_tiles.tar` or 14 GB as mbtiles, and elevation tiles are extra (reported in the [Valhalla mobile discussion](https://github.com/valhalla/valhalla/discussions/4746) search results).
- OSM truck tagging the router depends on: `hgv=*` (legal access for heavy goods vehicles; US `hgv=designated` and `hgv=no` should match local truck rules), `maxheight=*` (must sit on the road under the restriction, not on the bridge), `maxweight`/`maxweightrating`, `maxwidth` — [OSM Key:hgv](https://wiki.openstreetmap.org/wiki/Key:hgv), [OSM Key:maxheight](https://wiki.openstreetmap.org/Key:maxheight), [OSM Maxheight Map](https://wiki.openstreetmap.org/wiki/Maxheight_Map)
- The OSM wiki says remaining plain `maxweight=*` tags were scheduled for deletion in July 2026 in favour of `maxweightrating=*`. That date has passed, so the router's tag parsing must be checked against current tagging — [OSM Proposal: Gross weight](https://wiki.openstreetmap.org/wiki/Special:PermanentLink/2124069) (as reported in search results; verify)

### Inferences
- The user's truck converts to Valhalla units as height 4.11, width 2.59, length 21.95, weight 36.29, axle_load about 15.4 t for a tandem (17,000 lb per axle) or the 9.07 default for a single, and axle_count 5. Valhalla's `axle_load` is a single number, so it cannot model US tandem-group limits exactly.
- Set `use_truck_route` to about 0.8–1.0 and leave `hgv_no_access_penalty` at its default so that `hgv=no` roads stay effectively forbidden. For a no-hazmat run, `hazmat=false` keeps hazmat-only restrictions from applying.
- Accuracy depends entirely on OSM tag completeness. Missing `maxheight` on a low bridge means Valhalla will route under it. Any OSM-based app (Valhalla, GraphHopper, OSRM, ORS) shares this weakness, while HERE and TomTom have surveyed restriction data.
- On-device Valhalla needs a Mac (or a macOS CI runner such as GitHub Actions macOS) to build the xcframework. That fits the project's broader "no Mac" constraint only if cloud macOS CI is used.
- Tile packs must be built off-device with `valhalla_build_tiles` from a Geofabrik extract, which runs on Linux or WSL on the Windows PC or in CI, then downloaded to the phone. Scaling from the cited examples (Israel about 140 MB, Europe about 31 GB), Michigan is plausibly a few hundred MB and the whole US is likely 10–20+ GB uncompressed. This is unverified and must be measured.

### Gaps
- No official Valhalla tile size figures for Michigan or the US. Build a Michigan pack and measure it.
- I found no official statement of valhalla-mobile's minimum iOS version, RAM use during routing, or whether its forked Valhalla includes all truck costing changes. Its README did not mention truck costing explicitly, though truck costing is part of core Valhalla.
- I did not read the Valhalla source to confirm the exact list of OSM tags parsed for truck (for example `maxaxleload`, `hazmat=*`, `hgv:conditional`, `maxlength`). The search did not return Valhalla's own tag-parsing docs.

## GraphHopper truck profile, custom models, free hosted tier, on-device

### Takeaway
GraphHopper's hosted free plan gives 500 credits/day, is non-commercial only, and offers "a limited set of vehicle profiles". I could not confirm that truck is included. Self-hosted GraphHopper supports truck-like custom models, but it is Java and has no maintained iOS on-device path. It is at best a hosted fallback.

### Cited Findings
- Free plan: €0/month, 500 credits per day, 5 locations per request, 1 vehicle per request, forum-only support, a limited credits-per-minute rate, no flexible mode (`ch.disable=true` not allowed), "a limited set of vehicle profiles", and "The Free Plan is for non-commercial use only" — [GraphHopper pricing](https://www.graphhopper.com/pricing/)
- The POST /route endpoint offers customization "through the custom model to account for vehicle constraints"; GET has limits with `custom_model` — [GraphHopper Routing API docs](https://docs.graphhopper.com/openapi/routing)
- GraphHopper returns OSRM-compatible responses in certain modes, so Ferrostar's OSRM parser can consume them — [Ferrostar route providers](https://stadiamaps.github.io/ferrostar/route-providers.html)

### Inferences
- A personal, non-commercial app fits the free plan's use restriction. 500 credits/day is enough for a single driver only if reroutes are throttled.
- Flexible mode is disabled on the free plan, and custom models usually need it, so per-request truck dimensions via `custom_model` are probably not available free. Unconfirmed.
- GraphHopper is a JVM application, so running it on iOS would mean an unsupported port. Treat it as not feasible on-device.

### Gaps
- Whether `truck`/`small_truck` profiles and `custom_model` work on the free plan, and the credit cost per route request. The pricing and docs pages fetched did not say; check the [API Explorer](https://explorer.graphhopper.com/) with a free key.
- GraphHopper's API ToS on caching and storing results was not reviewed.

## OSRM custom Lua truck profile

### Takeaway
OSRM can be made truck-aware only by editing a Lua profile and re-extracting the graph. Dimensions are baked in at build time with no per-request truck parameters, and there is no maintained iOS build, so it is the weakest option here.

### Cited Findings
- Profiles are Lua files selected at preprocessing (`--profile`) — [OSRM profiles docs v26.6.1](https://project-osrm.org/docs/v26.6.1/profiles)
- Community truck profiles derived from car.lua exist, for example truck.lua for weight > 3.5 t and height >= 4.0 m, written for OSRM 0.3.7 and dated — [rodo/osrm-profiles](https://github.com/rodo/osrm-profiles)
- An OSRM maintainer said you prepare OSM data once per vehicle type and its restrictions, with "no dynamic evaluation of the prepared graph". Different heights or weights need separate datasets — [OSRM-talk, Restrictions in truck profiles, 2015](https://lists.openstreetmap.org/pipermail/osrm-talk/2015-July/000883.html)
- Custom height logic parses `maxheight` from way tags in the profile — [OSRM-talk 2014](https://lists.openstreetmap.org/pipermail/osrm-talk/2014-March/000461.html)

### Inferences
- A single fixed truck (one user, one rig) could suit a baked-in profile. But hazmat on/off would need two graphs, and the tooling has no on-device iOS story, so Valhalla dominates it.

### Gaps
- No evidence found of a current iOS build of OSRM.

## openrouteservice driving-hgv

### Takeaway
ORS is free for everyone, with 2,000 directions requests/day and 40/min on the Standard plan. Its `driving-hgv` profile only enforces height, weight and width where OSM has the tags. It is a usable $0 hosted fallback, but it is a server call and not offline.

### Cited Findings
- Standard plan directions quota is 2,000/day and 40/min. The daily window resets 24 h after the first request, and going over returns 403 — [openrouteservice API restrictions](https://openrouteservice.org/restrictions/); [ORS plans](https://openrouteservice.org/plans/)
- ORS describes itself as free "for everyone" — [openrouteservice plans post](https://openrouteservice.org/?p=176)
- Forum: dimensional restrictions apply only where OSM data has them. Users are told to check whether `max_width`/`max_height`/`max_weight` data is sufficient for their area. One user reports a 6 m HGV routed onto a highway — [ORS forum, Limit dimensions of HGV](https://ask.openrouteservice.org/t/limit-dimensions-of-hgv/3187); [ORS forum, Erroneous calculation for HGV](https://ask.openrouteservice.org/t/erroneous-calculation-for-hgv-with-large-dimensions/3219)

### Inferences
- ORS `driving-hgv` takes `options.profile_params.restrictions` (length, width, height, weight, axleload, hazmat) from memory of the ORS API. Confirm in the current docs.

### Gaps
- Current ORS ToS text on mobile-app embedding and caching was not fetched. The plans URL now redirects to account.heigit.org, which returned no content.
- The ORS data refresh cadence (OSM planet update frequency) was not found.

## Stadia Maps (hosted Valhalla) and other hosted Valhalla

### Takeaway
Stadia's free plan gives 200,000 credits/month, non-commercial only, with standard routing at 20 credits per request (about 10,000 routes/month). I could not confirm whether the free plan includes routing, and the page does not mention truck costing.

### Cited Findings
- Free: 200,000 credits/month, no overage, "Commercial use not allowed", "Basic APIs only". Standard Routing costs 20 credits per request. Truck costing is not mentioned. Long-term storage of geocoding results requires Standard or higher — [Stadia Maps pricing](https://stadiamaps.com/pricing/)
- Ferrostar (built by Stadia) bundles a Valhalla HTTP adapter that works with hosted Valhalla such as Stadia — [Ferrostar route providers](https://stadiamaps.github.io/ferrostar/route-providers.html)

### Gaps
- Whether "Basic APIs" on the free plan include routing, and whether Stadia accepts `costing=truck`. Test with a free key.
- I found no free public hosted Valhalla with a usage policy suitable for apps. The FOSSGIS public demo server's policy was not researched.

## Commercial truck routing APIs (HERE, TomTom, Google, Trimble, Mapbox)

### Takeaway
HERE is the strongest commercial truck router with a real free band: 0–5,000 truck routing transactions/month free on the Base Plan, with full dimension, axle and hazmat/tunnel support plus live traffic. TomTom gives 20K routing requests/month free with no credit card and truck vehicle parameters, but I could not confirm that truck routing is included free. Google large-vehicle routing is Enterprise-tier, with only 1,000 free events/month. Mapbox has no truck profile, only `max_height`/`max_width`/`max_weight` on driving profiles. I found no developer free tier for Trimble PC*MILER.

### Cited Findings
- HERE pricing lists a 0–5,000 monthly transactions free band for Routing Scooter, Taxi, Truck, Bus and Time Aware Routing, then €2.20 per 1,000 for 5,001–200,000. Routing EV, Matrix and Waypoints Sequencing are free for 0–2,500. Traffic Vector Tile and Geocode are free for 0–30,000 — [HERE developer pricing](https://developer.here.com/pricing), as reported in search snippets. The live [HERE pricing page](https://www.here.com/get-started/pricing) did not render numbers when fetched. Third-party summaries quote a "30,000 free" or older "250,000 Freemium" figure, which conflicts ([GeoConnexion, older](https://www.geoconnexion.com/news/freemium-plan-for-developers-to-build-location-aware-applications); [apicostcalc](https://apicostcalc.com/here.html)). Weight the official band.
- HERE commercial terms were updated July 1, 2026 (v2.5) — [HERE commercial terms](https://www.here.com/pricing/commercial-terms) (title only; contents not reviewed)
- HERE Routing v8 truck: `transportMode=truck` with `vehicle[grossWeight]`, `vehicle[currentWeight]`, `vehicle[height]`, `vehicle[width]`, `vehicle[length]`, `vehicle[weightPerAxle]` or `vehicle[weightPerAxleGroup]` (for example `single:12000,tandem:16000`), `vehicle[shippedHazardousGoods]` (for example `explosive`, `flammable`, `harmfulToWater`), `vehicle[tunnelCategory]` B–E (needs hazardous goods set), and `avoid[features]=uTurns,dirtRoad`. Travel time uses live and historical traffic. Time-dependent restrictions apply based on when the truck would reach them, and are ignored with `departureTime=any` — [HERE truck routing docs](https://docs.here.com/routing/docs/routing-v8-truck-routing)
- TomTom free tier per month, no credit card needed: Routing API 20K, Traffic Flow & Incidents vector/raster tiles 200K each, Traffic Incidents API 2.5K, Traffic Flow Segment Data 20K, Map Display tiles 200K each. No non-commercial restriction stated, and truck inclusion is not stated — [TomTom pricing](https://docs.tomtom.com/pricing)
- TomTom Calculate Route vehicle parameters: `vehicleWeight`, `vehicleAxleWeight`, `vehicleNumberOfAxles`, `vehicleLength`, `vehicleWidth`, `vehicleHeight`, `vehicleCommercial`, `vehicleLoadType` (US hazmat classes and ADR tunnel codes), `traffic`, `departAt`/`arriveAt`, `travelMode` — [TomTom Calculate Route](https://docs.tomtom.com/routing-api/documentation/routing/calculate-route/); [TomTom KB on vehicle restrictions](https://developer.tomtom.com/knowledgebase/apis/articles/enhancing-road-safety-tomtom-s-routing-api-vehicle-restrictions). The newer Orbis-maps Calculate Route snippet showed no vehicle parameters — [TomTom Orbis Calculate Route](https://docs.tomtom.com/routing-api/documentation/tomtom-orbis-maps/calculate-route)
- Google Routes API large vehicle routing (travelMode TRUCK, dimensions in mm, weight in kg) is billed as an Enterprise feature. The Enterprise free cap is 1,000 events/month. A Google blog says it is GA in the US, but the docs still show an "Express interest" page — [Google LVR routes & ETAs](https://developers.google.com/maps/documentation/routes/lvr-routes-etas); [Routes API usage & billing](https://developers.google.com/maps/documentation/routes/usage-and-billing); [Google LVR blog](https://mapsplatform.google.com/intl/ja_jp/resources/blog/introducing-large-vehicle-routing-address-the-unique-logistics-needs-of-large-vehicle-fleets/)
- Mapbox Directions profiles are `driving-traffic`, `driving`, `walking` and `cycling`. Driving profiles accept `max_height` (m, 0–10), `max_width` (m, 0–10) and `max_weight` (t, 0–100), and coverage "may vary by region". There are no length, axle or hazmat parameters and no truck profile — [Mapbox Directions API](https://docs.mapbox.com/api/navigation/directions.md)

### Inferences
- 5,000 HERE truck routes/month is about 160/day, enough for one driver if the app requests a new route only on deviation or a large ETA change and uses on-device Valhalla for the rest.
- At 13'6" and 8'6", Mapbox `max_height=4.11` and `max_width=2.59` give partial protection but miss length, axle, hazmat and truck-designation rules. It is not legally sufficient as a primary truck router.
- Google's 1,000 free events/month and gated access make it a poor fit.

### Gaps
- HERE and TomTom ToS on caching or storing route geometry, displaying results on Apple MapKit or MapLibre (HERE and TomTom terms often require their own map display or attribution), and commercial vehicle use were not reviewed. Read the HERE commercial terms v2.5 and TomTom's API licence before shipping.
- Whether TomTom's free 20K routing includes truck parameters (likely, but unconfirmed).
- Trimble PC*MILER pricing and developer access. I found no source, and it appears to be enterprise sales only (unverified).
- Whether HERE's Base Plan sign-up requires a credit card. The page shows an identity-verification step only.

## Live traffic sources and blending traffic into a self-computed ETA

### Takeaway
At $0 the realistic live traffic sources are TomTom (200K free traffic tiles/month, 2.5K incidents calls, 20K flow-segment calls) and HERE (30K free traffic vector tiles/month, and truck routes that already include live traffic). MapKit can show Apple's traffic overlay on a MapKit map, but its directions and ETA are car-only, and Apple traffic data is not exposed for your own ETA math. A self-computed Valhalla route can be re-timed by sampling TomTom flow segments along it.

### Cited Findings
- TomTom free monthly: Traffic Flow & Incidents tiles 200K, Traffic Incidents API 2.5K, Traffic Flow Segment Data 20K — [TomTom pricing](https://docs.tomtom.com/pricing)
- HERE Traffic Vector Tile has a 0–30,000 free monthly band. HERE truck routes compute travel time with live and historical traffic — [HERE developer pricing](https://developer.here.com/pricing); [HERE truck routing](https://docs.here.com/routing/docs/routing-v8-truck-routing)
- MapKit: `showsTraffic` on MKMapView or MKStandardMapConfiguration, and SwiftUI `.mapStyle(.standard(showsTraffic: true))`. Developers report traffic sometimes not appearing, and not appearing with MKHybridMapConfiguration. Overlays at `.aboveLabels` draw above traffic — [Apple forum 107288](https://developer.apple.com/forums/thread/107288); [Apple forum 736913](https://developer.apple.com/forums/thread/736913); [MKStandardMapConfiguration](https://developer.apple.com/documentation/mapkit/mkstandardmapconfiguration.md)
- Valhalla accepts `speed_types` including `current` (live) and `predicted`, but only if those speeds are baked into the tiles — [Valhalla route API reference](https://valhalla.github.io/valhalla/api/route/api-reference/)
- Mapbox `driving-traffic` includes live traffic but has no truck model — [Mapbox Directions API](https://docs.mapbox.com/api/navigation/directions.md)

### Inferences
- Blending method: take the Valhalla route's edge list or shape, call TomTom Flow Segment Data at sampled points (for example every 2–5 km, or on major roads only) and scale each segment's time by currentSpeed/freeFlowSpeed. Cap the result at truck speed. Trigger a reroute check (on-device Valhalla with a high penalty on congested edges, or one HERE truck call) when the ETA delta passes a threshold. 20K segment calls/month is about 650/day, enough for sparse sampling for one driver.
- MapKit's traffic overlay can serve as a visual layer if the app draws its own route polyline on MapKit. Apple's traffic cannot feed ETA, and MKDirections must never be used for truck routing.

### Gaps
- I found no source on `MKDirectionsTransportType` options, and there is no evidence of a truck type. Apple's ETA is assumed car-only.
- Whether TomTom or HERE ToS allow traffic tiles to be drawn on a non-TomTom/HERE basemap (MapLibre or MapKit). Not reviewed.
- No live-traffic feed for Valhalla's `current` speed type at $0 was found.

## Recommendation: primary router and fallback at $0

### Takeaway
Primary: on-device Valhalla via valhalla-mobile, with Ferrostar's `CustomRouteProvider` and MapLibre, and a Michigan tile pack first. It is offline, unlimited and $0, with full per-request truck costing and no server. Fallback and cross-check: HERE Routing v8 truck (5,000 free/month, surveyed restriction data, live traffic) called sparingly. Use TomTom free traffic for ETA blending and incidents. ORS `driving-hgv` (2,000/day) is a secondary free online fallback.

### Cited Findings
- Valhalla's truck parameters and on-device builds — [Valhalla API](https://valhalla.github.io/valhalla/api/route/api-reference/); [valhalla-mobile](https://github.com/Rallista/valhalla-mobile)
- Ferrostar supports Valhalla HTTP, OSRM-format parsing and `CustomRouteProvider` for local route generation, and builds routes from OSRM JSON (`createRouteFromOsrm`). valhalla-mobile can output OSRM format — [Ferrostar route providers](https://stadiamaps.github.io/ferrostar/route-providers.html); [valhalla-mobile](https://github.com/Rallista/valhalla-mobile)
- HERE 0–5,000 free truck routing/month — [HERE developer pricing](https://developer.here.com/pricing)

### Inferences
- OSM truck data gaps are the main safety risk. Cross-checking the Valhalla route against one HERE truck route at trip start (about 1–3 calls per trip) adds surveyed restriction data cheaply. Warn the user whenever the two disagree.
- Avoid GraphHopper, OSRM and Mapbox as primaries: truck support on the free tier is unconfirmed, profiles are baked in at build time, and Mapbox has no truck model.

### Gaps
- No field accuracy comparison (OSM vs HERE truck restrictions in Michigan) was found. A spot check of known low bridges near Muskegon/Grand Rapids would be valuable.

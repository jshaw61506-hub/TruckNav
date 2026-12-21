# Weather, road-condition and terrain/elevation data for a $0, phone-only truck GPS (US, Michigan first)

Researched 2026-12-21. Constraints: $0/month, called directly from the iPhone, personal use, no home server.

## NWS api.weather.gov: alerts along a route, wind data, rules of use

### Takeaway
api.weather.gov is free, keyless, open data that the phone can call directly. It needs a User-Agent header, and its rate limit is not published. For a route, the reliable approach is to sample points along the polyline, map them to NWS zones once through /points, then make one batched /alerts/active call per zone (or a few point calls). Gridpoint data includes windSpeed and windGust for a wind-risk check.

### Cited Findings
- A User-Agent header is required. The documented format is `User-Agent: (myweatherapp.com, contact@myweatherapp.com)`, and contact info lets NWS reach you if a problem is traced to your string — [NWS API docs](https://www.weather.gov/documentation/services-web-api)
- The rate limit is not public. Going over it returns an error, and the client can retry once the limit clears, usually within 5 seconds. Proxies hit the limit more often than direct clients — [NWS API docs](https://www.weather.gov/documentation/services-web-api)
- Caching: the API is "cache-friendly" and expires content based on the information's life cycle. Apps may cache a location's grid, but office/gridX/gridY can change, so /points should be rechecked now and then — [NWS API docs](https://www.weather.gov/documentation/services-web-api)
- Formats are chosen with the Accept header: GeoJSON (`application/geo+json`, the default), JSON-LD (`application/ld+json`), CAP (`application/cap+xml`), plus DWML, OXML and ATOM — [NWS API docs](https://www.weather.gov/documentation/services-web-api)
- Terms: the data is "intended to be open data, free to use for any purpose", with no fees and only rate limits. No formal license is named — [NWS API docs](https://www.weather.gov/documentation/services-web-api)
- Alerts by area: `/alerts/active?area={state}`, for example `area=MI` — [NWS API docs](https://www.weather.gov/documentation/services-web-api)
- Alerts by point: `/alerts/active?point=lat,lon`, which returns active alerts for that exact location however the products were generated. Example: `https://api.weather.gov/alerts/active?point=38.9807,-76.9373` — [NWS alerts web service doc](https://www.weather.gov/documentation/services-web-alerts)
- Alerts by zone: `/alerts/active?zone=MDZ013`. A zone (Z) request does not return county-based products. A county-code (C) request such as `MDC033` returns all county-based alerts plus the zone-based alerts tied to those counties — [NWS alerts web service doc](https://www.weather.gov/documentation/services-web-alerts)
- `/alerts?active=true` is deprecated. Use `/alerts/active` instead — [NWS alerts web service doc](https://www.weather.gov/documentation/services-web-alerts)
- `/points/{lat},{lon}` returns the forecast office, grid coordinates, forecast zone, county and fire-weather zone links. The forecast is at `/gridpoints/{office}/{gridX},{gridY}/forecast` — [NWS alerts/API docs](https://www.weather.gov/documentation/services-web-alerts); [NWS Geolocation PDF](https://www.weather.gov/media/documentation/docs/NWS_Geolocation.pdf)
- Raw gridpoint data (`/gridpoints/{office}/{x},{y}`) includes windSpeed, windGust and windDirection as time series, among many other fields — [nwswx API reference](https://nwswx.readthedocs.io/en/latest/api.html)
- CAP alert messages carry parameters such as `windGust` (for example "80 MPH") that an app can parse for thresholds — [search summary of NWS CAP docs](https://vlab.noaa.gov/web/nws-common-alerting-protocol/cap-documentation)
- The NWS GitHub discussions include an active thread about stale data, "Getting outdated data on fetch(), but current data on browser" (#492, more than 120 comments), which suggests caching layers can serve old responses — [weather-gov/api discussions](https://github.com/weather-gov/api/discussions)

### Wind thresholds for an empty 53' trailer
- No federal FMCSA numeric wind limit was found. 49 CFR 392.14 requires "extreme caution" in hazardous conditions — [PrePass article](https://prepass.com/?p=23744)
- Wyoming DOT closes roads to light, high-profile vehicles when gusts reach 60 mph or more, and posts "light trailer" blow-over advisories at lower speeds. The advisory page now returns 404, so this comes from a search summary — [WYDOT news (search result)](https://dot.state.wy.us/news/light-trailer-advisories-alert-motorists-of-possible-blow-over-risks); WYDOT blow-over research report [RS06219](https://dot.state.wy.us/files/live/sites/wydot/files/shared/Planning/Research/RS06219_Blowover.pdf)
- An industry blog says winds as low as 30–35 mph can tip empty trailers and that gusts over 50 mph call for high alert. This is practitioner guidance, not a regulation — [TruckerGuide blog](https://blog.truckerguideapp.com/post/what-wind-speed-is-dangerous-for-semi-trucks)
- A University of New Brunswick study says the rollover threshold depends on center of gravity, suspension and track width, as well as wind speed — [UNB study](https://www.unb.ca/research/transportation-group/_assets/documents/impact-of-wind-forces-on-heavy-truck-stability.pdf)
- A Michigan law-firm blog (June 2026) gives high-wind tips for semis. It is a secondary source — [Michigan Auto Law](https://www.michiganautolaw.com/blog/2026/06/10/semi-trucks-driving-in-high-winds/)

### Inferences
- Route alert algorithm (phone-only): (1) resample the route polyline about every 5–10 km. (2) Call `/points` for each sample once and cache the result (zones rarely change) to build the set of forecast zone IDs and county codes. (3) Query `/alerts/active?zone=Z1,Z2,...` with a comma-separated list if supported, or fall back to `area=MI` and filter client-side by intersecting alert polygons and `affectedZones` with the route. One `area=MI` call per refresh (for example every 5–10 minutes, honoring Cache-Control/Expires) is probably the cheapest and safest way to stay under the unpublished limit. Multi-state trips need one call per state. The comma-list behavior should be checked against the OpenAPI spec at api.weather.gov/openapi.json.
- Use county (C) codes or point/polygon intersection, not just Z codes, because zone requests miss county-based products. Many convective warnings (Severe Thunderstorm, Tornado) are polygon/county-based, while winter, wind and fog products are zone-based.
- Truck-relevant `event` names to filter on: High Wind Warning, High Wind Watch, Wind Advisory, Winter Storm Warning/Watch, Winter Weather Advisory, Ice Storm Warning, Freezing Rain Advisory (if issued), Blizzard Warning, Lake Effect Snow Warning/Advisory, Dense Fog Advisory, Freezing Fog Advisory, Snow Squall Warning, Severe Thunderstorm Warning, Tornado Warning, Flood/Flash Flood Warning, Extreme Cold Warning. These are standard NWS product names from general knowledge; the exact names should be checked against `/alerts/types`.
- Suggested empty-trailer wind logic, synthesized from the sources above: caution at gusts of 30 mph or more, strong warning at 40–45 mph or more, and a "consider parking" level at 50–60 mph or more (Wyoming's closure level is 60). Also weigh the crosswind component relative to the road heading, computed from gridpoint windDirection and the route bearing.
- The User-Agent header should identify the app generically, for example `(TruckNav personal, <contact>)`. iOS URLSession lets you set it explicitly.

### Gaps
- The exact /alerts/active query parameters (whether `zone` accepts a comma list, `event` filtering, `region`) were not confirmed from the OpenAPI spec, because the Specification tab did not render. Check `https://api.weather.gov/openapi.json`.
- No authoritative (FMCSA/FHWA) gust threshold for empty trailers was found. The values above come from a state DOT (Wyoming) and industry sources.
- The rate limit number is unpublished.

## MDOT MiDrive and Michigan road conditions, incidents, construction, cameras and WZDx

### Takeaway
Michigan has no documented, keyless public API for incidents and construction. MDOT's official channel (RIDE) needs a MiLogin for Business account and lists only a few datasets. The USDOT WZDx registry shows Michigan entries that are inactive or expired, or that need a key. MiDrive's own JSON endpoints (mdotjboss.state.mi.us) exist but are undocumented and of unclear terms. NWS alerts are the dependable free layer, and Michigan incident/construction data should be treated as "best effort".

### Cited Findings
- MDOT publishes ITS data through the MDOT Real-Time Data Exchange (RIDE). Users browse datasets, read documentation and access data through an API. Access requires a MiLogin for Business account; you then search for "MDOT RIDE" under Discover Online Services. The datasets listed are Dynamic Message Sign Status and Truck Parking Availability. The contact is MDOT-ITS-Data@Michigan.gov — [MDOT ITS Data page (via search; direct fetch returned 403)](https://www.michigan.gov/mdot/travel/safety/efforts/its/its-data)
- The USDOT Work Zone Data Feed Registry (data.transportation.gov dataset 69qe-yiui) lists WZDx feeds with URL, version, update frequency and whether a key is needed. Its export shows a "michigandot" entry marked inactive and an "mdot_4" entry marked active, WZDx v4, 5-minute updates, API key required, with sign-up linked from the Michigan ITS data page — [Work Zone Data Feed Registry](https://datahub.transportation.gov/Roadways-and-Bridges/Work-Zone-Data-Feed-Registry/69qe-yiui); [registry KML export](https://data.transportation.gov/api/v3/views/69qe-yiui/export.kml?accessType=DOWNLOAD)
- A 2025–2026 analysis of the registry found a Michigan row with "no URL at all" whose end date passed in June 2025 but was still listed. It also found that all 13 key-requiring feeds refused requests without a key, and that registry entries go stale (wrong URLs, keys required even when the registry said none) — [its-feed.com WZDx analysis](https://its-feed.com/articles/wzdx-work-zone-data-feeds/). This conflicts in part with the registry export's "mdot_4 active" entry; the two may describe different rows.
- WZDx v4.x is the current spec family (v4.2 was the last under the Work Zone Data Working Group). v4.0 added feed types for device data and non-work-zone road restrictions — [USDOT WZDx](https://www.transportation.gov/av/data/wzdx); [WZDx GitHub](https://github.com/usdot-jpo-ode/wzdx/)
- MiDrive camera endpoint example: `https://mdotjboss.state.mi.us/MiDrive/camera/getCameraInformation/2464`. A GitHub issue says the public feed holds about 800 cameras with names, locations and current images. The issue author claims there is no reuse limit, which I could not verify against MDOT terms — [takwerx/cam-depot issue #5](https://github.com/takwerx/cam-depot/issues/5)
- An unofficial community project republishes an MDOT WZDx file through GitHub Pages; I did not check its contents — [matt6681/michdot-wzdx-feed](https://github.com/matt6681/michdot-wzdx-feed)
- Comparison: neighboring 511 systems need developer keys and throttle requests. 511WI allows 10 calls per 60 seconds, and Ohio's OHGO public API offers a WZDx 4.2 work-zone endpoint (key required) — [511WI developer help](https://511wi.gov/developers/help); [OHGO work zones doc](https://publicapi.ohgo.com/docs/work-zones)

### Inferences
- For Michigan on a phone-only, $0 setup, ranked: (1) NWS alerts (official and reliable); (2) a free MDOT RIDE/WZDx key, if MiLogin approval is granted for personal use, with the key stored on the phone (a personal app, so key exposure is acceptable); (3) MiDrive's undocumented JSON (cameras, possibly incidents and construction, inspectable in the browser dev tools on mdotjboss.state.mi.us/MiDrive) as a fragile fallback, with polite polling and graceful failure.
- Seasonal weight restrictions ("frost laws") in Michigan are posted on MDOT's site as notices. I found no machine-readable feed. They likely need a manually updated in-app toggle or a scraped page.
- Ohio (OHGO) and Wisconsin (511WI) keys are free, so they can cover cross-border trips.

### Gaps
- I could not fetch the MDOT ITS page directly (403), so the exact RIDE dataset list, terms and license could not be quoted in full.
- Whether MiDrive exposes incident, construction, road-condition or snowplow JSON endpoints publicly, and under what terms, was not verified.
- I found no Michigan RWIS public API. Iowa Environmental Mesonet (IEM) RWIS/ASOS coverage of Michigan was not researched in this pass. IEM is known to host ASOS/RWIS archives for many states, but that is unverified here.
- Whether the current MDOT WZDx endpoint sends CORS headers or blocks mobile user agents was not tested. CORS matters only for web apps, not native iOS.

## Other free weather sources: Open-Meteo, IEM and RWIS

### Takeaway
Open-Meteo is the easiest way to get wind and gust forecasts along a route. It is keyless, can be called from the phone, and its free tier is generous (10,000 calls/day). It is limited to non-commercial use, which fits a private, ad-free personal app, and requires CC BY 4.0 attribution.

### Cited Findings
- Open-Meteo free tier: 600 calls/minute, 5,000/hour, 10,000/day, 300,000/month, applied per IP and per application. Non-commercial only; private apps without subscriptions or ads qualify. Use requires accepting CC BY 4.0 — [Open-Meteo terms](https://open-meteo.com/en/terms)
- The free API needs no key. `apikey` is only for commercial plans — [Open-Meteo elevation docs](https://open-meteo.com/en/docs/elevation-api)

### Inferences
- Open-Meteo's forecast API accepts comma-separated latitude/longitude lists, as the elevation API does. Asking for `wind_speed_10m,wind_gusts_10m,wind_direction_10m` hourly for 20–50 sampled route points in one request is a cheap way to build a "wind along route by ETA" profile, matching each point's ETA to the hourly value. The exact multi-location limit for the forecast endpoint was not confirmed in this pass.
- Use NWS for official alerts and Open-Meteo for numeric gust profiles; this avoids many NWS /points and /gridpoints calls.

### Gaps
- IEM and RWIS endpoints were not researched in this pass due to tool budget.
- The maximum number of locations per Open-Meteo forecast request was not verified.

## Elevation sources and offline caching

### Takeaway
For phone use, the best free options are: (a) AWS Terrain Tiles (Mapzen/Tilezen "terrarium" PNGs, keyless, downloadable and cacheable offline per zoom level); (b) Valhalla, if it is used as the on-device router, since it can embed elevation in its tiles; (c) online point APIs for spot checks: Open-Meteo elevation (90 m, 100 points per call), OpenTopoData (ned10m at 10 m, but only 1,000 calls/day), and USGS EPQS (3DEP, single points, best accuracy, slow per call).

### Cited Findings
- AWS Terrain Tiles: S3 bucket `elevation-tiles-prod` (us-east-1), with an EU replica `elevation-tiles-prod-eu`. Accessible without an AWS account (`--no-sign-request`). Bare-earth gridded elevation tiles managed by Mapzen/Tilezen (a Linux Foundation project); attribution requirements are in the joerd repo — [AWS Registry: Terrain Tiles](https://registry.opendata.aws/terrain-tiles/); [joerd attribution](https://github.com/tilezen/joerd/blob/master/docs/attribution.md)
- Tile formats: Terrarium PNG and Normal PNG (Web Mercator, 256/260/512/516 px), GeoTIFF (512 px), and Skadi (.hgt, 1°x1° unprojected WGS84). Terrarium decoding: `elevation_m = (R*256 + G + B/256) - 32768` — [joerd formats.md](https://github.com/tilezen/joerd/blob/master/docs/formats.md)
- Open-Meteo Elevation API: `GET https://api.open-meteo.com/v1/elevation?latitude=..&longitude=..`, up to 100 coordinates per request, Copernicus DEM 2021 GLO-90 (90 m). Attribute Copernicus and Open-Meteo — [Open-Meteo elevation docs](https://open-meteo.com/en/docs/elevation-api)
- OpenTopoData public API: at most 100 locations per request, 1 call per second, 1,000 calls per day. Datasets include `ned10m` (about 10 m, USGS, CONUS/HI/parts of AK), `srtm30m` and `mapzen` (about 30 m, global). Endpoint `/v1/{dataset}?locations=lat,lon|...`; it accepts Google encoded polyline and has a configurable interpolation algorithm — [OpenTopoData](https://www.opentopodata.org/)
- USGS EPQS: `https://epqs.nationalmap.gov/v1/json?x={lon}&y={lat}&wkid=4326&units=Meters`. It returns JSON with a `value` field, interpolated from the 3DEP dynamic elevation service. USGS reports 0.53 m RMSE overall accuracy for 3DEP seamless DEMs. The URL/API has changed at least once in the past — [EPQS docs](https://epqs.nationalmap.gov/v1/docs); [USGS FAQ on EPQS accuracy](https://usgs.gov/faqs/how-accurate-are-elevations-generated-elevation-point-query-service-national-map); [MazamaLocationUtils source](https://rdrr.io/cran/MazamaLocationUtils/src/R/location_getSingleElevation_USGS.R); [Geo::WebService::Elevation::USGS](https://metacpan.org/pod/Geo::WebService::Elevation::USGS)
- USGS also offers a 3DEP ImageServer — [3DEPElevation ImageServer](https://elevation.nationalmap.gov/arcgis/rest/services/3DEPElevation/ImageServer)

### Inferences
- Offline on the phone: terrarium tiles at z12 (about 38 m per pixel at the equator, about 28 m at Michigan's ~43°N latitude) or z13 (about 14 m) are a good fit for road grade. Michigan (about 250,000 km² including land) at z12 is roughly 3,000–4,000 tiles; at an estimated 50–150 KB per PNG that is about 0.2–0.6 GB. At z13 it would be about 4x that. These are my estimates and have not been measured.
- An alternative is to precompute grade per road segment on the PC (one-time, free) and ship it in the app's routing data, which is the smallest on phone. That uses a PC for a build step, not a running server, so it stays within the "no home server" constraint.
- Valhalla's elevation tiles (Skadi/SRTM .hgt, 1°x1°, about 25 MB each uncompressed at 1 arc-second) can be bundled for on-device Valhalla. Michigan's Lower Peninsula plus the UP span about 30–35 one-degree cells, so roughly 0.5–0.9 GB uncompressed, less gzipped. This is my estimate and should be verified.
- Point APIs (Open-Meteo or OpenTopoData) suit a one-route-at-a-time online check: a 500 km route sampled every 30 m is about 16,700 points, or 167 Open-Meteo calls. That is within the free limits but slow, and over OpenTopoData's daily cap. Sampling every 100 m is about 50 calls.

### Gaps
- The Valhalla `/height` API reference page redirected and was not read. Its parameters (shape, encoded_polyline, resample_distance, range) and how `elevation_interval` works on routes come from general knowledge and should be checked in the Valhalla docs.
- Terrain Tiles URL templates and max zoom were not quoted from the source. They are commonly `https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png`, max z15, but this is unverified here.
- The EPQS rate limit and batching ability were not found.
- Actual tile sizes for Michigan were not measured.

## Computing road grade from a DEM and steep-grade or long-descent thresholds

### Takeaway
Compute grade from a DEM sampled at about 10–30 m along the road, smoothed over 100–300 m, with bridges and tunnels masked. Flag climbs using the AASHTO "critical length of grade" idea (a 200 lb/hp loaded truck losing 10 mph). Flag descents using the FHWA Grade Severity Rating System (GSRS), which predicts brake temperature from grade, length, weight and speed.

### Cited Findings
- AASHTO critical length of grade: the maximum length of an ascending grade a loaded truck can climb without an "unreasonable" speed loss, commonly 10 mph, using a 200 lb/hp design truck with 70 mph entering speed (TxDOT reproduces the chart as Figure 4-4) — [TxDOT Roadway Design Manual 4.8.1](https://www.txdot.gov/manuals/des/rdw/chapter-4--basic-design-criteria/4-8-vertical-alignment/4-8-1-grades.html)
- A 1994 AASHTO excerpt recommends a 15 km/h (about 10 mph) speed-reduction criterion as the general guide, based on how crash rates rise with speed differential — [U. Idaho NIATT excerpt of AASHTO 1994](https://www.webpages.uidaho.edu/niatt_labmanual/Chapters/geometricdesign/professionalpractice/AscendingGrades.htm)
- The 200 lb/hp (120 kg/kW) truck has been the design basis since the 2001 Green Book; NCHRP discusses it — [NCHRP Report (NAP 23379)](https://nap.nationalacademies.org/read/23379/chapter/14)
- Tennessee's design guidelines give an example critical length of 1,200 ft for a 10 mph reduction; the grade for that example was not given in the excerpt — [TDOT IB 11-13](https://www.tdot.tn.gov/PublicDocuments/DesignDivision/assistant_engineer_design/design/DGpdf/IB_11_13.pdf)
- TxDOT maximum grade guidance: rural freeways 3–4% in level terrain and 4–5% in rolling terrain depending on design speed. Where truck traffic is over 10%, it recommends at most 5% (level) and 6% (rolling) — [TxDOT 4.8.1](https://www.txdot.gov/manuals/des/rdw/chapter-4--basic-design-criteria/4-8-vertical-alignment/4-8-1-grades.html)
- GSRS: an FHWA technique to reduce truck downgrade crashes. It prescribes descent speeds from gross weight and grade severity, used with weight-specific speed (WSS) signs. The core is a model predicting brake temperature during descent, with inputs for grade length and steepness, gross weight, speed, non-brake retarding forces and heat dissipation — [FHWA GSRS report (ROSA P dot/30251)](https://rosap.ntl.bts.gov/view/dot/30251/dot_30251_DS1.pdf); [WYDOT GSRS report RS09126](https://www.dot.state.wy.us/files/live/sites/wydot/files/shared/Planning/Research/RS09126%20GSRS.pdf)
- The original 1980 feasibility study defined Grade Severity Ratings 1–10 and prescribed safe downgrade speeds for 80,000 lb combinations by grade geometry — [SWOV: Feasibility of a Grade Severity Rating System](https://swov.nl/en/publicatie/feasibility-grade-severity-rating-system); [SAE 811263](https://saemobilus.sae.org/content/811263)
- Wyoming DOT found the 1981 GSRS outdated and conservative. The updated model allows higher safe descent speeds (newer trucks, engine brakes, disc brakes) — [WYDOT GSRS Phase 2](https://dot.state.wy.us/files/live/sites/wydot/files/shared/Planning/Research/RS08220%20GSRS%20Phase%202.pdf); [SAE 02-13-01-0005](https://saemobilus.sae.org/content/02-13-01-0005/); [SAE drum vs disc](https://saemobilus.sae.org/articles/comparing-grade-severity-rating-system-models-trucks-fitted-with-drum-brakes-versus-disc-brakes-09-11-01-0005)
- WSS signs reduced mean speeds at two of three high-severity test sites, and FHWA (1989) concluded that GSRS-WSS could reduce runaway-truck problems — [ROSA P dot/30251](https://rosap.ntl.bts.gov/view/dot/30251/dot_30251_DS1.pdf)

### Inferences
- Grade algorithm: resample the road geometry to a fixed step (DEM resolution or coarser: 10 m for 3DEP 1/3", about 30 m for terrarium z12–z13). Read elevations with bilinear interpolation. Apply a median filter (to kill spikes), then a moving average or Savitzky–Golay filter over about 100–200 m. Compute grade = Δh/Δd over 100–200 m windows. Merge consecutive same-sign segments into "grades" with length and average and maximum grade.
- Bridges and tunnels: bare-earth DEMs show the valley or ridge, not the deck, so mask OSM ways tagged `bridge=*` or `tunnel=*` and linearly interpolate elevation between their endpoints. Also clamp physically impossible grades (more than about 12% on interstates) as artifacts.
- Suggested app thresholds (heuristics, not standards): "Steep grade" when average grade is 5% or more over 0.5 mile or more, or 6% or more over any length above about 1,000 ft. "Long descent" when 4% or more over 2 miles or more, or when total descent exceeds about 1,000 ft. Optionally run a simplified GSRS brake-temperature model per descent for an 80,000 lb truck and display the recommended maximum speed. For uphill, flag where a 200 lb/hp truck would lose 10 mph or more (AASHTO criterion) as "slow climb, expect crawl speed".
- Michigan context: Lower Michigan grades are mostly gentle. The relevant hills are in the Upper Peninsula and northern Lower Peninsula (for example near Mackinac and the Porcupine Mountains area). MDOT posts truck-warning signs on a few. Grade warnings matter more on trips outside Michigan (Appalachians and the West).

### Gaps
- The GSRS PDFs are scanned images and could not be text-extracted, so the exact brake temperature limit (often cited as about 500°F) and equations are not quoted here. The FHWA reports (FHWA-RD-79-116/117, 1981) or WYDOT RS09126 would need to be read with OCR.
- The full AASHTO critical length table (length per grade %) was not obtained; it is in Green Book Figure 3-21 (2018 edition) or TxDOT Figure 4-4 (an image).
- No standard "steep grade warning" threshold (for example the MUTCD W7-1 hill sign criteria) was retrieved in this pass. MUTCD Section 2C.16 has a grade/length table for the Hill sign that should be checked.

## Grade effects on heavy-truck fuel use and speed (for ETA and fuel estimates)

### Takeaway
NREL found that road grade accounts for 1–9% of commercial-vehicle fuel use on average and up to 40% on selected routes. No clean "percent fuel per 1% grade" coefficient was found. A physics-based model (rolling resistance plus aerodynamic drag plus m·g·grade) is the defensible way to estimate fuel and climb speed.

### Cited Findings
- NREL (2015, NREL/CP-5400-64544, SAE 2015-01-2739) simulated commercial vehicles on real Fleet DNA drive cycles with and without grade. Grade was responsible for 1–9% of fuel use on average and up to 40% on select routes. Non-hybrid trucks cannot recapture energy on descents and lose it to friction braking — [NREL 64544](https://www.nrel.gov/docs/fy16osti/64544.pdf); [OSTI record](https://www.osti.gov/biblio/1225928)
- For light-duty vehicles, NREL (2014) found grade responsible for 1–3% of fuel use on average. Many uphill trips used 15–40% more fuel and many downhill trips 10–35% less than flat equivalents — [NREL news 2014](https://www.nrel.gov/news/program/2014/10332.html); [NREL fact sheet (OSTI 1129250)](https://www.osti.gov/biblio/1129250)
- ORNL/TM-2011/471, "Effect of Weight and Roadway Grade on the Fuel Economy of Class-8 Freight Trucks", is the main US field study on this. The PDF could not be text-extracted in this pass — [ORNL Pub33386](https://info.ornl.gov/sites/publications/Files/Pub33386.pdf)
- AASHTO's speed-on-grade curves for a 200 lb/hp truck are the standard way to predict climb speed (crawl speed) — [TxDOT 4.8.1](https://www.txdot.gov/manuals/des/rdw/chapter-4--basic-design-criteria/4-8-vertical-alignment/4-8-1-grades.html); [TRID: Truck speed profile models for critical length of grade](https://trid.trb.org/View/662208)

### Inferences
- Physics model for the app: tractive power P = v·(m·g·(Crr·cosθ + sinθ) + ½·ρ·CdA·v²). For an 80,000 lb (36,287 kg) rig: Crr ≈ 0.006, CdA ≈ 6 m². Fuel ≈ P / (η_engine ≈ 0.40 × diesel ≈ 10 kWh/L), with a floor at idle or motoring fuel on descents (Jake brake: near-zero fuel). Climb speed can be capped by max power (about 300–375 kW for typical Class 8) solved for v. These parameter values are typical engineering assumptions, not taken from the sources above, and should be calibrated against the user's actual mpg.
- Rough sense of scale from that physics: on a 1% grade at 60 mph, the grade force for 80,000 lb (about 3.6 kN) roughly equals rolling resistance plus aero drag at cruise (about 2.1 kN rolling and 2.5 kN aero), so fuel rate on a sustained 1% climb is roughly 1.6–1.8x flat. A loaded 200 lb/hp truck slows to crawl speed (about 30–40 mph) on sustained 4–6% grades. These are derived estimates, not cited figures.
- For ETA: use the climb-speed solution on long upgrades and the GSRS/heuristic descent speed on long downgrades, instead of the posted speed.

### Gaps
- No published per-percent-grade fuel coefficient for Class 8 trucks was retrieved. The ORNL TM-2011/471 report would need OCR or text extraction.
- No Michigan-specific truck fuel or grade data was found.

# Cloud builds put a free truck GPS on iPhone

You can build a personal, truck-safe iPhone GPS for $0 a month, with no Mac and no home server. Here is how. Apple's own Xcode builds the app on **free GitHub Actions macOS machines** (free with no minute cap if the project is public). **SideStore** signs the app with a free Apple ID and refreshes it on the phone every 7 days, so the PC is needed only once, for setup. The app itself routes the truck **on the phone, offline**, using the open-source **Valhalla** engine. Valhalla's default truck settings already match your rig almost exactly: 4.11 m tall, 5 axles, hazmat on or off. **Ferrostar** provides turn-by-turn guidance and **MapLibre** with OpenFreeMap provides the map. Neither costs anything or needs a key. The weak spot is the data, not the software. Every free router depends on OpenStreetMap (OSM), and when OSM is missing a bridge height, the router will send you under that bridge. That is why the plan adds several safety layers. Federal bridge-clearance records (the NBI) fill in heights OSM lacks. Any bridge with no known height is flagged, and the most restrictive value from any source always wins. Your own height gets a default **+3 inch** safety buffer, which you can change. **HERE's free 5,000 truck routes a month** serve as a second opinion from professionally surveyed data. TomTom's free tier supplies live traffic, and the National Weather Service supplies weather alerts for free. Some things don't fit the constraints. **CarPlay is not feasible** on a free Apple ID. Push notifications are unavailable, and the 7-day re-signing is a weekly chore you can't avoid. Several pieces still need hands-on testing before you can trust them, including Live Activities on a free account and sideloading on iOS 26.5.

## Building the app without a Mac works through rented Apple hardware

Apple only lets its iPhone toolkit (Xcode and the iOS SDK) run on Apple computers, so the trick is to borrow one in the cloud for free. **GitHub Actions gives free standard macOS build machines to public repositories, and they don't count against any allowance** ([GitHub Docs](https://docs.github.com/en/billing/concepts/product-billing/github-actions)). The `macos-26` machine went generally available in February 2026 ([GitHub changelog](https://github.blog/changelog/2026-02-26-macos-26-is-now-generally-available-for-github-hosted-runners/)). It defaulted to Xcode 26.6 as of July 2026, with Xcode 27 in preview ([runner-images](https://github.com/actions/runner-images/issues/14344)). The build turns code signing off with `CODE_SIGNING_ALLOWED=NO`, which Apple's forums confirm works on GitHub Actions ([Apple Forums 756119](https://developer.apple.com/forums/thread/756119)). It then packs the app into an unsigned `.ipa` file that a sideloading tool signs later ([DEV Community](https://dev.to/oivoodoo/build-unsigned-ios-ipa-to-install-via-sideloadly-236f)). Your Apple ID password never goes into the cloud build.

The catch with a public repository is that **anyone can read the code**. That is harmless for a personal app, but your HERE, TomTom or MDOT keys must never be written into the code. Type them into the app's settings on the phone instead. If you want the code private, a free GitHub account gets a **$12/month Actions allowance**. macOS time costs $0.062 a minute, so that buys about 190 build minutes, or roughly 10 to 20 builds a month ([GitHub Docs](https://docs.github.com/en/billing/concepts/product-billing/github-actions)). **Codemagic adds 500 free macOS minutes a month** on a personal account ([Codemagic](https://docs.codemagic.io/billing/pricing/)). Bitrise Hobby also offers 500 minutes but needs a card check ([Bitrise](https://bitrise.io/hobby-plan)). Apple's own **Xcode Cloud requires the paid program**, so it is out ([Apple](https://developer.apple.com/xcode-cloud/get-started)).

The alternative is **xtool**, which builds iPhone apps on Linux or Windows (through WSL) ([xtool](https://raw.githubusercontent.com/xtool-org/xtool/HEAD/README.md)). It requires you to download Xcode and pull Apple's SDK out of it. **Apple's Xcode license only allows that SDK on Apple-branded hardware** ([Apple Xcode SLA](https://apple.com.cn/legal/sla/docs/xcode.pdf)), and commenters on the Swift forums warned that this puts your Apple account at risk ([Swift Forums](https://forums.swift.org/t/xtool-cross-platform-xcode-replacement-build-ios-apps-on-linux-and-more/79803)). xtool also lacked asset catalogs at launch, and its extension support is newer. It makes a handy test tool, but don't use it as your main build.

Installing the app is the second half of the job. **Free Apple IDs are limited to 3 sideloaded apps per device, 10 App IDs per 7 days, and apps that expire after 7 days** ([Sideloadly FAQ](https://sideloadly.io/faq); [Apple](https://developer.apple.com/support/compare-memberships/)). Sideloadly on Windows can refresh apps automatically, but only when the PC is on the same Wi-Fi ([Sideloadly FAQ](https://sideloadly.io/faq)). That breaks the "no PC running" rule. **SideStore needs a computer only once**, for setup through its iloader installer. After that it refreshes on the phone over Wi-Fi, which requires iOS 15+, a passcode, and its LocalDevVPN switched on ([SideStore docs](https://docs.sidestore.io/docs/installation/prerequisites)). You must refresh on Wi-Fi before day 7, at home or on truck-stop Wi-Fi. If you miss it, the app won't open until you refresh. SideStore uses one of the three app slots, the GPS app uses another, and a Lock Screen widget would likely need its own App ID. **Developer Mode** must be turned on at Settings > Privacy & Security, and the switch often appears only after the first development app is installed ([Sideloadly FAQ](https://sideloadly.io/faq); [AppleVis](https://www.applevis.com/forum/app-development-programming/free-developer-account-trying-put-iphone-developer-mode-crickets)). Guides from 2026 report SideStore working through about iOS 26.4, sometimes only with nightly builds ([iphonesoft.fr](https://iphonesoft.fr/2026/03/11/guide-ios-26-installer-sidestore-livecontainer-sideloader-apps-jailbreak)). An October 2026 Apple forum thread reports a free-account app on **iOS 26.5 failing with "Unable to Verify App"**, with no fix yet ([Apple Forums 851228](https://developer.apple.com/forums/thread/851228)). Hold off on iOS updates until the SideStore community confirms they work. Use a **secondary Apple ID** for signing, because these tools handle your Apple ID login ([ipswdl](https://ipswdl.com/blog/post/how-to-install-sidestore-livecontainer-on-ios-26)).

## On-phone Valhalla is the only $0 truck router that needs no server

Valhalla has the most complete free truck model. You can set **height, width, length, weight, axle load, axle count and hazmat** on every route request. Its defaults are 4.11 m, 2.6 m, 21.64 m, 21.77 t, 9.07 t, 5 axles and hazmat off ([Valhalla API](https://valhalla.github.io/valhalla/api/route/api-reference/)). For your truck, the settings work out to:

- **Height:** 13'6" plus the 3 in buffer is 13'9", or about **4.19 m**.
- **Width:** 2.59 m.
- **Length:** 72 ft, or 21.95 m.
- **Weight:** 80,000 lb, or 36.29 t.

Valhalla takes only a single axle-load figure, so it **cannot model US tandem-group limits exactly**. A `use_truck_route` setting near 1 makes it strongly prefer roads tagged as truck routes, and roads tagged "no trucks" stay effectively forbidden by default ([Valhalla API](https://valhalla.github.io/valhalla/api/route/api-reference/)). The **valhalla-mobile** package (MIT license) runs Valhalla inside an iPhone app against map tiles stored on the phone, and it can output exactly the format Ferrostar reads ([valhalla-mobile](https://github.com/Rallista/valhalla-mobile)). Building that package needs a Mac, so it gets built on the same GitHub macOS machine. Valhalla's maintainers describe this exact on-phone pairing with Ferrostar ([Valhalla #4746](https://github.com/valhalla/valhalla/discussions/4746)).

The table compares the other options.

| Option | Truck parameters | Free limit | Offline / no server | Personal-use fit |
|---|---|---|---|---|
| **Valhalla on-device** | Full (size, weight, axles, hazmat) | Unlimited | Yes | Primary choice |
| **HERE Routing v8 truck** | Full, plus axle *groups*, tunnel categories, live traffic, time-based restrictions | **5,000 truck routes/month** ([HERE pricing](https://developer.here.com/pricing)) | No (online) | Best cross-check; surveyed data |
| **TomTom Routing** | Weight, axle weight, axles, size, US hazmat classes ([TomTom](https://docs.tomtom.com/routing-api/documentation/routing/calculate-route/)) | 20K routes/month, no card ([TomTom pricing](https://docs.tomtom.com/pricing)) | No | Truck inclusion on free tier unconfirmed |
| **openrouteservice driving-hgv** | Height/weight/width only where OSM has tags | 2,000/day, 40/min ([ORS](https://openrouteservice.org/restrictions/)) | No | Secondary free fallback |
| **GraphHopper hosted** | Custom models, but flexible mode disabled on free plan | 500 credits/day, non-commercial ([GraphHopper](https://www.graphhopper.com/pricing/)) | No | Truck profile on free plan unconfirmed |
| **Stadia (hosted Valhalla)** | Truck costing not mentioned | 200K credits/month, non-commercial ([Stadia](https://stadiamaps.com/pricing/)) | No | Unconfirmed |
| **OSRM** | Baked in at build time; hazmat on/off needs two graphs ([OSRM-talk](https://lists.openstreetmap.org/pipermail/osrm-talk/2015-July/000883.html)) | Self-host only | No iOS build | Weakest |
| **Mapbox** | Only max height/width/weight, no truck profile ([Mapbox](https://docs.mapbox.com/api/navigation/directions.md)) | Free tier | No | Not legally sufficient |
| **Google truck routing** | Full, launched Aug 2026 ([FreightWaves](https://www.freightwaves.com/news/google-maps-just-launched-truck-aware-routing-that-knows-about-low-bridges-and-weight-limits-here-is-what-it-means-and-what-it-does-not)) | Enterprise tier, ~1,000 free events/month ([Google](https://developers.google.com/maps/documentation/routes/usage-and-billing)) | No | Poor fit |

HERE's 5,000 free truck routes a month come to about 160 a day. Calling HERE one to three times per trip, at the start and after major reroutes, adds **surveyed restriction data** that OSM-based routers lack. When HERE's route and Valhalla's route disagree, the app should tell you. HERE's truck API also handles weight per axle group (for example, single 12,000 kg and tandem 16,000 kg) and US tunnel categories B through E ([HERE truck docs](https://docs.here.com/routing/docs/routing-v8-truck-routing)). HERE updated its commercial terms on July 1, 2026, and those terms haven't been checked yet ([HERE terms](https://www.here.com/pricing/commercial-terms)).

### Government data fills the gaps OSM leaves

The **STAA National Network** is the federal network where states must allow standard tractor-trailers, under 23 CFR 658 ([FHWA](https://ops.fhwa.dot.gov/Freight/infrastructure/nfn/rptc/cp23hwyfreight/iii_ch11.htm)). It is available as free GIS data, but that file dates from **December 2020** and is explicitly **not official or valid for enforcement** ([data.gov](https://catalog.data.gov/dataset/national-network)). The National Highway Freight Network files are updated each year ([data.gov NHFN](https://catalog.data.gov/dataset/national-highway-freight-network-nhfn)). Michigan does better. **MDOT's Truck Operators Map is a public ArcGIS layer that exports GeoJSON** and separates all-season routes from seasonal ones, though it returns at most 2,000 records per request, so downloads have to be paged ([MDOT GIS](https://mdotgis.state.mi.us/arcgis/rest/services/DataAccess/TruckOperatorRouteMap/MapServer/0)). MDOT itself warns that some of its open data may be incomplete or outdated ([MDOT Open Data](https://michigan.gov/mdot/business/open-data)).

**Frost laws have no machine-readable feed.** MDOT sets the dates from measured frost depth and announces them by press release. The 2026 season ended on state trunklines at **7 a.m. May 15, 2026** ([MDOT](https://www.michigan.gov/mdot/news-outreach/pressreleases/2026/05/13/mdot-lifting-all-remaining-spring-weight-restrictions-friday-may-15.)). The closest thing to structured data is MDOT's yearly bulletin web app ([MDOT SWB](https://mdotjboss.state.mi.us/APSWB/printSpringWeight.htm?year=2026)). County road commissions run their own restrictions. **Muskegon County's took effect at 6 a.m. Feb. 16, 2026** on every county road not designated all-season ([Fruitland Twp](https://fruitlandmi.gov/wp-content/uploads/2026/02/E-News-02-12-2026.pdf)), although one local paper gave an earlier January date ([Oceana County Press](https://oceanacountypress.com/2026/01/07/seasonal-weight-and-speed-restrictions-go-into-effect-thursday)). During restrictions, **axle loads drop 35% and trucks are held to 35 mph**, and state law backs the speed cap ([MCL 257.627](https://www.legislature.mi.gov/Laws/MCL?objectName=mcl-257-627)). The practical answer is a "frost law on/off" switch for each agency that you flip when MDOT or the county announces a change. While it is on, the app applies the cuts to every road not marked all-season.

The **City of Muskegon's traffic code (Chapter 92)** limits commercial-vehicle parking to 2 hours, bars it from residential areas, and bans parking unhooked trailers on streets. In the parts that could be read, it contains no truck-route, weight or height rules ([Muskegon Ch. 92](https://www.muskegon-mi.gov/documents/view/5/3093/)). Norton Shores, Muskegon Heights and county codes weren't searched. Local bans usually appear as "No Trucks" signs rather than street lists, so **a personal override layer, where you mark a street as banned and it stays banned**, is the most reliable local source.

### Most restrictive wins, and "unknown" never means "unlimited"

The merge rule is simple. For every road segment, the app collects height, weight, length, width, truck access and hazmat values from OSM, the NBI, MDOT, HERE and your own reports. It always **takes the lowest credible number**, and if any credible source says "no trucks," the road is closed to you. OSM's own guidance says a road's height tag should be the lower of the signed and physical clearance ([OSM maxheight](https://wiki.openstreetmap.org/wiki/Key:maxheight)), so this matches how mappers already think. Your personal overrides beat everything. One exception is that a recent OSM edit can replace an older NBI value on a rebuilt bridge. The app should show where each restriction came from and how old it is. Drivers' biggest complaints, such as Trucker Path inventing a low bridge on I-95 in New York, come from stale data the driver can't check ([TheTruckersReport](https://www.thetruckersreport.com/truckingindustryforum/posts/13110467)).

OSM tags need careful reading. A bare number means metres, feet and inches are written `13'6"`, and the data contains common errors such as `3.8m`, `7 ft`, comma decimals and multiple values in one tag ([OSM maxheight](https://wiki.openstreetmap.org/wiki/Key:maxheight)). **A missing tag is ambiguous.** It can mean no limit or simply "nobody mapped it." Truck tags vary too. Roads can be marked `hgv=designated`, `no`, `destination` or `delivery`, and conditional weight limits exist ([OSM hgv](https://wiki.openstreetmap.org/wiki/Key:hgv)). The wiki also says plain `maxweight` tags were scheduled to be replaced by `maxweightrating` in July 2026, and the router's tag reading has to be checked against that change ([OSM proposal](https://wiki.openstreetmap.org/wiki/Special:PermanentLink/2124069)).

## Bridges with no listed height get treated as hazards, not open roads

The **National Bridge Inventory (NBI)** is the main free national source of measured clearances, including the clearance *under* a bridge (Item 54). The 2025 file is a **56 MB download with 624,193 records**, including the records for roads that pass under bridges ([FHWA NBI 2025](https://www.fhwa.dot.gov/Bridge/nbi/ascii2025.cfm)). It is moving to a new format (SNBI), where the under-clearance becomes item B.H.13 ([NJTA](https://www.njta.gov/document/attachment-2022-20/); [FHWA SNBI](https://www.fhwa.dot.gov/bridge/snbi/snbi_march_2022_publication.pdf)). NBI clearances are measured over a 10 ft lane width and **exclude shoulders**, so the NBI number isn't always the lowest point across the whole road ([NJTA](https://www.njta.gov/document/attachment-2025-1-0/)). NBI coordinates mark the bridge, not the road under it. Each bridge therefore has to be matched to the OSM road that passes beneath it, using distance plus road-name matching. That is a one-time data-preparation job, not a server. The federal rail crossing inventory (FRA Form 71) is public, but its grade-separated records only require basic fields, so expect its clearance data to be sparse ([FRA F 6180.71](https://railroads.dot.gov/sites/fra.dot.gov/files/2021-07/FRA%20F%206180.71.pdf)). It is mainly useful for listing rail-over-road spots that need checking.

Your buffer matters in a specific way. **MDOT says the minimum legal height of any Michigan bridge is 13'6"** ([The Trucker](https://www.thetrucker.com/trucking-news/the-nation/michigan-dot-reminds-drivers-to-know-their-load-keep-it-secured)), which is exactly your truck's height. On paper, then, a bridge with no posted height should just clear you, with **zero margin**. Repaving, snow and ice, and suspension bounce all eat into that. With your +3 inch buffer, your working height is 13'9", taller than the legal minimum, so every bridge with an unknown height deserves suspicion. The recommended rule:

- A road under a bridge with no clearance from any source is marked **"unknown clearance."**
- The router **avoids it when a reasonable truck-legal alternative exists**, and otherwise allows it with a loud approach warning that you confirm.
- OSM's `below_default` and `no_indications` values, and multi-value tags, get the same treatment.
- Older NBI measurements and recently repaved roads deserve extra margin.

Buffers of 3 to 6 inches are common practice, and you chose **3 inches**, which you can raise. That range is a design rule of thumb: no published standard for GPS clearance buffers was found. The app should also warn about every low clearance ahead, **even off your route**, so a missed turn still gets a warning.

Real test cases are close by. On August 26, 2025, a semi hit the **146th Avenue overpass over southbound US-131 in Dorr Township, posted at 14'2"**, and destroyed three beams ([WGVU](https://www.wgvunews.org/news/2025-08-27/section-of-southbound-us-131-closed-after-semi-hits-overpass-in-dorr-township)). No verified low clearance in Muskegon itself turned up. The way to find them is to filter the NBI for Muskegon County (state 26, county 121) for under-clearances below 14'6", then check the results on street view. Nationally, FMCSA-cited research puts bridge strikes at about **6,000 a year** ([Highways.Today](https://highways.today/2026/07/09/low-bridge-alerts-gps-app/)). In New York, **81% of parkway strikes were tied to GPS routing**, mostly car GPS ([phys.org](https://phys.org/news/2009-10-ny-state-wayward-truckers.pdf)).

## Live traffic and weather come free, but Michigan road data is patchy

**TomTom's free tier includes 200,000 traffic tiles, 2,500 incident calls and 20,000 traffic-speed segment calls a month, with no credit card** ([TomTom pricing](https://docs.tomtom.com/pricing)). HERE adds 30,000 free traffic tiles, and its truck routes already account for live and historical traffic ([HERE pricing](https://developer.here.com/pricing)). Valhalla only uses live speeds if they are built into its tiles, and no free feed for that exists ([Valhalla API](https://valhalla.github.io/valhalla/api/route/api-reference/)). The workable method:

1. Sample TomTom's current speed against its normal speed every few miles along the Valhalla route.
2. Stretch each stretch's travel time by how slow it is, capped at truck speed.
3. When the ETA jumps past a set amount, check for a reroute, either with on-phone Valhalla avoiding the slow roads or with one HERE truck call.

20,000 segment calls is about 650 a day, enough for a single driver. Apple's MapKit can display Apple's traffic layer, but you can't feed Apple's traffic into your own ETA ([Apple MKStandardMapConfiguration](https://developer.apple.com/documentation/mapkit/mkstandardmapconfiguration.md)). Whether TomTom and HERE allow their traffic to be drawn on a non-TomTom/HERE map hasn't been checked.

The **National Weather Service API is free, keyless open data** that the phone can call directly. It requires an identifying User-Agent header and doesn't publish its rate limit ([NWS API](https://www.weather.gov/documentation/services-web-api)). Alerts can be fetched by state (`area=MI`), by point or by zone. **Zone requests miss county-based warnings** such as tornado and severe thunderstorm warnings, so the app should check by county or by alert outline ([NWS alerts](https://www.weather.gov/documentation/services-web-alerts)). The cheapest safe approach is one statewide call every 5 to 10 minutes, filtered against your route. NWS grid data includes wind speed, gusts and direction, and **Open-Meteo gives keyless forecasts for 10,000 calls a day** for non-commercial apps, with attribution required ([Open-Meteo terms](https://open-meteo.com/en/terms)). No federal wind limit for empty trailers exists. Wyoming closes roads to light high-profile vehicles at **60 mph gusts** ([WYDOT](https://dot.state.wy.us/news/light-trailer-advisories-alert-motorists-of-possible-blow-over-risks)), and industry guidance says empty trailers can tip at 30 to 35 mph ([TruckerGuide](https://blog.truckerguideapp.com/post/what-wind-speed-is-dangerous-for-semi-trucks)). That suggests three warning levels:

- Caution at about 30 mph gusts.
- A strong warning at 40 to 45 mph.
- "Consider parking" at 50 to 60 mph, adjusted for wind blowing across your direction of travel.

**MDOT MiDrive has no documented, keyless public API.** MDOT's official data service, RIDE, requires a MiLogin for Business account and lists only message signs and truck parking ([MDOT ITS data](https://www.michigan.gov/mdot/travel/safety/efforts/its/its-data)). The federal work-zone registry shows one Michigan feed as active but needing a key, and others as inactive ([USDOT WZDx registry](https://datahub.transportation.gov/Roadways-and-Bridges/Work-Zone-Data-Feed-Registry/69qe-yiui)). An independent review found stale Michigan entries ([its-feed.com](https://its-feed.com/articles/wzdx-work-zone-data-feeds/)). MiDrive's camera data is reachable at undocumented addresses with unclear terms of use ([cam-depot #5](https://github.com/takwerx/cam-depot/issues/5)). The honest ranking is: NWS first, a free MDOT key if MiLogin approves personal use second, and MiDrive's unofficial data only as a fragile extra. Ohio's OHGO and Wisconsin's 511WI offer free keys for trips across the border ([OHGO](https://publicapi.ohgo.com/docs/work-zones); [511WI](https://511wi.gov/developers/help)). Live truck parking comes from state TPIMS feeds. Michigan's requires registration, while Illinois, Indiana, Kentucky, Minnesota and Ohio publish open links ([TPIMS](https://transportal.cee.wisc.edu/tpims/parking-data-devs.html)).

## Grade warnings matter more outside Michigan than at home

Free elevation data is plentiful. **AWS Terrain Tiles** can be downloaded without an account and stored on the phone ([AWS Registry](https://registry.opendata.aws/terrain-tiles/)). Valhalla can build elevation into its own tiles. For spot checks there are three online sources:

- **Open-Meteo:** 90 m resolution, 100 points per call ([Open-Meteo](https://open-meteo.com/en/docs/elevation-api)).
- **OpenTopoData:** USGS 10 m data, but capped at 1,000 calls a day ([OpenTopoData](https://www.opentopodata.org/)).
- **USGS EPQS:** 3DEP data at 0.53 m accuracy, one point per call ([USGS](https://usgs.gov/faqs/how-accurate-are-elevations-generated-elevation-point-query-service-national-map)).

Grade comes from sampling elevation every 10 to 30 m along the road and smoothing it over 100 to 300 m. Bridges and tunnels have to be skipped, because ground-level elevation data shows the valley under a bridge, not the deck.

Two engineering standards set sensible warnings. On climbs, AASHTO's design truck (200 lb per horsepower) defines a "critical" grade as one long enough to slow a loaded truck by **10 mph** ([TxDOT 4.8.1](https://www.txdot.gov/manuals/des/rdw/chapter-4--basic-design-criteria/4-8-vertical-alignment/4-8-1-grades.html)). On descents, FHWA's **Grade Severity Rating System** predicts brake heating from grade, length, weight and speed to set safe descent speeds for 80,000 lb trucks ([FHWA GSRS](https://rosap.ntl.bts.gov/view/dot/30251/dot_30251_DS1.pdf)). Wyoming found the original 1981 model outdated and too cautious for modern brakes ([WYDOT](https://dot.state.wy.us/files/live/sites/wydot/files/shared/Planning/Research/RS08220%20GSRS%20Phase%202.pdf)). Practical thresholds, which are rules of thumb rather than standards:

- Warn on **5% or steeper for half a mile or more**.
- Flag **long descents of 4% or more for 2 miles**.
- Use crawl speed rather than the posted limit for the ETA on long climbs.

For fuel, **NREL found road grade accounts for 1–9% of commercial-truck fuel use on average and up to 40% on hilly routes** ([NREL](https://www.nrel.gov/docs/fy16osti/64544.pdf)). A simple physics estimate, tuned to your actual mpg, is the defensible way to predict fuel use. Lower Michigan is mostly gentle, so grade warnings earn their keep in the UP, the Appalachians and the West.

## Michigan caps trucks at 65 mph, and OSM truck speed tags are rare

Under the current **MCL 257.627, last amended by 2023 PA 212 (effective Nov. 22, 2023)**, trucks of 10,000 lb or more, truck-tractors and combinations **may not exceed 65 mph** on limited-access freeways and state trunklines where the posted limit is above 65. They are also held to **35 mph during frost-law enforcement**. The general freeway limit is 70 mph, and 75 mph applies on at least 600 freeway miles ([MCL 257.627](https://www.legislature.mi.gov/Laws/MCL?objectName=mcl-257-627)). The old **60 mph truck cap from the 2006 version no longer applies** ([MCL 2006](https://www.legislature.mi.gov/documents/mcl/pdf/mcl-257-627-amended.pdf)). The speed the app shows should be the **lowest** of four limits:

- The posted limit.
- Any truck-specific OSM `maxspeed:hgv` tag.
- 65 mph on Michigan freeways and trunklines posted above 65.
- 35 mph on non-all-season roads while a frost law is active.

How many Michigan roads have `maxspeed:hgv` tags wasn't measured, and coverage is probably thin. It still needs confirming whether the law's 10,000 lb test means rated weight or actual gross weight. Other states will need their own truck speed rules added as you expand.

## The iPhone allows MapLibre, Ferrostar and background GPS on a free ID, but not CarPlay

| Feature | Free Apple ID? | Notes |
|---|---|---|
| **Custom-styled map (MapLibre + OpenFreeMap)** | Yes | BSD license; OpenFreeMap has no key, no view limits, commercial OK; offline downloads capped at 3,000 tiles / 50 MB each ([OpenFreeMap](https://openfreemap.org/); [MapLibre SwiftUI](https://github.com/maplibre/swiftui-dsl)) |
| **MapKit with your own route line** | Probably | Apple says free accounts "can't provide routing directions" through the Maps capability ([Apple](https://developer.apple.com/help/account/reference/supported-capabilities-ios)); MapKit can't be restyled or used offline |
| **Turn-by-turn (Ferrostar)** | Yes | BSD license, beta but "ready for production," reads Valhalla/OSRM output, supports offline routing and your own off-route logic ([Ferrostar](https://stadiamaps.github.io/ferrostar/)) |
| **Lane guidance** | Partly | Valhalla outputs lane data, but OSM lane tags are often missing ([GraphHopper PR 2954](https://github.com/graphhopper/graphhopper/pull/2954)) |
| **Background GPS and voice** | Likely yes | These are Info.plist settings, not paid entitlements; must be tested on the phone |
| **Live Activities (Lock Screen / Dynamic Island)** | Reported working if started locally | One project confirmed on a free team ([oronzo PR 6](https://github.com/lerio/oronzo/pull/6)); fails if it asks for push ([Loop #2532](https://github.com/LoopKit/Loop/issues/2532)) |
| **Push notifications, iCloud** | **No** | Paid program only ([Apple Forums 718388](https://developer.apple.com/forums/thread/718388?page=1)) |
| **App Groups (sharing data with widgets)** | Reportedly no | ([capstan PR 58](https://github.com/akhilrs/capstan/pull/58)) |
| **CarPlay** | **No** | Entitlement granted by Apple after review to a paid account ([Apple](https://developer.apple.com/documentation/carplay/requesting-carplay-entitlements.md)) |

**MapLibre beats MapKit here** because you can style the map to highlight truck routes and restrictions, use it offline, and pay nothing. Ferrostar's ready-made navigation screen (`DynamicallyOrientingNavigationView`) gives you an Apple-Maps-like head start ([Ferrostar iOS](https://stadiamaps.github.io/ferrostar/ios-getting-started.html)). Voice prompts should lower your music volume briefly and then restore it. A 2026 forum report says speech paused when the phone locked even with the right audio setup, so test this on a real phone ([Apple Forums 849627](https://developer.apple.com/forums/thread/849627)). Assume the phone stays mounted and charging, because continuous navigation-grade GPS with the screen on drains the battery hard. For safety, the app should use extra-large buttons and **disable typing while moving**, allowing only saved destinations or voice.

**CarPlay is not feasible under the free-account constraint.** Apple must review and grant the CarPlay navigation entitlement to a paid developer account ([Apple](https://developer.apple.com/documentation/carplay/requesting-carplay-entitlements.md)). Free accounts can't sign device builds with it ([NAVIBORI PR 108](https://github.com/eagarcia77/NAVIBORI/pull/108)). Even paid developers report waiting months with no decision ([Apple Forums 860940](https://developer.apple.com/forums/thread/860940)). Revisit it only if you later pay $99 a year and Apple approves.

## Commercial apps show that bad data, not missing features, is the real danger

| App | Strengths | Driver complaints | Price |
|---|---|---|---|
| **Trucker Path** | Best community data on parking, diesel prices and truck stops ([FreightWaves](https://www.freightwaves.com/checkpoint/best-gps-app-for-truckers)) | Phantom I-95 low bridge forcing exits ([TTR](https://www.thetruckersreport.com/truckingindustryforum/posts/13110467)); free-tier routing reportedly car-like ([ExpertMarket](https://www.expertmarket.com/fleet-management/trucker-path-review)) | ~$250/yr; CarPlay at top tier ([pricing](https://www.truckerpath.com/pricing)) |
| **CoPilot Truck** | PC*MILER truck-legal routing, offline maps, hazmat add-on ([FreightWaves](https://www.freightwaves.com/checkpoint/best-gps-app-for-truckers)) | CarPlay requested but missing (one review) | $119.99/yr ([App Store](https://apps.apple.com/us/app/copilot-gps-car-navigation-offline-maps/id504677517)) |
| **Hammer** | 4.7 stars from ~37K ratings; size, axle and cargo routing; offline; avoided a 13'2" bridge Google didn't ([App Store](https://apps.apple.com/us/app/1478863996); [Routific](https://www.routific.com/blog/waze-truck-route)) | Freezes in tunnels, stuck turn header after reroute, lane guidance removed, too many taps, heavy offline maps | $49.99/yr |
| **Garmin dēzl** | Big screens; "popular truck routes" from real truck traces ([Best Buy](https://www.bestbuy.com/product/garmin-dzl-otr710-7-trucking-gps-black/JXF9YFKKF2/sku/6508210/reviews)) | "Constant restarts" ([ShopSavvy](https://shopsavvy.com/reviews-tldr/garmin-dezl-cam-otr725)); phantom I-94 closure ([Best Buy](https://www.bestbuy.com/site/reviews/garmin-dezl-otr700-7-gps-truck-navigator-black/6415431?page=3)) | Device purchase |
| **Drivers Legend** | No listings or reviews found; the name may be inexact | — | Unknown |

Sygic reportedly sent one driver under a low bridge even with the truck's dimensions entered, and onto dirt roads ([Routific](https://www.routific.com/blog/waze-truck-route)). TruckMap users report being routed down residential and one-way streets ([JustUseApp](https://justuseapp.com/en/app/1198422047/truckmap-truck-gps-routes/reviews)). The pattern is clear. **Phantom restrictions cause dangerous detours, missing restrictions cause strikes, and apps freezing over a 10-hour shift is the main failure on phones.** A personal app can't match Trucker Path's crowd-sourced fuel and parking data. It can beat the field on honesty, though, by showing where each restriction came from and how old it is, never quietly dropping off the truck network when rerouting, and warning about clearances even off-route. Free OSM data covers fuel stops, with `hgv=yes` marking truck access and `maxheight` giving canopy clearance ([OSM fuel](https://wiki.openstreetmap.org/wiki/Tag:amenity=fuel)).

## Recommended stack and what it costs

| Layer | Choice | Monthly | One-time |
|---|---|---|---|
| Build | GitHub Actions `macos-26`, public repo (Codemagic 500 min as backup) | $0 | $0 |
| Install / refresh | SideStore (Sideloadly for first install or fallback), secondary free Apple ID | $0 | $0 |
| Map | MapLibre Native + OpenFreeMap tiles (regional offline packs) | $0 | $0 |
| Navigation | Ferrostar (turn-by-turn, voice, off-route) | $0 | $0 |
| Truck routing | Valhalla on-device via valhalla-mobile, Michigan tiles first | $0 | $0 |
| Cross-check | HERE Routing v8 truck, 1–3 calls/trip (5,000/mo free) | $0 | $0 |
| Restrictions | OSM + NBI + MDOT Truck Operators layer + frost-law toggle + your overrides; most restrictive wins; +3 in buffer | $0 | $0 |
| Traffic | TomTom free flow/incidents; HERE traffic as backup | $0 | $0 |
| Weather | NWS alerts + Open-Meteo wind | $0 | $0 |
| Elevation | Terrain Tiles or Valhalla elevation, grades worked out ahead of time | $0 | $0 |
| Speed | OSM maxspeed + maxspeed:hgv + Michigan 65/35 mph rules | $0 | $0 |

The all-free path costs **$0 a month and $0 up front**. Optional costs are a sturdy phone mount and charger (which you likely already have), and storage space on the phone. A Michigan routing pack is plausibly a few hundred MB and the whole US likely **10–20+ GB**, but both figures are unmeasured estimates ([Valhalla #4746](https://github.com/valhalla/valhalla/discussions/4746)). Only two upgrades would cost money. Keeping the code private past the free allowance runs $0.062 per macOS minute ([GitHub Docs](https://docs.github.com/en/billing/concepts/product-billing/github-actions)). The **Apple Developer Program at $99 a year** is the only way to remove the 7-day re-signing and to apply for CarPlay.

### What you (the user) will need to do yourself

1. Create a free GitHub account and a repository. Public gives unlimited free builds but anyone can read the code, so never put keys in it. Private is limited to about 190 build minutes a month.
2. Create a secondary Apple ID just for signing the app, and keep your main Apple ID out of sideloading tools.
3. Install SideStore once from your Windows PC using iloader. You'll need iTunes from Apple's website (not the Microsoft Store version), a USB cable, and a passcode set on the phone.
4. Turn on Developer Mode on the iPhone (Settings > Privacy & Security > Developer Mode) after the first install. Then trust the developer profile.
5. Every week, before day 7, open SideStore on Wi-Fi with LocalDevVPN on and refresh the app.
6. Sign up for free HERE and TomTom developer keys and type them into the app's settings on the phone. Check whether either sign-up asks for a card.
7. Optionally, request MDOT RIDE access through MiLogin for Business (contact MDOT-ITS-Data@Michigan.gov) for work-zone and truck-parking data. Optionally, register for Michigan's TPIMS parking feed.
8. Each spring, flip the frost-law switches when MDOT and the Muskegon County Road Commission announce dates (muskegoncountyroads.org, or MDOT's hotline at 800-787-8960).
9. Don't install iOS updates until SideStore users report the new version works.
10. Help check the data. Look at the app's list of Muskegon-area low and unknown clearances against real signs, and add your own overrides.

## Key risks and open questions to verify in Phase 2

| Risk / question | Why it matters | How to check |
|---|---|---|
| **iOS 26.5+ sideload trust failures** | One Oct 2026 report of "Unable to Verify App" on a free account, unresolved ([Apple Forums 851228](https://developer.apple.com/forums/thread/851228)); SideStore reports only cover ~26.4 | Test on your phone's iOS version; watch SideStore GitHub issues |
| **Live Activities on a free account** | Only project reports, no Apple statement; may cost an extra App ID and app slot | Build a tiny test with push disabled |
| **Background GPS and lock-screen voice** | Assumed to work on free accounts; forum reports of speech pausing when locked | Drive test early |
| **OSM maxheight coverage gaps** | Missing tags mean routes under unknown bridges; no Michigan coverage figure was found | Overpass query of Muskegon County bridges vs. maxheight tags; compare with NBI |
| **Valhalla tile pack sizes** | No official Michigan or US figures; Europe is reported at 31 GB | Build a Michigan pack and measure it |
| **valhalla-mobile truck support** | README doesn't mention truck costing; uses a forked Valhalla | Test a known low bridge (e.g., 146th Ave/US-131) on-device |
| **NBI field details and SNBI switch** | Units and codes weren't confirmed (FHWA site timed out) | Read FHWA format and SNBI pages |
| **HERE/TomTom terms** | Storing routes and drawing on MapLibre may be restricted; TomTom free truck routing unconfirmed | Read HERE terms v2.5 and TomTom licence; test with free keys |
| **OSM maxweight → maxweightrating change** | Router may misread weight limits after July 2026 retagging | Check current tags in Michigan |
| **PMTiles offline on iOS** | Android docs say PMTiles can't be used for offline packs | Test a local file on the phone |
| **MapKit "can't provide routing directions"** | Unclear if it blocks drawing your own route on MapKit | Moot if MapLibre is used |
| **Michigan 10,000 lb rule wording** | Rated weight vs. gross weight | Read MCL 257.627(4) in full |
| **Frost-law and local ordinance data** | No feed; Muskegon County all-season list and nearby city codes not found | Get MCRC map; read Norton Shores / Muskegon Heights codes |
| **MDOT RIDE for personal use** | Approval not guaranteed | Apply and see |
| **Drivers Legend** | No information found | Confirm the app's exact name |

## Conclusion

The research turns the usual worry upside down. The hard part is not the missing Mac or the $0 budget, because free cloud Macs, SideStore, Valhalla, Ferrostar and MapLibre fit together with almost no gaps. The hard part is that **no free data source can promise every bridge is in it**. Your truck sits exactly at Michigan's 13'6" legal minimum, and with your 3 inch buffer you are taller than that minimum, so a bridge with no listed height is a real hazard, not a formality. The app's value comes less from finding the fastest road and more from being honest about what it doesn't know. It should show where each restriction came from and how old it is, treat "unknown" as a warning, and check its routes against HERE's surveyed data.

The second lesson is that the weekly 7-day re-sign is the real day-to-day cost of the free path. Your app won't reach the polish of paid apps, and it won't get CarPlay. It can still do better than paid apps on the failures drivers complain about most: phantom restrictions, quiet detours into residential streets, and freezing late in a shift. Phase 2 should start with a single drive test of the 146th Avenue overpass scenario and the iOS 26.5 install. Those two checks will show quickly whether the whole plan holds up.

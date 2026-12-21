# TruckNav architecture plan (Phase 2)

Status: draft for approval. Nothing here is built yet.
Inputs: [research.md](research.md). Constraints: $0/month, free Apple ID, no Mac, no home server, public GitHub repo.

---

## 1. The big picture

There are two halves, and both run for free on GitHub's machines. Neither depends on your PC.

```
                 GitHub (public repo, free runners)
 ┌──────────────────────────────────────────────────────────────────┐
 │  DATA PIPELINE (Linux, monthly + on demand)                      │
 │   OSM Michigan extract ─┐                                        │
 │   FHWA NBI bridges ─────┼─► merge (most restrictive wins) ─┐     │
 │   MDOT truck network ───┤    + Michigan speed rules        │     │
 │   FRA rail crossings ───┘                                  ▼     │
 │        Valhalla routing tiles · clearance DB · POI DB · map tiles │
 │        · elevation ─► "region pack" ─► GitHub Release (download)  │
 │                                                                  │
 │  APP BUILD (macOS runner, on every change)                       │
 │   Swift tests ─► xcodebuild (unsigned) ─► .ipa ─► GitHub Release  │
 │                                     └─► SideStore "source" file   │
 └──────────────────────────────────────────────────────────────────┘
                                │ Wi-Fi download
                                ▼
 ┌──────────────────────────────────────────────────────────────────┐
 │  iPHONE (everything below works with no signal)                  │
 │   Valhalla (on-device truck router)                              │
 │     → Route Guard (independent safety check, our own code)       │
 │     → Ferrostar (turn-by-turn, off-route detection, voice)       │
 │     → MapLibre map (offline tiles, restriction overlay)          │
 │   Optional online extras: NWS weather, Open-Meteo wind,          │
 │   TomTom traffic, HERE cross-check (only if you add free keys)   │
 └──────────────────────────────────────────────────────────────────┘
```

SideStore watches the "source" file, so new app versions show up in SideStore like an app-store update. New data packs download inside the app.

---

## 2. Repository layout

```
TruckNav/
  app/
    project.yml              XcodeGen spec (the Xcode project is generated in CI, no Mac needed)
    TruckNav/                SwiftUI app: screens, map, navigation, alerts
  Packages/
    TruckRules/              Pure Swift, no iOS imports, tested on Linux
      TruckProfile           height, width, length, weight, axles, hazmat, buffer
      Units                  parses 13'6", 4.11, "default", "none", typos → typed value or .unknown
      ClearanceCheck         clear / tight / unknown / blocked
      RestrictionMerge       most-restrictive-wins merge with source + date kept
      RouteGuard             validates a finished route against every restriction
      SoftCostScorer         ranks safe candidate routes (grade, weather, turns, streets, traffic)
      ReroutePolicy          rules for what a reroute is allowed to do
  pipeline/                  Python + Docker scripts for the data packs
  .github/workflows/
    test.yml                 Swift + Python tests on Linux (every push)
    data.yml                 builds region packs (monthly + manual)
    ios.yml                  builds the unsigned .ipa + SideStore source
  docs/
```

The safety logic lives in `TruckRules`, a plain Swift package. It runs and is tested on free Linux machines. The iPhone app is a thin layer on top of it.

---

## 3. Data layer

### 3.1 Region packs (built in CI, downloaded to the phone)

Each region (Michigan first, then neighbor states, then all of the US) is one versioned download:

| File | What it is | Built from |
|---|---|---|
| `valhalla_tiles.tar` | Routing graph with truck restrictions and elevation baked in | Merged OSM extract |
| `clearances.sqlite` | Every known and unknown overhead clearance: point, road, height, source, date, confidence | NBI + OSM + FRA + your overrides |
| `restrictions.sqlite` | Truck bans, weight limits, seasonal (frost-law) roads, local truck routes | OSM + MDOT layer |
| `pois.sqlite` | Truck stops, diesel, rest areas, truck parking, weigh stations | OSM |
| `map.mbtiles` | Offline vector base map | OpenMapTiles schema via Planetiler |
| `manifest.json` | Version, build date, data dates per source, checksums | — |

GitHub Releases allow files up to 2 GB each, so packs are split by state. The phone verifies checksums before switching to a new pack, and keeps the old pack until the new one passes.

### 3.2 The merge ("most restrictive wins")

The pipeline rewrites the OSM data before Valhalla ever sees it:

1. **Height.** For every road segment, `maxheight = min(OSM maxheight, OSM maxheight:physical, NBI under-clearance for a bridge over it, rail underpass clearance, your override)`. Each value keeps its source and date in `clearances.sqlite`.
2. **Unknown clearances.** Any road that passes under a bridge, rail line or structure with no height from any source is marked **unknown**. It is never treated as unlimited. See 4.2 for how routing handles it.
3. **Weight and axles.** `maxweight` and `maxaxleload` take the minimum across OSM and posted-bridge data. If a value can't be parsed, the segment is marked unknown, not open.
4. **Truck access.** `hgv=no` anywhere stays no. MDOT designated truck routes get `hgv=designated`, which Valhalla's `use_truck_route` setting prefers.
5. **Speed.** `maxspeed` becomes `min(maxspeed, maxspeed:hgv, 65 mph Michigan truck cap where posted > 65)`. The speedometer then shows the truck limit without extra logic on the phone.
6. **Seasonal roads.** Roads that MDOT or the county marks as frost-law roads are listed in `restrictions.sqlite`, so they can be blocked at route time when frost laws are on.

The merge code is unit-tested with hand-built conflict cases, for example: OSM says 14'0", NBI says 13'10", so the result must be 13'10" and the source must say NBI.

### 3.3 On the phone

- **SQLite (GRDB)** for clearances, restrictions, POIs, saved places and your overrides. Overrides stay on the phone and are merged at route time. A later pack update never wipes them.
- **Your own reports:** a one-tap "wrong restriction here" button records the spot. After you stop, it lets you add a note.
- **Online caches:** weather alerts last 10 minutes, wind forecasts 1 hour, traffic 2–5 minutes. Every cached item carries its age, and the screen shows it, for example "Weather: 12 min old".

---

## 4. Routing cost model

### 4.1 Three layers of protection

1. **Valhalla truck costing (first line).** Each request sends your profile with the buffer already added: `height = 4.11 m + 3 in = 4.19 m`, plus width 2.59 m, length 21.95 m, weight 36.29 t, axle load, 5 axles, and hazmat on or off. Valhalla refuses any segment whose limits are below those numbers.
2. **Exclusions (second line).** At request time we pass `exclude_locations` (with `search_filter.exclude_bridge`, so the point snaps to the road *under* the structure, not the bridge above) for: unknown clearances near the trip, frost-law roads when frost laws are on, and roads you have blocked. This works on the phone with no rebuild of the tiles.
   - **Found in testing (Dec 2026):** Valhalla does not apply height limits to the road segment a route *starts or ends on*. If the truck is already on a road with a low bridge ahead, the router can send it under. So the phone also excludes every **known-blocked** clearance within a few miles of the start and the destination. The data workflow's route tests check this exact case.
3. **Route Guard (third line, our own code).** After Valhalla returns a route, Route Guard walks every meter of it against `clearances.sqlite` and `restrictions.sqlite`. Any hard violation means the route is **thrown away and never shown**. This catches router bugs, bad tile builds and out-of-date data. It is the most heavily tested code in the project.

### 4.2 Hard blocks (never violated)

| Rule | Blocks when |
|---|---|
| Height | known clearance < truck height + buffer |
| Weight | maxweight < gross, or maxaxleload < heaviest axle group |
| Length / width | maxlength < 72 ft, maxwidth < 8'6" |
| Truck ban | `hgv=no`, or `hgv=destination` / `delivery` when the stop is not on that road |
| Hazmat | `hazmat=no` (or matching class / tunnel category) while hazmat is on |
| Frost laws | seasonal road while frost laws are on and the truck is over the reduced axle limit |
| Your blocks | any road you marked blocked |

**Unknown clearance:** the first pass excludes every unknown clearance. Only if no route exists does a second pass allow them. That route shows a red "UNVERIFIED CLEARANCE" banner, lists each unknown spot, and needs a hold-to-confirm before guidance starts. Each spot also gets a loud warning when you get near it.

Route Guard treats a "tight" clearance (inside the buffer but above actual truck height) as a block. You can lower the buffer in Settings, but never below 0.

### 4.3 Soft costs (weighted)

We ask Valhalla for up to 3 safe alternatives, then `SoftCostScorer` ranks them. Weights are editable defaults:

| Factor | How it's measured |
|---|---|
| Time | Valhalla time, adjusted by live traffic when available |
| Grade | seconds and fuel added by climbs (physics model); extra penalty for long steep descents |
| Weather | penalty per km inside an active alert, scaled by severity; high wind is weighted extra when the trailer is empty |
| Left turns across traffic | count of unprotected left turns off non-highway roads |
| Tight turns | sharp-angle turns at intersections that aren't on a truck route |
| Residential streets | meters on `residential`, `living_street` and `service` roads not needed to reach the stop |
| Tolls, ferries, unpaved | avoid (high penalty) or exclude, per your Settings |

Valhalla's own `use_truck_route`, `use_highways`, toll and ferry settings push it in the same direction from the start.

---

## 5. Rerouting after a missed turn

1. Ferrostar notices you're off the route (distance and heading, checked over several GPS fixes so a bad fix doesn't trigger it).
2. You hear "Recalculating, keep going." It never says "make a U-turn".
3. The new request starts from where you are, **with your current heading locked**. Valhalla's `heading` and a large `heading_tolerance` stop it from asking you to turn around.
4. Every candidate goes through Route Guard plus `ReroutePolicy`:
   - no U-turns, except at an interchange or a mapped truck turnaround;
   - no residential or service road unless it's the only legal way to the destination;
   - on a freeway: stay on it to the next exit or interchange that has a truck-legal way back.
5. If no candidate passes, you hear "Continue on [road], route ahead is checked as safe." It keeps you on the road you're on and retries every few hundred meters.
6. Everything above runs on the phone, so rerouting works in dead zones.

---

## 6. App structure

| Area | Responsibility |
|---|---|
| `NavigationEngine` | Ferrostar core with a custom route provider that calls on-device Valhalla, then Route Guard |
| `MapScreen` | MapLibre view: follow camera with tilt, route line, red truck-ban and orange low-clearance overlays, dark mode |
| `GuidanceVoice` | AVSpeechSynthesizer that ducks music. Truck timing: freeway 2 mi / 1 mi / ½ mi / at exit; surface roads ½ mi / 1,000 ft / 300 ft |
| `Speedometer` | CoreLocation speed (hidden when the accuracy is poor); truck speed limit from the route; turns red when over |
| `AlertCenter` | clearance, weather, grade, speed and frost-law alerts; one alert at a time, ordered by danger |
| `RouteOverview` | distance, ETA, grade chart, weather along the route, restrictions avoided, unknowns flagged |
| `Places` | home, yard, customers; truck stops and rest areas along the route |
| `Settings` | truck profile, buffer, avoid options, frost-law switch, empty-trailer toggle, optional API keys |
| `DriveLock` | above 5 mph: no keyboard, big buttons only, voice-friendly actions |
| `FirstLaunch` | disclaimer you must accept; truck profile check |

**Clearance alert states:** `CLEAR` (green, height shown), `TIGHT` (orange, inside the buffer), `UNKNOWN` (red with a sound, "height not verified"), `BLOCKED` (shouldn't happen, since Route Guard stops it; shown red with alarm if you go off route toward one). Warnings come at 2 mi, 1 mi and ¼ mi. When you're driving without a route, the app warns about clearances on the road ahead.

**API keys:** never in the repo. Because the repo and the app file are public, keys can't be built into the app either. You'd type them into Settings once, and they're stored in the iPhone Keychain. The app works fully without any keys: routing, map, offline, clearances and NWS weather. Keys only add traffic and the HERE cross-check.

---

## 7. Testing plan

### 7.1 Automated (every push, free Linux machines)

- **`TruckRules` unit tests**, with height and weight treated as hard blocks:
  - 13'6" truck + 3" buffer vs. clearances of 13'8" (blocked), 13'9" (clear, because it equals the working height and the 3" buffer is the margin), 14'2" (clear), unknown (excluded on pass 1);
  - unit parsing: `13'6"`, `13' 6"`, `4.11`, `4.11 m`, `162"`, `default`, `none`, garbage → unknown;
  - weight: gross over `maxweight`, a tandem over `maxaxleload`, frost-law 35% reduction;
  - `hgv=no`, `destination`, `designated`; hazmat on and off;
  - merge: min wins, source kept, unparseable makes the segment unknown;
  - Route Guard rejects a route through a known low bridge even when the router returned it;
  - `ReroutePolicy` rejects U-turns on residential roads and accepts the next interchange.
- **Pipeline tests:** NBI parsing, matching bridges to the road underneath, merge output.
- **Golden routes:** Valhalla in Docker on the real Michigan tiles, with fixed trips around Muskegon and West Michigan. The assertions are "never passes segment X" and "Route Guard finds zero violations".

### 7.2 Known clearances for test cases

- **146th Ave over US-131 (Dorr Twp), posted 14'2", struck Aug 2025.** It must pass for a 13'6" truck, and must block for a test truck set to 14'4".
- **The Muskegon County list:** the pipeline outputs every NBI structure in Muskegon County (state 26, county 121) with under-clearance below 14'6", every OSM `maxheight` below 14'6", and every unknown underpass. That becomes the test fixture and a checklist you can glance at.
- **Synthetic traps:** a fake 12'0" bridge put on a short-cut road, so the router has to take the long way.

### 7.3 Simulated drives

Ferrostar can replay a recorded or fake GPS track. CI runs the app in the iOS simulator over a Muskegon track, including a missed exit on US-31. It checks for a reroute with no U-turn and that voice prompts come at the right distances.

### 7.4 Real-world check (yours, but just normal driving)

Use it on routes you already know. If it's wrong, tap "wrong restriction here". Nothing else is needed.

---

## 8. Build order for Phase 3

1. `TruckRules` and its tests (the safety core).
2. Data pipeline for Michigan, and a printed Muskegon clearance list.
3. App shell: disclaimer, settings, map, speedometer, drive lock. First install on your phone, which tests the iOS 26.5 sideload risk early.
4. On-device Valhalla + Route Guard + Ferrostar guidance. Test valhalla-mobile truck support here; the fallback is building our own Valhalla framework in CI.
5. Alerts (clearance, weather, grade), route overview, places, POIs.
6. Offline region manager; more states.
7. Optional: Live Activity (lock screen next turn), traffic, HERE cross-check.

**Not in scope:** CarPlay. It needs the paid Apple account.

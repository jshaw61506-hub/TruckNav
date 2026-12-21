# Truck Restriction Data Sources and Low-Clearance Database (Michigan first, then US)

Research date: 2026-12-21. Some primary sites (fhwa.dot.gov, FRA PDFs, Overpass API) timed out or refused automated fetches during this session, so several field-level details are listed under Gaps, marked "from memory, verify". Do not treat those as confirmed.

## OSM tags: semantics, parsing pitfalls and coverage

### Takeaway
OSM has the richest free per-road restriction tags (maxheight, maxweight, hgv, hazmat, conditional). But a missing tag is ambiguous, and values come in several unit formats. The parser has to normalize units, handle special values, and treat "no tag" as "unknown", not "unlimited". No US or Michigan completeness statistic was found.

### Cited Findings
- `maxheight` is normally the legal (signed) limit. `maxheight:physical` is the physical clearance. Where they differ, `maxheight` "should be the lesser of the two." — [OSM Wiki Key:maxheight](https://wiki.openstreetmap.org/wiki/Key:maxheight)
- Units: a bare number means metres (`3.8`), and `3.8 m` is also valid. The decimal separator is a period. Feet and inches are written `13'6"` with straight quotes and no spaces. Only one value is allowed per tag. — [OSM Wiki Key:maxheight](https://wiki.openstreetmap.org/wiki/Key:maxheight)
- Special values:
  - `default`: unsigned, physically clears the country's general limit.
  - `below_default`: unsigned but physically lower than that limit, mostly building passages.
  - `no_indications`: height unknown.
  - `no_sign` / `unsigned`: treated as `default` in Germany.
  - `none`: inconsistent and often deleted as wrong.

  — [OSM Wiki Key:maxheight](https://wiki.openstreetmap.org/wiki/Key:maxheight); background on `none`: [Tagging list 2014](https://lists.openstreetmap.org/pipermail/tagging/2014-October/019786.html)
- Common mistakes seen in the data:
  - `3.8m` (no space)
  - `3.8 meters`
  - `0,6` (comma decimal)
  - `7'` or `7 ft` (should be `7'0"`)
  - `2.3; 7'9"` (multiple values)

  — [OSM Wiki Key:maxheight](https://wiki.openstreetmap.org/wiki/Key:maxheight)
- Where the tag goes and direction: for a bridge, tag the way that passes UNDER it, and only the section the sign covers. Direction-specific limits use `maxheight:forward` / `maxheight:backward`, plus a plain `maxheight` as a fallback. — [OSM Wiki Key:maxheight](https://wiki.openstreetmap.org/wiki/Key:maxheight)
- Missing tags are ambiguous: no tag could mean no restriction or an unmapped one. `maxheight=default` is called "very valuable information for truck routing." — [OSM Wiki Key:maxheight](https://wiki.openstreetmap.org/wiki/Key:maxheight)
- Standalone nodes: maxheight nodes that are not on a way (a sign placed beside the road) are ignored by the Maxheight QA map, and routers can't attach them to a road either. The OSM Truck QA "Maxheight Map" highlights bridges and tunnels that lack maxheight. — [OSM Wiki Maxheight Map](https://wiki.openstreetmap.org/wiki/Maxheight_Map)
- Feet and inches should be written without a space, e.g. `width=12'6"`. — [OSM Wiki Map features/Units](https://wiki.openstreetmap.org/Map_features/Units)
- `hgv=*` values:
  - Common: `designated`, `yes`, `no`, `destination`, `delivery`, `local`, `discouraged`, `private`, `agricultural`, `no_turnaround`.
  - `local` is undocumented and may duplicate `destination`.
  - In the US, `designated` and `no` should follow local rules for medium and heavy trucks, as shown on "Trucks" signs or truck-icon signs.
  - "Commercial vehicles" signs use `goods=*` plus `hgv=*`.
  - `hgv:national_network` is listed for US truck routes but not explained.
  - `access:hgv` is deprecated, and `truck=*` is not an access key.
  - `maxweightrating:hgv` is a vehicle-class qualifier, not a weight limit on the road.
  - The "heavy" threshold varies by country, so data consumers may need to interpret `hgv` against the user's actual vehicle.

  — [OSM Wiki Key:hgv](https://wiki.openstreetmap.org/wiki/Key:hgv)
- Conditional restrictions: `hgv:conditional` exists. Examples use weight conditions such as `hgv:conditional=no @ (weight>2.0)`. — [OSM Wiki Key:hgv](https://wiki.openstreetmap.org/wiki/Key:hgv)
- Real US mapping of low rail underpasses: OSM edit history shows contributors adding values such as `10'9"`, `10'5"` and `11'5"` to railway underpasses. — [OSM user history example](https://www.openstreetmap.org/user/GeMaTrek/history)

### Inferences
- Parser rules:
  1. Accept `N`, `N m`, `N'M"` and common misformats (`Nm`, `N ft`, `N'`, curly quotes, comma decimals), and normalize to centimetres.
  2. Reject multi-value strings, and flag them as "restricted, unknown value".
  3. Map `default` to the US default of 13'6" (Michigan's minimum legal height, see the low-clearance section).
  4. Map `below_default` and `no_indications` to "unknown, possibly low".
  5. Treat `none` as unknown, not unlimited.
- The effective height is min(`maxheight`, `maxheight:physical`, the directional value for the travel direction).
- Seasonal weight limits could be encoded as `maxweight:conditional=... @ (Mar-May)`. But Michigan frost laws have no fixed dates, so a static conditional tag is unreliable. Overlay live agency announcements instead (see the frost laws section).
- Keys to parse, besides those above: `maxweight`, `maxaxleload`, `maxlength`, `maxwidth`, `maxweight:hgv`, `hazmat`, `hazmat:water`, `hazmat:A`..`E` (US tunnel categories), `maxspeed:hgv`, and the `*:conditional` variants. I could not fetch the individual wiki pages for these keys in this session.

### Gaps
- No Taginfo or Overpass count of `maxheight` usage for the US or Michigan could be retrieved (the Overpass API returned 502). Suggested query: on overpass-turbo, find `bridge=yes` ways over roads in Muskegon County, compare them with highway ways under bridges that have no `maxheight`, and compute the coverage ratio.
- The wiki pages for `hazmat`, `hazmat:water`, `maxweightrating`, `maxaxleload` and `maxspeed:hgv` were not fetched. From memory (verify): `hazmat=no` means a general hazmat ban, `hazmat:water=no` is a water-protection-area ban, and in the US the tunnel category keys `hazmat:A` to `hazmat:E` apply.

## FHWA National Bridge Inventory (NBI) and vertical clearances

### Takeaway
The NBI is the main public-domain national source of measured bridge clearances, including clearances UNDER a bridge. It is published yearly as ASCII/CSV by about June 15. It is moving to the new SNBI format, in which the legacy Item 54 underclearance becomes B.H.13.

### Cited Findings
- Item 10 (inventory route minimum vertical clearance) is measured "on and under the structure" over a 10-foot pavement width. Item 54 is the "Minimum Vertical Underclearance" for the structure, not counting shoulders. — [NJTA directive](https://www.njta.gov/document/attachment-2025-1-0/)
- Item 54 is a 5-character alphanumeric field at positions 247–251 in the NBI ASCII record. — [FHWA NBI ASCII format](https://www.fhwa.dot.gov/bridge/nbi/format.cfm) (as quoted in search results; the page itself timed out)
- In SNBI, the Item 54 underclearance for roadways beneath the bridge becomes item B.H.13, "Highway Minimum Vertical Clearance". — [NJTA directive](https://www.njta.gov/document/attachment-2022-20/); SNBI spec: [FHWA SNBI March 2022](https://www.fhwa.dot.gov/bridge/snbi/snbi_march_2022_publication.pdf), [code mapping](https://www.fhwa.dot.gov/bridge/snbi/codemapping.cfm), errata [1](https://www.fhwa.dot.gov/bridge/snbi/errata1_to_snbi_march_2022_publication.pdf) / [2](https://www.fhwa.dot.gov/bridge/snbi/errata2_to_snbi_march_2022_publication.pdf)
- 2025 NBI download: a comma-delimited "all records" zip of about 56 MB, including non-highway bridges and routes under bridges, with 624,193 records. Delimited files use a comma separator and a single-quote text qualifier. Public highway bridge data is final and published by June 15 each year. — [FHWA NBI 2025](https://www.fhwa.dot.gov/Bridge/nbi/ascii2025.cfm); [FHWA NBI 2024](https://www.fhwa.dot.gov/Bridge/nbi/ascii2024.cfm)
- The record format was adjusted in 2023 for the Pavement and Bridge Condition Performance Measures rule. — [FHWA NBI 2023](https://www.fhwa.dot.gov/Bridge/nbi/ascii2023.cfm)
- States publish their own SNBI coding guides, e.g. Colorado's April 2026 guide. — [CDOT SNBI guide 2026](https://www.codot.gov/programs/bridge/bridge-manuals/inspection-code-guide/co-snbi-item-coding-guide-2026-04-23.pdf)
- Legacy coding guide: the 1995 FHWA Recording and Coding Guide (Item 54 is on p. 33). — [1995 Coding Guide (IN DOT copy)](https://www.in.gov/dot/div/contracts/standards/bridge_inspection/pubs/1995%20Recording%20and%20Coding%20Guide%20for%20the%20Structural%20Inventory%20and%20Appraisal%20of%20the%20Nations%20Bridges.pdf); [FHWA mtguide](https://www.fhwa.dot.gov/bridge/mtguide.pdf)

### Inferences
- The NBI has two kinds of records. "On" records (Item 5A = 1) describe the route carried by the bridge. "Under" records (Item 5A = 2/A–Z) describe routes passing under it. The 2025 "all records" file includes the routes under bridges, which are the rows needed for underpass clearances.
- Geolocating a bridge onto the road beneath it:
  1. Take Item 16/17 (lat/long, the bridge point).
  2. Find OSM ways near that point that are not `bridge=yes` and that cross the bridge way's geometry.
  3. Match them on the under-route name or number (Item 5D/5E, Item 6A "features intersected").
  4. Apply the clearance to the short segment of the lower way within the bridge footprint.
  5. Coordinates are often off by tens of metres, so use a 50–150 m search radius plus name matching.
- Public domain: the NBI is a US federal government work, so it is generally public domain. Check the FHWA site's terms.

### Gaps
- From memory, verify against [format.cfm](https://www.fhwa.dot.gov/bridge/nbi/format.cfm) and the coding guide:
  - Clearances are coded in metres with two implied decimals (XXXX means XX.XX m), so convert to feet.
  - Item 10 uses 9999 when clearance is over 30 m or unlimited.
  - Item 54A is the reference feature (H = highway, R = railroad, N = not a highway or rail). Item 54B is the clearance; 0000 means not applicable.
  - Item 53 is the clearance over the bridge roadway (through-truss members), with 9999 for no restriction.
  - Item 55/56 are lateral underclearances.
  - Item 41 is posting status, and Item 70 is the posting code.
  - Item 64/66 are the operating and inventory ratings.

  FHWA servers timed out, so none of this was confirmed.
- SNBI timeline (from memory, verify): states first submit full SNBI data in 2026, and NBI ASCII ends after the 2025/2026 transition. Confirm on the FHWA SNBI page.
- Accuracy studies of NBI clearances (resurfacing changes clearance after measurement) were not found in this session.
- Michigan's own bridge data (MDOT MiBRIDGE, or Michigan bridge posting / load-restricted bridge lists) was not reached.

## Railroad underpasses (FRA Grade Crossing Inventory and other sources)

### Takeaway
FRA Form 6180.71 covers both at-grade and grade-separated crossings, and its data is public on data.transportation.gov. Grade-separated records only require the header, Part I and the submission section. Clearance data, if any, is therefore likely sparse. The NBI "under" records with Item 54A = H, plus OSM, are better for clearances under rail bridges.

### Cited Findings
- FRA F 6180.71 has separate handling for grade-separated crossings: filers complete the header, Part I and the submission section only. — [FRA F 6180.71 (2021)](https://railroads.dot.gov/sites/fra.dot.gov/files/2021-07/FRA%20F%206180.71.pdf)
- Crossing inventory data (Form 71) is published as current and historical datasets. — [data.gov Form 71 Data Downloads](https://catalog.data.gov/dataset/form-71-data-downloads); [Crossing Inventory Data (Form 71) – Current](https://catalog.data.gov/dataset/crossing-inventory-data-form-71-current)
- The field definitions are in the FRA data file structure document and database dictionaries. — [FRA Database File Structures](https://railroads.dot.gov/forms-guides-publications/guides/fra-database-file-structures); [gxfile.pdf (2025)](https://railroads.dot.gov/sites/fra.dot.gov/files/2025-02/gxfile.pdf) (returned 403 to automated fetch)
- Background on how grade-separated crossings are inventoried. — [FRA 2007 policy manual](https://railroads.dot.gov/sites/fra.dot.gov/files/fra_net/1366/RXIPolicyInstructions0807.pdf)

### Inferences
- Use FRA records with position "RR over" (railroad over road) as a list of candidate hazards with lat/long. Join them to OSM or NBI to get a clearance. Any FRA rail-over crossing with no clearance from another source should get an "unknown clearance" flag.
- Many rail bridges belong to railroads, but they are still often in the NBI as structures over public roads. I have not verified the extent of that coverage.

### Gaps
- I could not confirm whether Form 71 has a populated vertical clearance field for grade-separated crossings, or its name and units, because the gxfile.pdf fetch was blocked. Download the CSV from data.transportation.gov and inspect the columns.

## STAA National Network, the MDOT truck network and Michigan frost laws

### Takeaway
- **Federal:** the STAA National Network (23 CFR 658 App. A) and the NHFN are available as free GIS from BTS/FHWA. They are not legal-grade.
- **Michigan:** MDOT's Truck Operators Map is published as a public ArcGIS REST layer (TruckOperatorRoutes) that exports GeoJSON. It separates all-season routes from seasonal ones.
- **Frost laws:** announced by press release and an MDOT bulletin web app, not a machine feed. County road commissions run their own frost laws, with their own dates.

### Cited Findings
- **BTS National Network GIS**
  - Shapefile and geodatabase. It "should not be interpreted as the official National Network" and must not be used for enforcement.
  - Dated December 2020 (older; flag it).

  — [data.gov National Network](https://catalog.data.gov/dataset/national-network)
- **NHFN shapefiles:** updated annually, in File Geodatabase, Shapefile, GeoPackage and CSV. Critical rural and urban freight corridors are not included. — [data.gov NHFN](https://catalog.data.gov/dataset/national-highway-freight-network-nhfn); [FHWA NHFN tools](https://ops-dr.fhwa.dot.gov/freight/fpcb/tools_nhfn.aspx)
- **STAA basis:** states must allow conventional truck-trailer combinations on the Interstates and parts of the Federal-aid Primary System, codified at 23 CFR 658. — [FHWA freight report](https://ops.fhwa.dot.gov/Freight/infrastructure/nfn/rptc/cp23hwyfreight/iii_ch11.htm)
- **MDOT Truck Operators Map:** shows current all-season and seasonal truck routes. Printed copies are available at MDOT offices, MSP Motor Carrier posts and the Michigan Trucking Association. — [MDOT Truckers](https://www.michigan.gov/mdot/business/truckers)
- **MDOT ArcGIS layer**
  - Address: `https://mdotgis.state.mi.us/arcgis/rest/services/DataAccess/TruckOperatorRouteMap/MapServer/0` ("TruckOperatorRoutes"). Polyline, WKID 3078 (Michigan GeoRef).
  - Fields: EventId; PR (physical road ID); PRBmp/PREmp (beginning and ending mile points); SeasonalWeightRestriction; RHEstablishDate/RHRetireDate (route history); SystemModifiedDate.
  - SeasonalWeightRestriction coded values include "Open to Legal Axel Loads", "For Year-Round Service" and "(8'6" Width Maximum)", plus 3 more not shown.
  - Query formats: JSON, GeoJSON, PBF. MaxRecordCount is 2000, so paging is needed.

  — [MDOT GIS REST layer](https://mdotgis.state.mi.us/arcgis/rest/services/DataAccess/TruckOperatorRouteMap/MapServer/0)
- **MDOT open data portal:** users can browse and download datasets. Some data may be incomplete or outdated. — [MDOT Open Data](https://michigan.gov/mdot/business/open-data)
- **How MDOT runs seasonal weight restrictions**
  - Timing is set by measuring frost depth, watching road conditions and monitoring weather.
  - "All Season Routes", shown green or gold on the Truck Operators Map, get no axle-weight reduction.
  - County road commissions and city public works departments set their own restrictions. These usually, but not always, coincide with the state's. Signs mark restricted routes.
  - Hotline: 800-787-8960, plus michigan.gov/truckers under "Restrictions".

  — [MDOT press release 2026-02-12](https://www.michigan.gov/mdot/news-outreach/pressreleases/2026/02/12/annual-spring-weight-restrictions-begin-tuesday-to-protect-michigans-roads)
- **2026 season**
  - Restrictions were adjusted region by region through spring. The Upper Peninsula stayed restricted after the Lower Peninsula was released.
  - All remaining state trunkline restrictions were lifted at 7 a.m. Friday, May 15, 2026.

  — [MDOT 2026-04-20](https://www.michigan.gov/mdot/news-outreach/pressreleases/2026/04/20/annual-spring-weight-restrictions-continue-to-be-lifted-on-michigans-state-roads); [MDOT 2026-05-13](https://www.michigan.gov/mdot/news-outreach/pressreleases/2026/05/13/mdot-lifting-all-remaining-spring-weight-restrictions-friday-may-15.)
- **MDOT Spring Weight Restriction Bulletins web app:** per-year printable bulletins, e.g. `?year=2026`. This is the closest thing to a structured source. — [MDOT SWB home](https://mdotjboss.state.mi.us/APSWB/SWBHome.htm); [2026 bulletins](https://mdotjboss.state.mi.us/APSWB/printSpringWeight.htm?year=2026)
- **Muskegon County Road Commission**
  - Seasonal weight and speed restrictions took effect 6:00 a.m., Feb. 16, 2026, on all county roads not designated all-season.
  - Ottawa County Road Commission's Feb. 2026 release also lists Muskegon as starting Feb. 16.
  - Conflict: an Oceana County Press article dated 2026-01-07 says Muskegon's restrictions also started "Thursday", i.e. Jan 8.
  - Updates are posted at muskegoncountyroads.org and on the MCRC Facebook page.

  — [Fruitland Twp E-News 2026-02-12](https://fruitlandmi.gov/wp-content/uploads/2026/02/E-News-02-12-2026.pdf); [OCRC release](https://content.govdelivery.com/accounts/MIOTTAWA/bulletins/4095a71); [Oceana County Press 2026-01-07](https://oceanacountypress.com/2026/01/07/seasonal-weight-and-speed-restrictions-go-into-effect-thursday); [FOX17 MCRC](https://www.fox17online.com/news/local-news/lakeshore/muskegon/muskegon-county-road-commission-issuing-hauling-weight-restrictions-due-to-warm-temperatures)
- **Terms during seasonal restrictions:** legal axle loads reduced by 35%, and trucks limited to 35 mph on posted roads. — [Fruitland Twp E-News 2026-02-12](https://fruitlandmi.gov/wp-content/uploads/2026/02/E-News-02-12-2026.pdf)
- **State law backs the speed cap:** MCL 257.627(3) limits trucks to 35 mph "during the period when reduced loadings are being enforced." — [MCL 257.627](https://www.legislature.mi.gov/Laws/MCL?objectName=mcl-257-627)

### Inferences
- Model frost laws as an app-side "season state" per agency (MDOT region, or county road commission), with on/off dates the user sets or updates from announcements. When it is on:
  - Every non-all-season road in that jurisdiction gets a 35% axle-load reduction and a 35 mph truck limit.
  - MDOT's layer gives the all-season set for trunklines.
  - The county's all-season list must come from its own map or PDF.
- The MDOT layer uses MDOT's PR/mile-point linear referencing, but it also ships geometry (GeoJSON). Map-match that geometry to OSM ways instead of trying to use PR/MP.

### Gaps
- No machine-readable frost-law feed was found for MDOT or any county. The bulletin app is HTML.
- I did not find Muskegon County's all-season route list or map, or its 2026 lift date.
- I did not reach Michigan's bridge posting data (load-posted bridges). MDOT open data or the NBI Item 41/70 fields are the likely sources.
- I did not see the full list of SeasonalWeightRestriction coded values (3 were hidden). Query the layer with `returnDistinctValues=true`.

## Local truck route ordinances (Muskegon area)

### Takeaway
The City of Muskegon's Chapter 92 (Traffic and Vehicles), as far as it could be read, has commercial-vehicle parking rules but no truck-route, weight or height provisions. I found no truck-route ordinances for Norton Shores, Muskegon Heights or Muskegon County in this session.

### Cited Findings
- Muskegon Code Chapter 92:
  - Sec. 92-71 (LO10): commercial vehicles may park on a street or alley for 2 hours at most, and are barred from residential areas.
  - Sec. 92-71 (LO11): unattached trailers and semitrailers may not be parked on streets.
  - Sec. 92-33: a commercial vehicle can be required to move after 1 hour.
  - No truck-route, weight, height or hazmat text appeared in the first 100k characters. The PDF (/documents/pdf/3093.pdf) may hold more.

  — [Muskegon Ordinance Ch. 092](https://www.muskegon-mi.gov/documents/view/5/3093/); [Ordinance TOC](https://muskegon-mi.gov/documents/view/5/2713/)
- Nearby example: the City of Montague's Chapter 78 Traffic and Vehicles was amended 12/16/2024. — [Montague Ch. 78](https://cityofmontague.org/wp-content/uploads/2025/04/Chapter_78_TRAFFIC_AND_VEHICLES_amended_12_16_2024.pdf)

### Inferences
- Local truck bans usually show up as signs ("No Trucks", "Local Deliveries Only"). Encode them in OSM as `hgv=no`, `hgv=destination` or `hgv=delivery`, with `hgv:conditional` for weight thresholds (e.g. `hgv:conditional=no @ (weight>5)`).
- Ordinance text rarely lists streets, so a field survey or signs are the practical source.
- The app should keep a local "overrides" layer the user can edit.

### Gaps
- I did not read the last 27k characters of Muskegon Ch. 92 or the PDF.
- The Norton Shores, Muskegon Heights and Muskegon County codes were not searched.
- I could not check whether Muskegon-area truck restrictions are in OSM, because Overpass was unavailable.

## Known low clearances in Muskegon and West Michigan (test cases)

### Takeaway
I found no documented low-bridge strike in Muskegon itself. The best-documented nearby case is the 146th Avenue overpass over southbound US-131 in Dorr Township (Allegan County), at 14'2". It was struck in Aug 2025, and three beams were destroyed.

### Cited Findings
- **146th Ave over US-131 SB, Dorr Twp:** posted clearance 14'2". A semi hit it on 2025-08-26 and took out three beams. The bridge was to stay closed until the beams are replaced, possibly the next year. The same truck had reportedly scraped a bridge over 16 ft on M-6. — [WGVU 2025-08-27](https://www.wgvunews.org/news/2025-08-27/section-of-southbound-us-131-closed-after-semi-hits-overpass-in-dorr-township); [Yahoo/MDOT reopen story](https://www.yahoo.com/news/articles/mdot-hopes-reopen-sb-us-184004174.html)
- **Michigan minimum legal height:** per MDOT, the minimal legal height of any Michigan bridge is 13'6". Loads taller than that need a permit. The owner is liable for height-collision damage whether or not the clearance is posted. — [The Trucker, MDOT "know your load"](https://www.thetrucker.com/trucking-news/the-nation/michigan-dot-reminds-drivers-to-know-their-load-keep-it-secured)
- **Other Michigan bridge strikes:**
  - M-50 in Dundee, a truck boom strike. — [CBS Detroit](https://www.cbsnews.com/detroit/news/truck-strikes-m50-bridge-dundee-june-17)
  - A Livingston County bridge over US-23. — [CBS Detroit](https://www.cbsnews.com/detroit/news/livingston-county-bridge-over-u-s-23-damaged-by-truck-lift-mechanics)
  - MDOT is raising a low bridge on W. Hallett St, Hillsdale (Dec 2024). — [Hillsdale Collegian](https://hillsdalecollegian.com/2024/12/mdot-to-raise-low-bridge-on-w-hallett-street/)
- **Seaway Drive (US-31 BR) bridge over Black Creek, Norton Shores:** being replaced, northbound in 2023 and southbound in 2024. This is a creek crossing, not a clearance hazard, but it is a test case for stale data after reconstruction. — [MDOT 2023-05-03](https://www.michigan.gov/mdot/news-outreach/pressreleases/2023/05/03/bridge-replacement-on-seaway-drive-over-the-black-creek-begins-monday)

### Inferences
- Build the Muskegon test set by:
  1. Querying the NBI 2025 file for Muskegon County (state 26, county code 121) "under" records where the Item 54B clearance is below 4.42 m (14'6").
  2. Running an Overpass query for `maxheight` ways in Muskegon County.
  3. Running an FRA "RR over" query.

  Then check the top results against street-view signs.

### Gaps
- I found no verified named low clearances in Muskegon, Norton Shores or Muskegon Heights. The query about a supposed 12 ft viaduct on Seaway, Laketon or Sherman found nothing to confirm it. Use the data queries above.

## Michigan truck speed law and maxspeed:hgv

### Takeaway
The current MCL 257.627 (last amended by 2023 PA 212, effective 2023-11-22) caps trucks of 10,000 lb or more, truck-tractors, combinations and school buses at 65 mph on limited-access freeways and state trunklines where the posted limit is above 65. It also sets 35 mph during frost-law reduced loadings. The current text has no 60 mph truck provision; that older 60 mph cap dated from the 2006 version.

### Cited Findings
- MCL 257.627(4): where the posted limit is above 65 mph, school buses, trucks of 10,000 lb or more, truck-tractors and combinations "shall not exceed a speed of 65 miles per hour on a limited access freeway or a state trunk line highway." — [MCL 257.627 (current)](https://www.legislature.mi.gov/Laws/MCL?objectName=mcl-257-627)
- MCL 257.627(3): 35 mph during reduced-loading enforcement. MCL 257.627(8): the freeway general limit is 70 mph. MCL 257.627(9): the general limit is 55 mph. Subsection (17): 75 mph on at least 600 freeway miles and 65 mph on 900 trunkline miles. History: amended 2023, Act 212, immediate effect Nov. 22, 2023. — [MCL 257.627](https://www.legislature.mi.gov/Laws/MCL?objectName=mcl-257-627)
- Superseded rule: the 2006 amendment had a 60 mph truck cap on freeways with higher limits. 2016 PA 445 then changed section 627 and required speed increases by the end of 2017, including 943 miles of non-freeway routes. — [MCL 257.627 as amended 2006](https://www.legislature.mi.gov/documents/mcl/pdf/mcl-257-627-amended.pdf); [MDOT speed limits](https://www.michigan.gov/mdot/travel/safety/road-users/speed-limits)

### Inferences
- Effective truck speed = min(posted maxspeed, `maxspeed:hgv` if tagged, 65 when posted is over 65 on freeways and trunklines, 35 when a frost law is active on non-all-season roads).
- Truck-specific posted limits elsewhere (e.g. 55 for trucks on a 65 road) need `maxspeed:hgv`.

### Gaps
- No stats on `maxspeed:hgv` usage in Michigan. It is unclear whether 257.627(4) uses 10,000 lb GVWR or gross weight; read the subsection text directly.

## Merge strategy, unknown heights and safety buffers

### Takeaway
Combine OSM, NBI, FRA and MDOT, plus user reports. For each restriction type, the most restrictive credible value wins. "Unknown" is its own state, never "unlimited". Add a clearance buffer, because signs, measurements and paving all drift.

### Cited Findings
- `maxheight` should be the lesser of the legal and physical values. — [OSM Wiki Key:maxheight](https://wiki.openstreetmap.org/wiki/Key:maxheight)
- A missing tag is ambiguous, and `default` is valuable precisely because it records a confirmed non-restriction. — [OSM Wiki Key:maxheight](https://wiki.openstreetmap.org/wiki/Key:maxheight)
- The Michigan minimum legal clearance is 13'6", and owners are liable even when a bridge is not posted. — [The Trucker / MDOT](https://www.thetrucker.com/trucking-news/the-nation/michigan-dot-reminds-drivers-to-know-their-load-keep-it-secured)
- NBI Item 10 is measured on a 10 ft width where clearance is greatest, and Item 54 excludes shoulders. The NBI number is therefore not necessarily the lowest point across all lanes. — [NJTA directive](https://www.njta.gov/document/attachment-2025-1-0/)
- The BTS National Network GIS is explicitly not official or enforcement-grade. — [data.gov National Network](https://catalog.data.gov/dataset/national-network)
- MDOT warns that its GIS data may be incomplete or outdated. — [MDOT Open Data](https://michigan.gov/mdot/business/open-data)

### Inferences
These are recommended rules: design inferences, not sourced standards.

**1. Normalize.** For each road segment (OSM way slice) and direction, collect height, weight, axle, length, width, hgv access and hazmat candidates from every source, in SI units, with source, date and confidence.

**2. Most restrictive wins.** Take the minimum among credible values for height, weight and length. Access is "no" if any credible source says "no". The conflict is logged, and the app shows the source.

**3. Height precedence and buffer.**
- Use min(signed `maxheight`, `maxheight:physical`, NBI 54B/B.H.13 converted to feet, user report).
- Apply a safety buffer. A common practice is 3–6 in (8–15 cm) below the posted or measured value; let the user set it (default 4 in). This covers repaving, snow and ice, and suspension or load variance.
- Older NBI measurements and recently repaved roads deserve a larger margin. Use the NBI inspection date as an age factor.

**4. Unknown-height policy.** A road under a bridge (an OSM bridge crossing, or an NBI or FRA rail-over point) with no clearance value from any source gets the status "unknown clearance":
- If the truck is no taller than 13'6", allow it with a warning. This assumes it meets Michigan's legal minimum.
- If the truck is taller, avoid it or apply a heavy penalty.
- Always show an approach alert.
- `below_default` and `no_indications` are treated the same way.

**5. Weights.** Apply the frost-law overlay (35% axle reduction, 35 mph) to non-all-season roads in active jurisdictions. For posted bridges, use NBI Item 70/41 or SNBI equivalents and OSM `maxweight` on the bridge way.

**6. Freshness.** OSM edits newer than the NBI year can override the NBI for reconstructed bridges, such as the Seaway/Black Creek replacements. Otherwise prefer the lower value.

**7. User overrides layer.** A local, editable overrides layer wins over everything, with optional export as OSM notes.

### Gaps
- I found no authoritative published standard for a GPS clearance buffer, or study of measured-versus-posted discrepancies, in this session.
- I found no data on how much snowpack or resurfacing typically reduces clearance in Michigan.

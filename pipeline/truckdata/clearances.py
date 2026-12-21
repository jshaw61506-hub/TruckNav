"""Find every place a truck road passes under something, and work out its height.

Sources per spot:
  * OSM ``maxheight`` / ``maxheight:physical`` on the road that goes underneath
  * FHWA National Bridge Inventory item 54B (minimum vertical underclearance),
    matched to the spot by location and road names
A spot with no readable height from any source is UNKNOWN, never unlimited.
The lowest credible height wins; any unreadable report makes the spot unknown.
"""
from __future__ import annotations

import math
import re
from dataclasses import dataclass, field

from shapely.geometry import LineString, MultiPoint, Point
from shapely.strtree import STRtree

from . import limits

TRUCK_ROADS = {
    "motorway", "motorway_link", "trunk", "trunk_link", "primary", "primary_link",
    "secondary", "secondary_link", "tertiary", "tertiary_link", "unclassified",
    "residential", "living_street", "service", "road",
}
ENCLOSED_VALUES = {"yes", "building_passage", "covered", "avalanche_protector"}

# NBI matching
NBI_MATCH_RADIUS_M = 120.0
NBI_NAME_BONUS_M = 60.0
NBI_UNLIMITED_M = 30.0   # 054B >= this means no practical limit
_STOP_WORDS = {"rd", "road", "st", "street", "ave", "avenue", "hwy", "highway", "dr", "drive", "blvd",
               "nb", "sb", "eb", "wb", "n", "s", "e", "w", "br", "bus", "the", "of", "over", "and"}


@dataclass
class Way:
    id: int
    tags: dict[str, str]
    coords: list[tuple[float, float]]          # (lon, lat)
    node_ids: list[int] = field(default_factory=list)

    @property
    def name(self) -> str:
        return self.tags.get("name", "")

    @property
    def ref(self) -> str:
        return self.tags.get("ref", "")


@dataclass
class NbiRecord:
    structure_number: str
    lat: float
    lon: float
    under_ref: str            # 054A: H highway, R railroad, N neither
    under_clearance_m: float  # 054B
    carried: str              # 007 facility carried
    features: str             # 006A features intersected (what's underneath)
    inspected: str = ""


@dataclass
class Source:
    source: str               # "OpenStreetMap", "OpenStreetMap (measured)", "National Bridge Inventory"
    value_m: float | None
    raw: str
    reason: str = ""


@dataclass
class Clearance:
    id: str
    lat: float
    lon: float
    road_way_id: int | None
    road_name: str
    road_ref: str
    road_class: str
    structure_way_id: int | None
    structure_kind: str
    structure_name: str
    sources: list[Source] = field(default_factory=list)

    # filled by merge()
    status: str = "unknown"   # "known" | "unknown"
    clearance_m: float | None = None
    lowest_reported_m: float | None = None
    governing_source: str = ""
    reasons: list[str] = field(default_factory=list)

    def merge(self) -> "Clearance":
        known = [s for s in self.sources if s.value_m is not None]
        unknown = [s for s in self.sources if s.value_m is None]
        self.lowest_reported_m = min((s.value_m for s in known), default=None)
        self.reasons = [f"{s.source}: {s.reason}" for s in unknown]
        if not self.sources:
            self.status, self.clearance_m = "unknown", None
            self.reasons = ["no height listed by any source"]
        elif unknown or not known:
            self.status, self.clearance_m = "unknown", None
        else:
            best = min(known, key=lambda s: s.value_m)
            self.status, self.clearance_m, self.governing_source = "known", best.value_m, best.source
        return self


# ---------------------------------------------------------------- geometry

def haversine_m(lon1: float, lat1: float, lon2: float, lat2: float) -> float:
    r = 6_371_008.8
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp, dl = p2 - p1, math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.asin(math.sqrt(a))


def _layer(tags: dict[str, str], default: int) -> int:
    try:
        return int(float(tags.get("layer", "").replace(",", ".")))
    except ValueError:
        return default


def is_structure(tags: dict[str, str]) -> bool:
    """A way that something can pass underneath: any bridge (road, rail, foot)."""
    b = tags.get("bridge", "no")
    return b not in ("no", "culvert", "") or tags.get("man_made") == "bridge" and "highway" in tags


def is_truck_road(tags: dict[str, str]) -> bool:
    return tags.get("highway") in TRUCK_ROADS and tags.get("area") != "yes"


def is_enclosed_road(tags: dict[str, str]) -> bool:
    return tags.get("tunnel") in ENCLOSED_VALUES or tags.get("covered") == "yes"


def structure_kind(tags: dict[str, str]) -> str:
    if "railway" in tags:
        return "railroad bridge"
    if tags.get("highway") in ("footway", "path", "cycleway", "pedestrian", "steps"):
        return "pedestrian bridge"
    if "highway" in tags:
        return "road bridge"
    return "structure"


def _points(geom) -> list[Point]:
    if geom.is_empty:
        return []
    if isinstance(geom, Point):
        return [geom]
    if isinstance(geom, MultiPoint):
        return list(geom.geoms)
    if hasattr(geom, "geoms"):  # collection: take points, and midpoints of any overlap
        out = []
        for g in geom.geoms:
            out.extend(_points(g) if isinstance(g, (Point, MultiPoint)) else [g.interpolate(0.5, normalized=True)])
        return out
    return [geom.interpolate(0.5, normalized=True)]  # overlapping lines


def find_underpasses(roads: list[Way], structures: list[Way]) -> list[Clearance]:
    """Every point where a truck road crosses below a structure, plus enclosed road sections."""
    result: list[Clearance] = []
    lines = [LineString(s.coords) for s in structures if len(s.coords) >= 2]
    kept = [s for s in structures if len(s.coords) >= 2]
    tree = STRtree(lines) if lines else None

    for road in roads:
        if len(road.coords) < 2 or not is_truck_road(road.tags):
            continue
        road_line = LineString(road.coords)
        road_is_bridge = is_structure(road.tags)
        road_layer = _layer(road.tags, 1 if road_is_bridge else (-1 if is_enclosed_road(road.tags) else 0))
        observations = height_sources(road.tags)

        if is_enclosed_road(road.tags):
            mid = road_line.interpolate(0.5, normalized=True)
            result.append(_clearance(road, None, mid, "tunnel or covered road", "", observations, 0))

        if tree is None:
            continue
        shared = set(road.node_ids)
        for idx in tree.query(road_line):
            st = kept[int(idx)]
            if st.id == road.id or _layer(st.tags, 1) <= road_layer:
                continue
            shared_coords = [c for n, c in zip(st.node_ids, st.coords) if n in shared]
            for n, pt in enumerate(_points(road_line.intersection(lines[int(idx)]))):
                if any(abs(pt.x - c[0]) < 1e-7 and abs(pt.y - c[1]) < 1e-7 for c in shared_coords):
                    continue  # the roads join here, nothing overhead
                result.append(_clearance(road, st, pt, structure_kind(st.tags),
                                         st.name or st.ref, observations, n))
    return result


def height_sources(road_tags: dict[str, str]) -> list[Source]:
    out = []
    for key, label in (("maxheight", "OpenStreetMap"), ("maxheight:physical", "OpenStreetMap (measured)")):
        if key in road_tags:
            p = limits.height_m(road_tags[key])
            out.append(Source(label, p.value, road_tags[key], p.reason))
    return out


def _clearance(road: Way, st: Way | None, pt: Point, kind: str, st_name: str,
               observations: list[Source], n: int) -> Clearance:
    return Clearance(
        id=f"w{road.id}-{('s' + str(st.id)) if st else 'enc'}-{n}",
        lat=pt.y, lon=pt.x,
        road_way_id=road.id, road_name=road.name, road_ref=road.ref,
        road_class=road.tags.get("highway", ""),
        structure_way_id=st.id if st else None, structure_kind=kind, structure_name=st_name,
        sources=list(observations),
    )


# ---------------------------------------------------------------- NBI

def _tokens(*texts: str) -> set[str]:
    words = set()
    for t in texts:
        t = re.sub(r"(?<=[a-z])-(?=\d)", "", t.lower())   # "us-31" -> "us31"
        t = re.sub(r"\b(us|m|i)\s+(\d+)", r"\1\2", t)        # "us 31" -> "us31"
        words |= {w for w in re.findall(r"[a-z0-9]+", t) if w not in _STOP_WORDS}
    return words


def nbi_source(rec: NbiRecord) -> Source | None:
    """Item 54B as a clearance observation, or None if it doesn't describe a road underneath."""
    if rec.under_ref != "H":
        return None
    v = rec.under_clearance_m
    raw = f"054B={v}"
    if v is None or v <= 0:
        return Source("National Bridge Inventory", None, raw, "no underclearance recorded")
    if v >= NBI_UNLIMITED_M:
        return Source("National Bridge Inventory", NBI_UNLIMITED_M, raw)
    if v < limits.HEIGHT_RANGE_M[0]:
        return Source("National Bridge Inventory", None, raw, "implausible value")
    return Source("National Bridge Inventory", v, raw)


def attach_nbi(clearances: list[Clearance], structures_by_id: dict[int, Way],
               roads_by_id: dict[int, Way], nbi: list[NbiRecord]) -> list[Clearance]:
    """Adds each NBI underclearance to the best-matching spot. NBI records that
    match nothing become their own spot so the app still warns about them."""
    standalone: list[Clearance] = []
    road_bridge_spots = [c for c in clearances if c.structure_kind == "road bridge"]
    for rec in nbi:
        src = nbi_source(rec)
        if src is None:
            continue
        carried, under = _tokens(rec.carried), _tokens(rec.features)
        best, best_score = None, float("inf")
        for c in road_bridge_spots:
            d = haversine_m(rec.lon, rec.lat, c.lon, c.lat)
            if d > NBI_MATCH_RADIUS_M:
                continue
            st = structures_by_id.get(c.structure_way_id or -1)
            rd = roads_by_id.get(c.road_way_id or -1)
            score = d
            if st and carried & _tokens(st.name, st.ref):
                score -= NBI_NAME_BONUS_M
            if rd and under & _tokens(rd.name, rd.ref):
                score -= NBI_NAME_BONUS_M
            if score < best_score:
                best, best_score = c, score
        if best is not None:
            # 54B is the lowest clearance under the whole structure, so it applies
            # to every roadway passing under it: both carriageways of a divided
            # highway, its ramps, and the other OSM pieces of the same bridge.
            best_st = structures_by_id.get(best.structure_way_id or -1)
            best_tokens = _tokens(best_st.name, best_st.ref) if best_st else set()
            best_road_tokens = _tokens(best.road_name, best.road_ref)
            for c in road_bridge_spots:
                if c is best or haversine_m(rec.lon, rec.lat, c.lon, c.lat) > NBI_MATCH_RADIUS_M:
                    continue
                st = structures_by_id.get(c.structure_way_id or -1)
                same_bridge = c.structure_way_id == best.structure_way_id or bool(
                    st is not None and best_tokens and best_tokens & _tokens(st.name, st.ref))
                same_road = (c.road_class.endswith("_link")
                             or bool(best_road_tokens & _tokens(c.road_name, c.road_ref)))
                if same_bridge and same_road:
                    c.sources.append(src)
            best.sources.append(src)
        else:
            standalone.append(Clearance(
                id=f"nbi-{rec.structure_number.strip()}", lat=rec.lat, lon=rec.lon,
                road_way_id=None, road_name=rec.features.strip().title(), road_ref="", road_class="",
                structure_way_id=None, structure_kind="road bridge", structure_name=rec.carried.strip().title(),
                sources=[src],
            ))
    return clearances + standalone


def build(roads: list[Way], structures: list[Way], nbi: list[NbiRecord]) -> list[Clearance]:
    spots = find_underpasses(roads, structures)
    spots = attach_nbi(spots, {s.id: s for s in structures}, {r.id: r for r in roads}, nbi)
    return [c.merge() for c in spots]


def valhalla_height_patch(clearances: list[Clearance]) -> dict[int, str]:
    """way id -> maxheight tag value for the routing graph. Lowest known height per
    road way, rounded DOWN to the centimeter. Unknown spots are not patched: the
    phone excludes them at route time and asks the driver before using one."""
    lowest: dict[int, float] = {}
    for c in clearances:
        if c.status == "known" and c.road_way_id is not None and c.clearance_m is not None:
            lowest[c.road_way_id] = min(c.clearance_m, lowest.get(c.road_way_id, math.inf))
    return {wid: f"{math.floor(m * 100 + 1e-9) / 100:.2f}" for wid, m in lowest.items()}

"""Loading OSM ways and NBI bridge records."""
from __future__ import annotations

import json
import time
import urllib.parse
import urllib.request
from pathlib import Path

from .clearances import NbiRecord, Way, is_enclosed_road, is_structure, is_truck_road

USER_AGENT = "TruckNav-data-pipeline (personal, non-commercial)"
NBI_LAYER = ("https://services.arcgis.com/xOi1kZaI0eWDREZv/arcgis/rest/services/"
             "NTAD_National_Bridge_Inventory/FeatureServer/0/query")
NBI_FIELDS = ["STRUCTURE_NUMBER_008", "FACILITY_CARRIED_007", "FEATURES_DESC_006A",
              "VERT_CLR_UND_REF_054A", "VERT_CLR_UND_054B", "LATDD", "LONGDD", "DATE_OF_INSPECT_090"]


def _get_json(url: str, params: dict | None = None, data: bytes | None = None, retries: int = 4) -> dict:
    if params:
        url = f"{url}?{urllib.parse.urlencode(params)}"
    for attempt in range(retries):
        try:
            req = urllib.request.Request(url, data=data, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(req, timeout=180) as r:
                return json.load(r)
        except Exception:
            if attempt == retries - 1:
                raise
            time.sleep(5 * (attempt + 1))
    raise RuntimeError("unreachable")


# ---------------------------------------------------------------- NBI

def fetch_nbi(state_fips: str, county_code: str | None = None) -> list[dict]:
    """Raw NBI attribute rows for a state (optionally one county), paged."""
    where = f"STATE_CODE_001='{state_fips}'" + (f" AND COUNTY_CODE_003='{county_code}'" if county_code else "")
    rows, offset = [], 0
    while True:
        page = _get_json(NBI_LAYER, {
            "where": where, "outFields": ",".join(NBI_FIELDS), "returnGeometry": "false",
            "orderByFields": "OBJECTID", "resultOffset": offset, "resultRecordCount": 2000, "f": "json",
        })
        if "error" in page:
            raise RuntimeError(f"NBI query failed: {page['error']}")
        feats = page.get("features", [])
        rows += [f["attributes"] for f in feats]
        if not page.get("exceededTransferLimit") and len(feats) < 2000:
            return rows
        offset += len(feats)


def nbi_records(rows: list[dict]) -> list[NbiRecord]:
    out = []
    for a in rows:
        if a.get("LATDD") is None or a.get("LONGDD") is None:
            continue
        out.append(NbiRecord(
            structure_number=str(a.get("STRUCTURE_NUMBER_008") or ""),
            lat=float(a["LATDD"]), lon=float(a["LONGDD"]),
            under_ref=str(a.get("VERT_CLR_UND_REF_054A") or "").strip(),
            under_clearance_m=float(a["VERT_CLR_UND_054B"]) if a.get("VERT_CLR_UND_054B") is not None else 0.0,
            carried=str(a.get("FACILITY_CARRIED_007") or ""),
            features=str(a.get("FEATURES_DESC_006A") or ""),
            inspected=str(a.get("DATE_OF_INSPECT_090") or ""),
        ))
    return out


# ---------------------------------------------------------------- OSM via Overpass (small areas)

OVERPASS_SERVERS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
    "https://maps.mail.ru/osm/tools/overpass/api/interpreter",
]


def fetch_overpass(south: float, west: float, north: float, east: float) -> dict:
    """Bridges, enclosed roads, and only the roads within 30 m of a bridge (keeps the answer small)."""
    bbox = f"{south},{west},{north},{east}"
    q = f"""[out:json][timeout:300];
way["bridge"]["bridge"!="no"]({bbox})->.b;
(
  .b;
  way(around.b:30)["highway"];
  way["highway"]["tunnel"]({bbox});
  way["highway"]["covered"="yes"]({bbox});
);
out body geom;"""
    data = urllib.parse.urlencode({"data": q}).encode()
    last: Exception | None = None
    for server in OVERPASS_SERVERS:
        try:
            return _get_json(server, data=data, retries=2)
        except Exception as e:  # try the next public server
            last = e
    raise RuntimeError(f"all Overpass servers failed: {last}")


def ways_from_overpass(doc: dict) -> tuple[list[Way], list[Way]]:
    roads, structures = [], []
    for el in doc.get("elements", []):
        if el.get("type") != "way" or "geometry" not in el:
            continue
        w = Way(id=el["id"], tags=el.get("tags", {}),
                coords=[(g["lon"], g["lat"]) for g in el["geometry"]], node_ids=el.get("nodes", []))
        if is_structure(w.tags):
            structures.append(w)
        if is_truck_road(w.tags):
            roads.append(w)
    return roads, structures


# ---------------------------------------------------------------- OSM via PBF (whole states)

def ways_from_pbf(path: Path) -> tuple[list[Way], list[Way]]:
    """Two passes so memory stays small: collect every structure first, then keep
    only truck roads that are enclosed or come near a structure."""
    import osmium
    from shapely.geometry import LineString
    from shapely.strtree import STRtree

    def coords_of(w):
        out, ids = [], []
        for n in w.nodes:
            if n.location.valid():
                out.append((n.location.lon, n.location.lat)); ids.append(n.ref)
        return out, ids

    structures: list[Way] = []
    for w in osmium.FileProcessor(str(path)).with_locations().with_filter(osmium.filter.KeyFilter("bridge")):
        if w.is_way():
            tags = dict(w.tags)
            if is_structure(tags):
                c, ids = coords_of(w)
                if len(c) >= 2:
                    structures.append(Way(w.id, tags, c, ids))

    tree = STRtree([LineString(s.coords) for s in structures]) if structures else None
    roads: list[Way] = []
    for w in osmium.FileProcessor(str(path)).with_locations().with_filter(osmium.filter.KeyFilter("highway")):
        if not w.is_way():
            continue
        tags = dict(w.tags)
        if not is_truck_road(tags):
            continue
        c, ids = coords_of(w)
        if len(c) < 2:
            continue
        if is_enclosed_road(tags) or (tree is not None and len(tree.query(LineString(c))) > 0):
            roads.append(Way(w.id, tags, c, ids))
    return roads, structures

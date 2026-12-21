"""Route tests against a real Valhalla server built from the patched tiles.

Runs in the data workflow (VALHALLA_URL and PACK_DIR set). For every low
clearance in the region it asks for a route straight along the road under it
and checks the truck never passes underneath.
"""
from __future__ import annotations

import json
import math
import os
import sqlite3
import urllib.error
import urllib.request
from pathlib import Path

import pytest

VALHALLA = os.environ.get("VALHALLA_URL")
PACK = Path(os.environ.get("PACK_DIR", "pipeline/out/michigan"))
pytestmark = pytest.mark.skipif(not VALHALLA, reason="needs a running Valhalla (data workflow)")

INCH = 0.0254
WORKING_HEIGHT = (13 * 12 + 6 + 3) * INCH          # 13'6" + 3" buffer = 4.191 m
TRUCK = {"height": round(math.floor(WORKING_HEIGHT * 1000) / 1000 + 0.001, 3),  # 4.192 m, never under the buffer
         "width": 2.59, "length": 21.95, "weight": 36.29, "axle_load": 7.71, "axle_count": 5,
         "hazmat": False, "use_truck_route": 0.9}
PASS_DISTANCE_M = 8.0      # an edge of the road this close to the spot goes under it
MAX_CASES = 60             # keep the run short; spots are sorted lowest first
TRUCK_ROAD_CLASSES = ("motorway", "trunk", "primary", "secondary", "tertiary", "unclassified", "residential")


# ------------------------------------------------------------------ helpers

def decode6(s: str) -> list[tuple[float, float]]:
    coords, idx, lat, lon = [], 0, 0, 0
    while idx < len(s):
        for which in (0, 1):
            shift = result = 0
            while True:
                b = ord(s[idx]) - 63
                idx += 1
                result |= (b & 0x1F) << shift
                shift += 5
                if b < 0x20:
                    break
            d = ~(result >> 1) if result & 1 else result >> 1
            if which == 0:
                lat += d
            else:
                lon += d
        coords.append((lon / 1e6, lat / 1e6))
    return coords


def route(start, end, costing="truck", truck=None, exclude=None):
    """The route as (OSM way id, edge shape) pairs, or None if there is no route.
    Edges shorter than 5 m (a route just touching a road at its start) are ignored."""
    body = {
        "locations": [{"lon": start[0], "lat": start[1]}, {"lon": end[0], "lat": end[1]}],
        "costing": costing,
        "costing_options": {"truck": truck or TRUCK},
        "directions_type": "none",
    }
    if exclude:
        body["exclude_locations"] = exclude
    doc = _post("/route", body)
    if doc is None:
        return None
    edges = []
    for leg in doc["trip"]["legs"]:
        # Identify the roads the route used. Try the route's own costing first,
        # then car costing (no truck limits) in case the route started or ended
        # on an edge the truck costing itself would refuse.
        attrs = None
        attempts = list(dict.fromkeys([(costing, "edge_walk"), ("auto", "edge_walk"), ("auto", "map_snap")]))
        for trace_costing, match in attempts:
            attrs = _post("/trace_attributes", {
                "encoded_polyline": leg["shape"], "shape_match": match, "costing": trace_costing,
                "costing_options": {"truck": truck or TRUCK},
                "filters": {"attributes": ["edge.way_id", "edge.length", "edge.begin_shape_index",
                                           "edge.end_shape_index", "shape"], "action": "include"},
            })
            if attrs is not None:
                break
        if attrs is None:
            raise AssertionError("trace_attributes failed on a route Valhalla itself returned")
        pts = decode6(attrs["shape"])
        for e in attrs.get("edges", []):
            if e.get("length", 0) < 0.005 or "way_id" not in e:
                continue
            edges.append((e["way_id"], pts[e["begin_shape_index"]:e["end_shape_index"] + 1]))
    return edges


def passes_under(edges, way_id, pt) -> bool:
    """True if the route drives the given road through the spot."""
    return any(w == way_id and len(seg) >= 2 and distance_to_path_m(pt, seg) <= PASS_DISTANCE_M
               for w, seg in edges)


def _post(path, body):
    req = urllib.request.Request(f"{VALHALLA}{path}", data=json.dumps(body).encode(),
                                 headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        if e.code == 400:   # "no path could be found": an acceptable answer for a truck
            return None
        raise


def distance_to_path_m(pt, path) -> float:
    lon0, lat0 = pt
    kx, ky = 111_320 * math.cos(math.radians(lat0)), 110_540
    best = math.inf
    for (x1, y1), (x2, y2) in zip(path, path[1:]):
        ax, ay = (x1 - lon0) * kx, (y1 - lat0) * ky
        bx, by = (x2 - lon0) * kx, (y2 - lat0) * ky
        dx, dy = bx - ax, by - ay
        t = 0.0 if dx == dy == 0 else max(0.0, min(1.0, -(ax * dx + ay * dy) / (dx * dx + dy * dy)))
        best = min(best, math.hypot(ax + t * dx, ay + t * dy))
    return best


def _beyond(end, prev, meters):
    """A point `meters` past `end`, continuing in the direction prev -> end."""
    kx, ky = 111_320 * math.cos(math.radians(end[1])), 110_540
    dx, dy = (end[0] - prev[0]) * kx, (end[1] - prev[1]) * ky
    n = math.hypot(dx, dy) or 1.0
    return (end[0] + dx / n * meters / kx, end[1] + dy / n * meters / ky)


def far_ends(spot, coords, beyond_m=120.0, min_m=40.0):
    """Start and end points past both ends of the road under the spot, so the
    spot sits in the middle of the route. (Valhalla does not apply height
    limits to the edge a route starts or ends on; see docs/architecture.md.)"""
    if len(coords) < 2:
        return None
    a, b = _beyond(coords[0], coords[1], beyond_m), _beyond(coords[-1], coords[-2], beyond_m)
    def d(c):
        return distance_to_path_m(c, [(spot[0], spot[1]), (spot[0] + 1e-9, spot[1])])
    return (a, b) if d(a) >= min_m and d(b) >= min_m else None


def spots(where: str, params=()):
    db = sqlite3.connect(PACK / "clearances.sqlite")
    rows = db.execute(f"SELECT id, lon, lat, clearance_m, road_name, road_ref, road_class, road_way_id "
                      f"FROM clearances WHERE {where} AND road_way_id IS NOT NULL ORDER BY clearance_m",
                      params).fetchall()
    roads = json.loads((PACK / "spot_roads.json").read_text())
    for sid, lon, lat, h, name, ref, cls, way_id in rows:
        if sid in roads and cls in TRUCK_ROAD_CLASSES:
            ends = far_ends((lon, lat), roads[sid])
            if ends:
                yield sid, way_id, (lon, lat), h, f"{name or ref or cls} @ {lat:.5f},{lon:.5f}", ends


def check_avoids(cases, truck_for=lambda h: TRUCK, exclude_for=lambda pt: None):
    """Returns (exercised, failures). A case is only exercised when a car route
    uses the road under the spot; then the truck route must not use that road."""
    exercised, failures = 0, []
    for sid, way_id, pt, h, label, (a, b) in list(cases)[:MAX_CASES]:
        car = route(a, b, costing="auto")
        if not car or not passes_under(car, way_id, pt):
            continue
        exercised += 1
        truck = route(a, b, truck=truck_for(h), exclude=exclude_for(pt))
        if truck and passes_under(truck, way_id, pt):
            failures.append(f"{label} ({h if h else 'unknown'} m) way={way_id} id={sid}")
    return exercised, failures


# ------------------------------------------------------------------ tests

def test_valhalla_is_up():
    with urllib.request.urlopen(f"{VALHALLA}/status", timeout=30) as r:
        assert r.status == 200


def test_muskegon_to_whitehall_has_a_truck_route():
    path = route((-86.2484, 43.2342), (-86.3487, 43.4100))
    assert path and len(path) > 10


def test_truck_never_goes_under_a_known_low_clearance():
    cases = spots("status='known' AND clearance_m < ?", (WORKING_HEIGHT,))
    exercised, failures = check_avoids(cases)
    print(f"low clearances exercised: {exercised}")
    assert not failures, "truck routed under:\n" + "\n".join(failures)


def test_taller_test_truck_avoids_14ft_clearances():
    # Pretend the truck is 2" taller than each 13'9"-14'6" clearance.
    cases = spots("status='known' AND clearance_m >= ? AND clearance_m < ?", (WORKING_HEIGHT, 14.5 * 12 * INCH))
    exercised, failures = check_avoids(cases, truck_for=lambda h: {**TRUCK, "height": round(h + 0.05, 3)})
    print(f"14ft clearances exercised: {exercised}")
    assert exercised > 0, "no 14ft clearances were exercised: test data problem"
    assert not failures, "taller truck routed under:\n" + "\n".join(failures)


def test_unknown_clearances_are_avoided_with_exclude_locations():
    """The phone excludes unknown spots at route time. The exclude point must snap
    to the road UNDER the structure, not the bridge above it."""
    cases = spots("status='unknown'")
    exclude = lambda pt: [{"lon": pt[0], "lat": pt[1], "radius": 5,  # noqa: E731
                           "search_filter": {"exclude_bridge": True}}]
    exercised, failures = check_avoids(cases, exclude_for=exclude)
    print(f"unknown clearances exercised: {exercised}")
    assert not failures, "excluded unknown spot still used:\n" + "\n".join(failures)


def test_excluding_an_underpass_does_not_block_the_bridge_above():
    """Over-blocking check: excluding the road under a bridge must leave the road
    on top usable (otherwise every unknown county underpass would close US-31)."""
    db = sqlite3.connect(PACK / "clearances.sqlite")
    rows = db.execute("SELECT lon, lat, structure_way_id FROM clearances WHERE status='unknown' "
                      "AND structure_kind='road bridge' AND structure_way_id IS NOT NULL LIMIT 40").fetchall()
    roads = json.loads((PACK / "structure_roads.json").read_text())
    exercised = blocked = 0
    for lon, lat, sid in rows:
        coords = roads.get(str(sid))
        if not coords or len(coords) < 2:
            continue
        ends = far_ends((lon, lat), coords)
        if not ends:
            continue
        car = route(*ends, costing="auto")
        if not car or not passes_under(car, sid, (lon, lat)):
            continue
        exercised += 1
        truck = route(*ends,
                      exclude=[{"lon": lon, "lat": lat, "radius": 5, "search_filter": {"exclude_bridge": True}}])
        if not truck or not passes_under(truck, sid, (lon, lat)):
            blocked += 1
    print(f"bridges above unknown underpasses exercised: {exercised}, wrongly blocked: {blocked}")
    assert exercised == 0 or blocked / exercised < 0.1


def test_starting_on_a_road_with_a_low_bridge_ahead():
    """Valhalla does not apply height limits to the edge a route starts on. The
    phone therefore also excludes blocked clearances near the start. Check that
    this works: start right on the low road, exclude the spot, never pass under."""
    db = sqlite3.connect(PACK / "clearances.sqlite")
    rows = db.execute("SELECT id, lon, lat, clearance_m, road_way_id FROM clearances WHERE status='known' "
                      "AND clearance_m < ? AND road_way_id IS NOT NULL ORDER BY clearance_m LIMIT ?",
                      (WORKING_HEIGHT, MAX_CASES)).fetchall()
    roads = json.loads((PACK / "spot_roads.json").read_text())
    exercised, failures = 0, []
    for sid, lon, lat, h, way_id in rows:
        coords = roads.get(sid)
        ends = far_ends((lon, lat), coords) if coords else None
        if not ends:
            continue
        start, end = coords[0], ends[1]          # start ON the low road
        car = route(start, end, costing="auto")
        if not car or not passes_under(car, way_id, (lon, lat)):
            continue
        exercised += 1
        exclude = [{"lon": lon, "lat": lat, "radius": 5, "search_filter": {"exclude_bridge": True}}]
        truck = route(start, end, exclude=exclude)
        if truck and passes_under(truck, way_id, (lon, lat)):
            failures.append(f"{sid} ({h:.2f} m)")
    print(f"starts next to a low bridge exercised: {exercised}")
    assert not failures, "excluded low spot still used from a nearby start:\n" + "\n".join(failures)

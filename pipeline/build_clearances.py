"""Build the clearance database for a region.

  # one county, quick (Overpass API), for development and the driver's report
  python pipeline/build_clearances.py --bbox 43.12,-86.55,43.48,-85.79 --county 121 --out pipeline/out/muskegon

  # a whole state from a Geofabrik extract (CI)
  python pipeline/build_clearances.py --pbf michigan-latest.osm.pbf --out pipeline/out/michigan
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from truckdata import clearances, outputs, sources  # noqa: E402
from truckdata.limits import INCH  # noqa: E402

WORKING_HEIGHT_M = (13 * 12 + 6 + 3) * INCH   # 13'6" truck + 3" buffer
REPORT_BELOW_M = (14 * 12 + 6) * INCH          # list known heights under 14'6"


def main() -> None:
    ap = argparse.ArgumentParser()
    src = ap.add_mutually_exclusive_group(required=True)
    src.add_argument("--bbox", help="south,west,north,east (uses Overpass)")
    src.add_argument("--pbf", type=Path, help="OSM .pbf extract")
    ap.add_argument("--state", default="26", help="NBI state FIPS code (26 = Michigan)")
    ap.add_argument("--county", help="NBI county code to limit bridge records (121 = Muskegon)")
    ap.add_argument("--title", default="Low and unknown clearances")
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--nbi-cache", type=Path, help="reuse/save raw NBI rows here")
    args = ap.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)

    if args.bbox:
        s, w, n, e = (float(x) for x in args.bbox.split(","))
        roads, structures = sources.ways_from_overpass(sources.fetch_overpass(s, w, n, e))
    else:
        roads, structures = sources.ways_from_pbf(args.pbf)
    print(f"OSM: {len(roads)} candidate roads, {len(structures)} structures")

    if args.nbi_cache and args.nbi_cache.exists():
        rows = json.loads(args.nbi_cache.read_text())
    else:
        rows = sources.fetch_nbi(args.state, args.county)
        if args.nbi_cache:
            args.nbi_cache.write_text(json.dumps(rows))
    nbi = sources.nbi_records(rows)
    print(f"NBI: {len(nbi)} bridge records")

    spots = clearances.build(roads, structures, nbi)
    # Road shapes under each spot, so the route tests can drive straight at it.
    road_by_id = {r.id: r for r in roads}
    (args.out / "spot_roads.json").write_text(json.dumps({
        c.id: road_by_id[c.road_way_id].coords for c in spots if c.road_way_id in road_by_id
    }))
    struct_by_id = {s.id: s for s in structures}
    (args.out / "structure_roads.json").write_text(json.dumps({
        str(c.structure_way_id): struct_by_id[c.structure_way_id].coords
        for c in spots if c.structure_way_id in struct_by_id
    }))
    outputs.write_sqlite(spots, args.out / "clearances.sqlite")
    outputs.write_geojson(spots, args.out / "clearances.geojson")
    (args.out / "maxheight_patch.json").write_text(json.dumps(clearances.valhalla_height_patch(spots)))
    stats = outputs.write_report(spots, args.out / "clearance_report.md", args.title, WORKING_HEIGHT_M, REPORT_BELOW_M)
    (args.out / "stats.json").write_text(json.dumps(stats, indent=2))
    print(json.dumps(stats))


if __name__ == "__main__":
    main()

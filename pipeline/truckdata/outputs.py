"""Writing the clearance database, map overlay and the human-readable report."""
from __future__ import annotations

import json
import sqlite3
from dataclasses import asdict
from datetime import date
from pathlib import Path

from .clearances import Clearance
from .limits import feet_inches

SCHEMA_VERSION = 1


def write_sqlite(clearances: list[Clearance], path: Path, built_on: str | None = None) -> None:
    """clearances.sqlite for the phone: one row per spot plus an R*Tree index for
    'what's ahead of me' lookups."""
    path.unlink(missing_ok=True)
    db = sqlite3.connect(path)
    db.executescript("""
        CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
        CREATE TABLE clearances (
            rowid INTEGER PRIMARY KEY,
            id TEXT UNIQUE NOT NULL,
            lat REAL NOT NULL, lon REAL NOT NULL,
            road_way_id INTEGER, road_name TEXT, road_ref TEXT, road_class TEXT,
            structure_way_id INTEGER, structure_kind TEXT, structure_name TEXT,
            status TEXT NOT NULL CHECK (status IN ('known','unknown')),
            clearance_m REAL, lowest_reported_m REAL, governing_source TEXT,
            sources_json TEXT NOT NULL, reasons_json TEXT NOT NULL
        );
        CREATE INDEX clearances_way ON clearances(road_way_id);
        CREATE VIRTUAL TABLE clearances_rtree USING rtree(rowid, min_lat, max_lat, min_lon, max_lon);
    """)
    db.executemany("INSERT INTO meta VALUES (?, ?)", [
        ("schema_version", str(SCHEMA_VERSION)),
        ("built_on", built_on or date.today().isoformat()),
    ])
    for i, c in enumerate(clearances, start=1):
        db.execute("INSERT INTO clearances VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)", (
            i, c.id, c.lat, c.lon, c.road_way_id, c.road_name, c.road_ref, c.road_class,
            c.structure_way_id, c.structure_kind, c.structure_name, c.status, c.clearance_m,
            c.lowest_reported_m, c.governing_source,
            json.dumps([asdict(s) for s in c.sources]), json.dumps(c.reasons),
        ))
        db.execute("INSERT INTO clearances_rtree VALUES (?,?,?,?,?)", (i, c.lat, c.lat, c.lon, c.lon))
    db.commit()
    db.close()


def write_geojson(clearances: list[Clearance], path: Path) -> None:
    feats = [{
        "type": "Feature",
        "geometry": {"type": "Point", "coordinates": [round(c.lon, 7), round(c.lat, 7)]},
        "properties": {
            "id": c.id, "status": c.status, "clearance_m": c.clearance_m,
            "label": feet_inches(c.clearance_m) if c.clearance_m else "?",
            "road": c.road_name or c.road_ref, "over": c.structure_name, "kind": c.structure_kind,
            "source": c.governing_source,
        },
    } for c in clearances]
    path.write_text(json.dumps({"type": "FeatureCollection", "features": feats}))


def write_report(clearances: list[Clearance], path: Path, title: str, working_height_m: float,
                 show_known_below_m: float) -> dict:
    """Markdown list a driver can check against real signs."""
    all_unknown = [c for c in clearances if c.status == "unknown"]
    # Covered drive-throughs and building passages on service roads (gas station
    # canopies, bank drive-ups): avoided like any unknown, but listed separately.
    canopies = [c for c in all_unknown if c.road_class == "service" and c.structure_way_id is None]
    unknown = [c for c in all_unknown if c not in canopies]
    low = sorted([c for c in clearances if c.status == "known" and c.clearance_m < show_known_below_m],
                 key=lambda c: c.clearance_m)

    def road(c: Clearance) -> str:
        n = c.road_name or c.road_ref or c.road_class or "unnamed road"
        return n.replace("|", "/")

    def where(c: Clearance) -> str:
        return f"[{c.lat:.5f}, {c.lon:.5f}](https://www.openstreetmap.org/?mlat={c.lat:.6f}&mlon={c.lon:.6f}#map=18/{c.lat:.6f}/{c.lon:.6f})"

    lines = [
        f"# {title}", "",
        f"Generated {date.today().isoformat()} from OpenStreetMap and the National Bridge Inventory (June 2025 data).",
        f"Your working height is **{feet_inches(working_height_m)}** (truck + buffer).", "",
        f"- Spots where a road passes under something: **{len(clearances)}**",
        f"- With a known height under {feet_inches(show_known_below_m)}: **{len(low)}**",
        f"- With **no verified height** (the app avoids these): **{len(unknown)}**", "",
        "Check these against the posted signs when you drive past. Anything wrong can be fixed in the app.", "",
        f"## Known heights under {feet_inches(show_known_below_m)}", "",
        "| Height | Clears you? | Road underneath | Under | Source | Location |",
        "|---|---|---|---|---|---|",
    ]
    for c in low:
        ok = "yes" if c.clearance_m + 1e-6 >= working_height_m else "**NO**"
        lines.append(f"| {feet_inches(c.clearance_m)} | {ok} | {road(c)} | {c.structure_name or c.structure_kind} "
                     f"| {c.governing_source} | {where(c)} |")
    lines += ["", "## No verified height", "",
              "| Road underneath | Under | Why | Location |", "|---|---|---|---|"]
    for c in sorted(unknown, key=lambda c: (c.road_class, road(c))):
        why = "; ".join(c.reasons) or "no height listed"
        lines.append(f"| {road(c)} ({c.road_class or 'road'}) | {c.structure_name or c.structure_kind} | {why} | {where(c)} |")
    lines += ["", f"## Covered drive-throughs and building passages ({len(canopies)})", "",
              "Service roads under a roof (gas station canopies, drive-ups). Avoided unless you're going there.", ""]
    lines += [f"- {road(c)}: {where(c)}" for c in canopies]
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return {"spots": len(clearances), "low_known": len(low), "unknown": len(unknown),
            "covered_service": len(canopies)}

"""Write merged clearance heights into an OSM extract before Valhalla builds its tiles.

  python pipeline/patch_pbf.py michigan-latest.osm.pbf pipeline/out/michigan/maxheight_patch.json michigan-patched.osm.pbf

Each patched way gets maxheight = lowest known clearance (meters, rounded down).
The original value is kept as maxheight:source_osm so nothing is lost.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import osmium


def main(src: Path, patch_file: Path, dst: Path) -> None:
    patch = {int(k): v for k, v in json.loads(patch_file.read_text()).items()}
    dst.unlink(missing_ok=True)
    changed = 0
    with osmium.SimpleWriter(str(dst)) as writer:
        for obj in osmium.FileProcessor(str(src)):
            if obj.is_way() and obj.id in patch:
                tags = dict(obj.tags)
                if "maxheight" in tags:
                    tags["maxheight:source_osm"] = tags["maxheight"]
                tags["maxheight"] = patch[obj.id]
                writer.add(obj.replace(tags=tags))
                changed += 1
            else:
                writer.add(obj)
    print(f"patched maxheight on {changed} of {len(patch)} ways")
    if changed != len(patch):
        sys.exit(f"ERROR: {len(patch) - changed} patched ways were not found in {src}")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3]))

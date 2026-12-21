"""Writes the SideStore (AltStore-format) source that points the phone at the
newest TruckNav build. Used by .github/workflows/ios.yml."""
import argparse
import json
from datetime import datetime, timezone

p = argparse.ArgumentParser()
p.add_argument("--version", required=True)
p.add_argument("--build", required=True)
p.add_argument("--size", type=int, required=True)
p.add_argument("--url", required=True)
p.add_argument("--icon", required=True)
p.add_argument("--out", required=True)
a = p.parse_args()

source = {
    "name": "TruckNav",
    "identifier": "io.trucknav.source",
    "subtitle": "Truck-safe GPS",
    "iconURL": a.icon,
    "apps": [{
        "name": "TruckNav",
        "bundleIdentifier": "io.trucknav.TruckNav",
        "developerName": "TruckNav",
        "subtitle": "Truck-safe GPS for a 13'6\" semi",
        "localizedDescription": "Personal truck GPS. Supplements, and does not replace, posted signs and the driver's judgment.",
        "iconURL": a.icon,
        "tintColor": "#FF9500",
        "category": "navigation",
        "versions": [{
            "version": a.version,
            "buildVersion": a.build,
            "date": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "size": a.size,
            "downloadURL": a.url,
            "minOSVersion": "17.0",
        }],
        "appPermissions": {
            "entitlements": [],
            "privacy": {
                "NSLocationWhenInUseUsageDescription": "Shows your position, speed and the truck restrictions ahead.",
                "NSLocationAlwaysAndWhenInUseUsageDescription": "Keeps guiding you while the screen is off.",
            },
        },
    }],
    "news": [],
}
with open(a.out, "w", encoding="utf-8") as f:
    json.dump(source, f, indent=2)
print(json.dumps(source["apps"][0]["versions"][0]))

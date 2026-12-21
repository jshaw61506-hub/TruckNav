# TruckNav

A personal truck-safe GPS for iPhone, built for a 13'6" semi (53' trailer, 80,000 lb), starting in West Michigan.

> **Safety notice.** TruckNav supplements, and does not replace, posted signs and the driver's judgment.
> Map and restriction data can be missing, wrong or out of date. Always obey posted clearances, weight limits and truck restrictions.

## What's here

| Path | What it is |
|---|---|
| `docs/research.md` | Phase 1 research: data sources, routing engines, costs |
| `docs/architecture.md` | Phase 2 plan: how the app and its data fit together |
| `Packages/TruckRules` | The safety core: units, restriction merging, height/weight hard blocks, route checking, rerouting rules. Tested on every push. |

## How it's built

There is no Mac involved. GitHub's free machines run the tests (Linux) and build the iPhone app (macOS). The app is installed with SideStore using a free Apple ID.

API keys are never stored in this repository. Optional keys (traffic, cross-check routing) are entered in the app's Settings and kept in the iPhone Keychain.

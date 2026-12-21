import sqlite3
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from truckdata import clearances as C  # noqa: E402
from truckdata import limits, outputs  # noqa: E402
from truckdata.clearances import NbiRecord, Way  # noqa: E402

INCH = limits.INCH


# ------------------------------------------------------------ limits (same cases as the Swift tests)

@pytest.mark.parametrize("raw", ["13'6\"", "13' 6\"", "13'6", "13ft 6in", "13 ft 6 in", "13 feet 6 inches",
                                 "13\u20326\u2033", "13\u20196\u201d", "13'6''", "162\"", "162 in", "13.5'"])
def test_feet_and_inches(raw):
    assert limits.height_m(raw).value == pytest.approx(162 * INCH)


@pytest.mark.parametrize("raw,m", [("4.11", 4.11), ("4.11 m", 4.11), ("4,11", 4.11), ("3.8m", 3.8)])
def test_metric(raw, m):
    assert limits.height_m(raw).value == pytest.approx(m)


@pytest.mark.parametrize("raw", ["default", "none", "below_default", "no_indications", "", "  ", "low",
                                 "13'6\" approx", "abc", "13'13\"", "13.5'6\"", "13", "135", "0.5", "14'0\";junk"])
def test_unreadable_is_unknown(raw):
    assert limits.height_m(raw).value is None


def test_multiple_values_take_lowest():
    assert limits.height_m("14'0\";13'2\"").value == pytest.approx(158 * INCH)


def test_weights():
    assert limits.weight_t("20").value == pytest.approx(20)
    assert limits.weight_t("40 st").value == pytest.approx(36.2873896)
    assert limits.weight_t("80000 lbs").value == pytest.approx(36.2873896)
    assert limits.weight_t("heavy").value is None


def test_display_rounds_down():
    assert limits.feet_inches(4.11) == "13'5\""
    assert limits.feet_inches(162 * INCH) == "13'6\""


# ------------------------------------------------------------ geometry fixtures
# A plain cross: "Main St" runs west-east, a bridge runs south-north over it.

def road(id_, tags=None, coords=((0.0, 0.0), (0.01, 0.0)), nodes=(1, 2)):
    t = {"highway": "secondary", "name": "Main St"}
    t.update(tags or {})
    return Way(id_, t, list(coords), list(nodes))


def bridge(id_, tags=None, coords=((0.005, -0.005), (0.005, 0.005)), nodes=(10, 11)):
    t = {"highway": "primary", "bridge": "yes", "ref": "US 31"}
    t.update(tags or {})
    return Way(id_, t, list(coords), list(nodes))


def one(spots):
    assert len(spots) == 1, spots
    return spots[0]


def test_road_under_bridge_without_height_is_unknown():
    c = one(C.build([road(1)], [bridge(2)], []))
    assert c.status == "unknown"
    assert c.clearance_m is None
    assert c.structure_kind == "road bridge"
    assert (c.lon, c.lat) == pytest.approx((0.005, 0.0))


def test_osm_height_is_used():
    c = one(C.build([road(1, {"maxheight": "13'0\""})], [bridge(2)], []))
    assert c.status == "known" and c.clearance_m == pytest.approx(156 * INCH)


def test_lowest_of_signed_and_measured():
    c = one(C.build([road(1, {"maxheight": "4.27", "maxheight:physical": "4.20"})], [bridge(2)], []))
    assert c.clearance_m == pytest.approx(4.20) and c.governing_source == "OpenStreetMap (measured)"


def test_unreadable_tag_makes_spot_unknown():
    c = one(C.build([road(1, {"maxheight": "default"})], [bridge(2)], []))
    assert c.status == "unknown" and "special value" in c.reasons[0]


def test_railroad_bridge_is_found():
    rail = Way(3, {"railway": "rail", "bridge": "yes"}, [(0.005, -0.005), (0.005, 0.005)], [20, 21])
    c = one(C.build([road(1)], [rail], []))
    assert c.structure_kind == "railroad bridge" and c.status == "unknown"


def test_pedestrian_bridge_is_found():
    foot = bridge(4, {"highway": "footway"})
    assert one(C.build([road(1)], [foot], [])).structure_kind == "pedestrian bridge"


def test_connected_ramp_is_not_an_underpass():
    # The bridge's end node is a node of the road: they join, nothing is overhead.
    ramp = bridge(5, coords=((0.005, 0.0), (0.005, 0.005)), nodes=(2, 11))
    rd = road(1, coords=((0.0, 0.0), (0.005, 0.0), (0.01, 0.0)), nodes=(1, 2, 3))
    assert C.build([rd], [ramp], []) == []


def test_layers_decide_what_is_on_top():
    under_by_layer = road(1, {"layer": "2"})       # road is above the "bridge"
    assert C.build([under_by_layer], [bridge(2)], []) == []
    tunnel = road(1, {"tunnel": "yes"})            # enclosed road: its own spot, plus the bridge
    kinds = sorted(c.structure_kind for c in C.build([tunnel], [bridge(2)], []))
    assert kinds == ["road bridge", "tunnel or covered road"]


def test_footways_and_tracks_are_not_truck_roads():
    for hw in ("footway", "cycleway", "track", "path"):
        assert C.build([road(1, {"highway": hw})], [bridge(2)], []) == []


def nbi(clear_m, lat=0.0002, lon=0.005, ref="H", carried="US-31 NB", features="MAIN ST"):
    return NbiRecord("MI-TEST", lat, lon, ref, clear_m, carried, features)


def test_nbi_height_is_attached_and_lower_wins():
    c = one(C.build([road(1, {"maxheight": "14'6\""})], [bridge(2)], [nbi(4.37)]))
    assert c.status == "known"
    assert c.clearance_m == pytest.approx(4.37)
    assert c.governing_source == "National Bridge Inventory"


def test_nbi_alone_settles_an_untagged_spot():
    c = one(C.build([road(1)], [bridge(2)], [nbi(4.39)]))
    assert c.status == "known" and c.clearance_m == pytest.approx(4.39)


def test_nbi_far_away_becomes_its_own_spot():
    spots = C.build([road(1)], [bridge(2)], [nbi(4.0, lat=0.05)])
    assert len(spots) == 2
    standalone = [s for s in spots if s.id.startswith("nbi-")][0]
    assert standalone.status == "known" and standalone.clearance_m == pytest.approx(4.0)


def test_nbi_without_a_road_underneath_is_ignored():
    assert one(C.build([road(1)], [bridge(2)], [nbi(4.0, ref="R")])).status == "unknown"
    assert one(C.build([road(1)], [bridge(2)], [nbi(4.0, ref="N")])).status == "unknown"


def test_nbi_zero_means_not_recorded():
    c = one(C.build([road(1)], [bridge(2)], [nbi(0.0)]))
    assert c.status == "unknown"


def test_nbi_matches_the_named_twin_bridge():
    nb = bridge(2, {"ref": "US 31", "name": "Northbound"}, coords=((0.005, -0.005), (0.005, 0.005)), nodes=(10, 11))
    sb = bridge(3, {"ref": "M 120"}, coords=((0.0054, -0.005), (0.0054, 0.005)), nodes=(12, 13))
    spots = C.build([road(1)], [nb, sb], [nbi(4.37, lon=0.0052, carried="US-31 NB")])
    by_struct = {s.structure_way_id: s for s in spots}
    assert by_struct[2].status == "known"
    assert by_struct[3].status == "unknown"


def test_nbi_applies_to_both_carriageways_and_ramps_under_one_bridge():
    eb = road(1, {"highway": "motorway", "ref": "I 96", "name": ""}, coords=((0.0, 0.0), (0.01, 0.0)), nodes=(1, 2))
    wb = road(2, {"highway": "motorway", "ref": "I 96", "name": ""}, coords=((0.0, 0.0003), (0.01, 0.0003)), nodes=(3, 4))
    ramp = road(3, {"highway": "motorway_link", "name": ""}, coords=((0.0, 0.0006), (0.01, 0.0006)), nodes=(5, 6))
    other = road(4, {"highway": "secondary", "name": "Hile Rd"}, coords=((0.0, -0.0004), (0.01, -0.0004)), nodes=(7, 8))
    over = bridge(9, {"name": "Sternberg Road", "ref": "", "highway": "secondary"})
    spots = C.build([eb, wb, ramp, other], [over],
                    [nbi(4.90, lat=0.0001, carried="STERNBERG RD", features="I-96")])
    by_road = {s.road_way_id: s for s in spots}
    assert by_road[1].status == by_road[2].status == by_road[3].status == "known"
    assert by_road[2].clearance_m == pytest.approx(4.90)
    assert by_road[4].status == "unknown", "a different road under the bridge does not inherit the height"


def test_valhalla_patch_rounds_down_and_skips_unknowns():
    spots = C.build([road(1, {"maxheight": "4.378"}), road(7, coords=((0.0, 0.001), (0.01, 0.001)), nodes=(5, 6))],
                    [bridge(2)], [])
    patch = C.valhalla_height_patch(spots)
    assert patch == {1: "4.37"}


def test_sqlite_output(tmp_path):
    spots = C.build([road(1, {"maxheight": "13'0\""})], [bridge(2)], [])
    db = tmp_path / "c.sqlite"
    outputs.write_sqlite(spots, db)
    con = sqlite3.connect(db)
    assert con.execute("SELECT status, round(clearance_m, 4) FROM clearances").fetchall() == [("known", 3.9624)]
    near = con.execute("SELECT count(*) FROM clearances_rtree WHERE min_lat > -0.01 AND max_lat < 0.01 "
                       "AND min_lon > 0 AND max_lon < 0.01").fetchone()[0]
    assert near == 1

"""Reading posted limits from OSM tags.

Mirrors Packages/TruckRules/Sources/TruckRules/LimitParsing.swift: anything
ambiguous is "unknown" and never treated as unlimited. Both sides are tested
against the same cases.
"""
from __future__ import annotations

import re
from dataclasses import dataclass

INCH = 0.0254
HEIGHT_RANGE_M = (1.5, 7.0)
WEIGHT_RANGE_T = (0.5, 200.0)
SHORT_TON_T = 0.90718474
POUND_T = 0.00045359237

SPECIAL_WORDS = {
    "default", "none", "below_default", "no_indications", "unknown",
    "unsigned", "signed", "yes", "no",
}

_FEET = re.compile(r"""^(\d+(?:\.\d+)?)\s*(?:'|ft|feet|foot)\s*(?:(\d+(?:\.\d+)?)\s*(?:"|in|inch|inches)?)?$""")
_INCHES = re.compile(r"""^(\d+(?:\.\d+)?)\s*(?:"|in|inch|inches)$""")
_METERS = re.compile(r"""^(\d+(?:\.\d+)?)\s*(?:m|meter|meters|metre|metres)?$""")
_WEIGHT = re.compile(r"""^(\d+(?:\.\d+)?)\s*(t|tonnes?|tons?|st|short tons?|lbs?|pounds?|kg)?$""")


@dataclass(frozen=True)
class Parsed:
    """A readable value, or None with the reason it couldn't be read."""
    value: float | None
    reason: str = ""

    @property
    def known(self) -> bool:
        return self.value is not None


def _normalize(raw: str) -> str:
    s = raw.strip().lower()
    for ch in ("\u2032", "\u2019", "\u2018", "`", "\u00b4"):
        s = s.replace(ch, "'")
    for ch in ("\u2033", "\u201c", "\u201d", "''"):
        s = s.replace(ch, '"')
    return s


def _single_length_m(s: str) -> float | None:
    m = _FEET.match(s)
    if m:
        feet_s, inch_s = m.group(1), m.group(2) or ""
        inches = float(inch_s) if inch_s else 0.0
        if inches >= 12 or ("." in feet_s and inch_s):
            return None
        return (float(feet_s) * 12 + inches) * INCH
    m = _INCHES.match(s)
    if m:
        return float(m.group(1)) * INCH
    m = _METERS.match(s.replace(",", "."))
    if m:
        return float(m.group(1))
    return None


def _single_weight_t(s: str) -> float | None:
    m = _WEIGHT.match(s.replace(",", "."))
    if not m:
        return None
    n, unit = float(m.group(1)), m.group(2) or ""
    if unit in ("", "t", "tonne", "tonnes"):
        return n
    if unit in ("st", "short ton", "short tons", "ton", "tons"):
        return n * SHORT_TON_T  # US signs mean short tons
    if unit in ("lb", "lbs", "pound", "pounds"):
        return n * POUND_T
    if unit == "kg":
        return n / 1000
    return None


def _parse(raw: str | None, single, lo: float, hi: float) -> Parsed:
    if raw is None:
        return Parsed(None, "missing")
    s = _normalize(raw)
    if not s:
        return Parsed(None, "empty")
    if s in SPECIAL_WORDS:
        return Parsed(None, f"special value '{s}'")
    values = []
    for part in s.split(";"):
        v = single(part.strip())
        if v is None or not (lo <= v <= hi):
            return Parsed(None, f"unreadable '{raw}'")
        values.append(v)
    return Parsed(min(values))


def height_m(raw: str | None) -> Parsed:
    return _parse(raw, _single_length_m, *HEIGHT_RANGE_M)


def weight_t(raw: str | None) -> Parsed:
    return _parse(raw, _single_weight_t, *WEIGHT_RANGE_T)


def feet_inches(meters: float) -> str:
    """Display rounded DOWN to whole inches, never higher than the real value."""
    total = int(meters / INCH + 1e-6)
    return f"{total // 12}'{total % 12}\""

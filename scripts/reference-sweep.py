#!/usr/bin/env python3
"""Independent reference for the shared home-status rules (TASK 011-B).

Written from the written rules (docs/DESIGN.md "시간과 상태 규칙", docs/ARCHITECTURE.md "막차 계산",
shared/api-contracts/journey.schema.json, docs/RULES_REFERENCE.md), NOT ported from any app. Uses only
the Python standard library (zoneinfo for Europe/Paris), so it shares no code, no date library and no
time-zone database with the Swift, Kotlin, C and C# cores.

Output: one line per fixture and minute, from 60 min before to 90 min after the fixture's "now":
  fixture|utc|paris HH:MM|mochi|reason|remaining|recommended[+1]|route start|arrival[+1]|next|legend|service day
  next = HH:MM/inMinutes/catch/last-or-empty, or "-"

Usage: python3 -I scripts/reference-sweep.py [--out FILE] [--check FILE]
"""
import argparse
import glob
import json
import os
import sys
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

PARIS = ZoneInfo("Europe/Paris")
SAFETY_MARGIN_MIN = 5       # recommended departure = route start - 5 min (walk already inside route start)
CATCH_MARGIN_MIN = 2        # next train: slack = in - walk; >= 2 catchable, 0..1 tight, < 0 too late
IDLE_ABOVE_MIN = 30         # > 30 min left: IDLE
READY_FROM_MIN = 10         # 10..30: READY, 0..9: RUN
SERVICE_DAY_END_HOUR = 4    # before 04:00 the service day is the previous calendar day
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIXTURE_ORDER = ["normal", "after-midnight", "dst-spring", "dst-autumn", "transfer-fail",
                 "no-route", "permission-denied", "api-error", "stale-data", "unknown"]


def parse(s):
    return datetime.fromisoformat(s) if s else None


def minutes(a, b):
    """Whole minutes from a to b (instants; all fixture times and sweep steps are on whole minutes)."""
    secs = int((b - a).total_seconds())
    assert secs % 60 == 0, (a, b)
    return secs // 60


def hm(t):
    return t.astimezone(PARIS).strftime("%H:%M")


def next_day(now, t):
    """'+1': now is before midnight and the shown time is after it (Paris calendar days)."""
    return t.astimezone(PARIS).date() > now.astimezone(PARIS).date()


def service_day(t):
    p = t.astimezone(PARIS)
    d = p.date()
    if p.hour < SERVICE_DAY_END_HOUR:
        d -= timedelta(days=1)
    return d.isoformat()


def journey_valid(j):
    legs = j.get("legs") or []
    if not legs:
        return False
    for leg in legs:
        if parse(leg["arrival"]) < parse(leg["departure"]):
            return False
    for a, b in zip(legs, legs[1:]):
        if parse(b["departure"]) < parse(a["arrival"]):
            return False   # impossible transfer: next leg leaves before this one arrives
    if parse(j["departure"]) != parse(legs[0]["departure"]) or parse(j["arrival"]) != parse(legs[-1]["arrival"]):
        return False
    return True


def catch_status(in_min, walk):
    slack = in_min - walk
    if slack >= CATCH_MARGIN_MIN:
        return "catchable"
    if slack >= 0:
        return "tight"
    return "tooLate"


def status(s, now):
    """Returns the sweep columns after the Paris clock, for one instant."""
    cond = s.get("condition")
    reason = {"noData": "noData", "apiError": "apiError", "noRoute": "noRoute",
              "locationDenied": "locationDenied"}.get(cond)
    j = s.get("journey")
    mochi, remaining, rec_s, start_s, arr_s, nxt, legend = "UNKNOWN", "-", "-", "-", "-", "-", ""
    if reason is None and (j is None or not journey_valid(j)):
        reason = "transferInvalid" if j else "noRoute"
    if reason is None:
        start, arr = parse(j["departure"]), parse(j["arrival"])
        rec = start - timedelta(minutes=SAFETY_MARGIN_MIN)
        r = minutes(now, rec)
        if now > start:
            if j.get("isLastOfService"):
                mochi = "MISSED"
            else:
                mochi, reason = "UNKNOWN", "notLast"
        elif r < 0:
            mochi = "DEADLINE_PASSED"
        elif r < READY_FROM_MIN:
            mochi = "RUN"
        elif r <= IDLE_ABOVE_MIN:
            mochi = "READY"
        else:
            mochi = "IDLE"
        if reason is None and mochi != "MISSED":
            remaining = str(r)
            rec_s = hm(rec) + ("+1" if next_day(now, rec) else "")
            start_s = hm(start)
            arr_s = hm(arr) + ("+1" if next_day(now, arr) else "")
            shown = [rec, start, arr]
            nd = s.get("nextDepartures")
            if nd:
                upcoming = [parse(t) for t in nd["times"] if parse(t) > now]
                if upcoming:
                    t = min(upcoming)
                    in_min = minutes(now, t)
                    boarding = [parse(l["departure"]) for l in j["legs"] if l.get("line") == nd["line"]]
                    last = "last" if j.get("isLastOfService") and boarding and t == boarding[0] else ""
                    nxt = f"{hm(t)}/{in_min}/{catch_status(in_min, nd['walkMinutes'])}/{last}"
                    shown.append(t)
            legend = "legend" if any(next_day(now, x) for x in shown) else ""
        elif mochi == "MISSED":
            start_s = hm(start)
            arr_s = hm(arr) + ("+1" if next_day(now, arr) else "")
            legend = "legend" if any(next_day(now, x) for x in (start, arr)) else ""
    return mochi, reason or "-", remaining, rec_s, start_s, arr_s, nxt, legend


def sweep():
    out = []
    for name in FIXTURE_ORDER:
        with open(os.path.join(ROOT, "shared", "test-fixtures", name + ".json"), encoding="utf-8") as f:
            s = json.load(f)
        now0 = parse(s.get("now"))
        if now0 is None:
            continue
        for m in range(-60, 91):
            t = now0 + timedelta(minutes=m)
            cols = status(s, t)
            utc = t.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%MZ")
            out.append("|".join([name, utc, hm(t), *cols, service_day(t)]))
    return "\n".join(out) + "\n"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out")
    ap.add_argument("--check")
    a = ap.parse_args()
    names = sorted(os.path.basename(p)[:-5] for p in glob.glob(os.path.join(ROOT, "shared", "test-fixtures", "*.json")))
    if names != sorted(FIXTURE_ORDER):
        sys.exit(f"fixture set changed: {names}")
    text = sweep()
    if a.out:
        with open(a.out, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
    if a.check:
        with open(a.check, encoding="utf-8") as f:
            other = f.read().splitlines()
        mine = text.splitlines()
        diffs = [(i, x, y) for i, (x, y) in enumerate(zip(mine, other)) if x != y]
        print(f"reference {len(mine)} lines, other {len(other)} lines, {len(diffs)} differing lines")
        for i, x, y in diffs[:15]:
            print(f"  line {i + 1}\n    ref:   {x}\n    other: {y}")
        sys.exit(0 if not diffs and len(mine) == len(other) else 1)
    if not a.out:
        sys.stdout.write(text)


if __name__ == "__main__":
    main()

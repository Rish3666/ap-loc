#!/usr/bin/env python3
"""Export compact offline Wi-Fi room fingerprint model for Campus Mapper mobile app.

Implements the audited Phase 2 algorithm:
  Centroid Median Cosine (`powed_e`, imputed missing RSSI = -100 dBm, `bssid[:16]` max)
  Verified LOSO score on Law-block survey: 96/102 (94.1%) room, 101/102 (99.0%) floor.

Outputs zero raw scan rows and zero PII (only per-room AP median dBm centroids).
"""

from __future__ import annotations

import argparse
import json
import math
from collections import defaultdict
from pathlib import Path

CAMPUS_SSIDS = [
    "WOU_SMgmt",
    "WoU_Students",
    "WoUniversity Mgmt",
    "WoUniversity Students",
]
CAMPUS_SSID_SET = set(CAMPUS_SSIDS)
MISS_DBM = -100.0
POW_EXP = math.e

# Canonical display names keyed by normalized (floor, room_lower).
DISPLAY_ROOM_OVERRIDES: dict[str, str] = {
    "tutotial room 1": "Tutorial room 1",
    "tutorial room 1": "Tutorial room 1",
    "tutorial room 2": "Tutorial room 2",
    "classroom 201": "Classroom 201",
    "classroom 202": "Classroom 202",
    "classroom 203": "Classroom 203",
    "classroom 204": "Classroom 204",
    "classroom 205": "Classroom 205",
    "classroom 206": "Classroom 206",
    "classroom 207": "Classroom 207",
    "classroom 301": "Classroom 301",
    "classroom 302": "Classroom 302",
    "classroom 303": "Classroom 303",
    "classroom 304": "Classroom 304",
    "306": "Classroom 306",
    "classroom 401": "Classroom 401",
    "classroom 402": "Classroom 402",
    "computer lab": "Computer Lab",
    "language lab & arbitration centre": "Language Lab & Arbitration Centre",
    "faculty room 2": "Faculty room 2",
    "seminar hall": "Seminar Hall",
    "moot court (e-008)": "Moot Court (E-008)",
    "e-010 (boys common room)": "E-010 (Boys Common Room)",
    "e-013 (library)": "E-013 (Library)",
    "administration & examination department (e-014)": (
        "Administration & Examination Department (E-014)"
    ),
    # New-block display names (case-only normalization keeps raw wording).
    "environment lab surveying lab": "Environment Lab Surveying Lab",
    "staff room (2nd floor)": "Staff Room (2nd Floor)",
    "x-gen innovation lab": "X-Gen Innovation Lab",
    "faculty hall (3rd floor)": "Faculty Hall (3rd Floor)",
    "f-411 (sot office)": "F-411 (SOT Office)",
}


def normalize_building(raw: str) -> str:
    clean = raw.strip()
    if clean.lower() == "law-block":
        return "Law-block"
    if clean.lower() == "new-block":
        return "New-block"
    return clean


def normalize_room_key(raw: str) -> str:
    rm = raw.strip().lower()
    if rm == "tutotial room 1":
        return "tutorial room 1"
    return rm


def display_room_name(raw: str, norm_key: str) -> str:
    if norm_key in DISPLAY_ROOM_OVERRIDES:
        return DISPLAY_ROOM_OVERRIDES[norm_key]
    return raw.strip()


def powed(rssi_dbm: float, miss_dbm: float = MISS_DBM, exp: float = POW_EXP) -> float:
    if rssi_dbm <= miss_dbm:
        return 0.0
    x = (rssi_dbm - miss_dbm) / (-miss_dbm)
    return x**exp


def median(values: list[float]) -> float:
    s = sorted(values)
    n = len(s)
    mid = n // 2
    if n % 2 == 1:
        return s[mid]
    return 0.5 * (s[mid - 1] + s[mid])


def compact_number(val: float) -> int | float:
    if val == int(val):
        return int(val)
    return round(val, 2)


def load_scans(input_path: Path) -> list[dict]:
    with input_path.open("r", encoding="utf-8") as f:
        data = json.load(f)
    rows = data["rows"] if isinstance(data, dict) and "rows" in data else data

    grouped: dict[str, dict] = {}
    for r in rows:
        ssid = str(r.get("ssid", ""))
        if ssid not in CAMPUS_SSID_SET:
            continue
        scan_id = str(r["scan_id"])
        building = normalize_building(str(r["building"]))
        floor = str(r["floor"]).strip()
        raw_room = str(r["room"])
        room_key = normalize_room_key(raw_room)
        bssid_key = str(r["bssid"]).strip().lower()[:16]
        rssi = float(r["rssi_dbm"])

        entry = grouped.setdefault(
            scan_id,
            {
                "scan_id": scan_id,
                "building": building,
                "floor": floor,
                "room_key": room_key,
                "room_display": display_room_name(raw_room, room_key),
                "aps": {},
            },
        )
        prev = entry["aps"].get(bssid_key)
        if prev is None or rssi > prev:
            entry["aps"][bssid_key] = rssi

    return [grouped[sid] for sid in sorted(grouped)]


def build_room_centroids(scans: list[dict]) -> list[dict]:
    by_room: dict[tuple[str, str, str], list[dict]] = defaultdict(list)
    display_map: dict[tuple[str, str, str], str] = {}
    for s in scans:
        key = (s["building"], s["floor"], s["room_key"])
        by_room[key].append(s["aps"])
        display_map[key] = s["room_display"]

    def sort_key(item: tuple[str, str, str]) -> tuple[str, int, str]:
        b, fl, rk = item
        return (b, int(fl) if fl.isdigit() else 999, rk)

    rooms = []
    for key in sorted(by_room, key=sort_key):
        building, floor, room_key = key
        aps_list = by_room[key]
        all_keys = sorted(set().union(*(a.keys() for a in aps_list)))
        centroid_aps: dict[str, int | float] = {}
        norm_sq = 0.0
        for ap_k in all_keys:
            vals = [a.get(ap_k, MISS_DBM) for a in aps_list]
            med = median(vals)
            if med > MISS_DBM:
                stored = compact_number(med)
                centroid_aps[ap_k] = stored
                p = powed(float(stored))
                norm_sq += p * p
        rooms.append(
            {
                "building": building,
                "floor": floor,
                "room": display_map[key],
                "scan_count": len(aps_list),
                "norm": round(math.sqrt(norm_sq), 6),
                "aps": centroid_aps,
            }
        )
    return rooms


def predict_from_centroids(rooms: list[dict], query_aps: dict[str, float]) -> list[tuple[float, dict]]:
    q_pow: dict[str, float] = {}
    q_norm_sq = 0.0
    for k, rssi in query_aps.items():
        p = powed(rssi)
        if p > 0.0:
            q_pow[k] = p
            q_norm_sq += p * p
    q_norm = math.sqrt(q_norm_sq)

    scored = []
    for rm in rooms:
        r_norm = rm["norm"]
        if q_norm == 0.0 or r_norm == 0.0:
            score = 0.0
        else:
            dot = 0.0
            r_aps = rm["aps"]
            for k, qp in q_pow.items():
                rv = r_aps.get(k)
                if rv is not None:
                    dot += qp * powed(float(rv))
            score = dot / (q_norm * r_norm)
        scored.append((score, rm))
    scored.sort(key=lambda x: (-x[0], x[1]["floor"], x[1]["room"]))
    return scored


def verify_loso(scans: list[dict]) -> tuple[int, int, int, int]:
    room_ok = 0
    floor_ok = 0
    top3_ok = 0
    for i in range(len(scans)):
        train = scans[:i] + scans[i + 1 :]
        q = scans[i]
        rooms = build_room_centroids(train)
        ranked = predict_from_centroids(rooms, q["aps"])
        true_key = (q["building"], q["floor"], q["room_display"])
        pred_keys = [(r["building"], r["floor"], r["room"]) for _, r in ranked]
        if pred_keys[0] == true_key:
            room_ok += 1
        if pred_keys[0][1] == true_key[1]:
            floor_ok += 1
        if true_key in pred_keys[:3]:
            top3_ok += 1
    return room_ok, floor_ok, top3_ok, len(scans)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--input",
        type=Path,
        default=Path(
            "/Users/rishvarma/.gemini/antigravity-cli/brain/"
            "fa002a9c-4d10-4fff-a108-2b00c29ea42e/scratch/survey_scans.json"
        ),
        help="Path to survey_scans.json input",
    )
    parser.add_argument(
        "--output",
        type=Path,
        default=Path(__file__).resolve().parent.parent / "mobile" / "assets" / "room_model.json",
        help="Path to write room_model.json",
    )
    parser.add_argument(
        "--skip-verify",
        action="store_true",
        help="Skip internal LOSO verification pass",
    )
    args = parser.parse_args()

    scans = load_scans(args.input)
    rooms = build_room_centroids(scans)

    payload = {
        "model_version": 1,
        "algorithm": "centroid_median_cosine_powed_e",
        "grouping": "bssid16_max",
        "miss_dbm": int(MISS_DBM),
        "pow_exp": POW_EXP,
        "campus_ssids": CAMPUS_SSIDS,
        "room_count": len(rooms),
        "rooms": rooms,
    }

    args.output.parent.mkdir(parents=True, exist_ok=True)
    serialized = json.dumps(payload, separators=(",", ":"), ensure_ascii=False)
    args.output.write_text(serialized + "\n", encoding="utf-8")
    size_bytes = args.output.stat().st_size

    print(
        f"Wrote {args.output} | {len(rooms)} rooms | {size_bytes} bytes ({size_bytes / 1024:.1f} KiB)"
    )

    if not args.skip_verify:
        r_ok, f_ok, t3_ok, total = verify_loso(scans)
        print(
            f"Strict LOSO verification: Room {r_ok}/{total} ({r_ok / total * 100:.1f}%) | "
            f"Floor {f_ok}/{total} ({f_ok / total * 100:.1f}%) | "
            f"Top-3 {t3_ok}/{total} ({t3_ok / total * 100:.1f}%)"
        )


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Validate and summarize structured 40+ physical-device playtest sessions.

Keeps age bands distinct (40-49, 50-64, 65+) per AGENTS.md so observations in one
band are never generalized to all adults 40+.

Usage:
  python3 tools/analytics/playtest_log.py docs/qa/playtest-sessions-template.json
"""
from __future__ import annotations

import argparse
import json
import statistics
import sys
from collections import defaultdict
from datetime import date
from pathlib import Path

VALID_AGE_BANDS = {"40-49", "50-64", "65+", "under-40"}
VALID_PLATFORMS = {"ios", "android"}


def validate_session(session: dict) -> list[str]:
    errs = []
    for req in ("session_id", "date", "game_slug", "platform", "device_model", "age_band"):
        if not str(session.get(req, "")).strip():
            errs.append(f"missing {req}")
    raw_date = str(session.get("date", "")).strip()
    if raw_date:
        try:
            if date.fromisoformat(raw_date) > date.today():
                errs.append(f"future date {raw_date}")
        except ValueError:
            errs.append(f"invalid date {raw_date}")
    if session.get("platform") not in VALID_PLATFORMS:
        errs.append(f"invalid platform {session.get('platform')!r}")
    if session.get("age_band") not in VALID_AGE_BANDS:
        errs.append(f"invalid age_band {session.get('age_band')!r}")
    for num_field in ("time_to_first_move_sec", "mis_taps"):
        val = session.get(num_field)
        if val is not None and (isinstance(val, bool) or not isinstance(val, (int, float)) or val < 0):
            errs.append(f"invalid {num_field}: {val!r}")
    for bool_field in ("unaided_completion", "voluntary_replay", "large_text_used"):
        val = session.get(bool_field)
        if val is not None and not isinstance(val, bool):
            errs.append(f"invalid boolean {bool_field}: {val!r}")
    return errs


def summarize_sessions(sessions: list[dict]) -> dict:
    by_game_band: dict[tuple[str, str], list[dict]] = defaultdict(list)
    for s in sessions:
        by_game_band[(s["game_slug"], s["age_band"])].append(s)

    groups = []
    for (slug, band), items in sorted(by_game_band.items()):
        ttfm = [i["time_to_first_move_sec"] for i in items if i.get("time_to_first_move_sec") is not None]
        comp = [i["unaided_completion"] for i in items if i.get("unaided_completion") is not None]
        repl = [i["voluntary_replay"] for i in items if i.get("voluntary_replay") is not None]
        groups.append({
            "game_slug": slug,
            "age_band": band,
            "n": len(items),
            "median_time_to_first_move_sec": round(statistics.median(ttfm), 1) if ttfm else None,
            "unaided_completion_rate": round(sum(comp) / len(comp), 2) if comp else None,
            "voluntary_replay_rate": round(sum(repl) / len(repl), 2) if repl else None,
        })
    return {"total_sessions": len(sessions), "groups": groups}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path", type=Path, help="JSON file containing {'sessions': [...]}")
    args = parser.parse_args(argv)
    data = json.loads(args.path.read_text(encoding="utf-8"))
    sessions = data.get("sessions", [])
    if not isinstance(sessions, list):
        print("ERROR: 'sessions' must be a list")
        return 1
    errors = []
    for idx, s in enumerate(sessions):
        if not isinstance(s, dict):
            errors.append(f"session[{idx}] must be an object")
            continue
        errors.extend(f"session[{idx}]: {e}" for e in validate_session(s))
    if errors:
        for e in errors:
            print("ERROR:", e)
        return 1
    rep = summarize_sessions(sessions)
    print(f"Playtest log valid: {rep['total_sessions']} recorded sessions")
    for g in rep["groups"]:
        print(
            f"  {g['game_slug']} [age {g['age_band']}, n={g['n']}]: "
            f"median_first_move={g['median_time_to_first_move_sec']}s "
            f"unaided={g['unaided_completion_rate']} replay={g['voluntary_replay_rate']}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

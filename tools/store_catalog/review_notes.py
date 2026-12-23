"""Answer App Review guideline 2.1 "Information Needed" in each app's review notes.

Writes the six items Apple asks for into appStoreReviewDetail.notes of the app's
latest version (editable while REJECTED or PREPARE_FOR_SUBMISSION).

Usage: python3 tools/store_catalog/review_notes.py <apple_apps.json> [--video-base URL] [slug ...]
  --video-base  base URL; the recording link becomes <base>/<slug>.mp4
Without --video-base the recording line says a recording is available on request.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from catalog import Game, select

NOTES_LIMIT = 4000
# Endless merge-grid games (GF-101-GF-110): no levels, a run ends when no move is left.
MERGE_GAMES = {"heat-run", "twin-frames", "made-by-hand", "stomplands", "cutting-room", "spark-and-ore",
               "orbit-decay", "right-of-way", "attention-span", "monsoon-arcology"}
SETUP_LEVELS = ("no account, login, sample file or configuration. Launch the app and the first "
                "board is ready; the rules are on screen. Tap cells or the labelled controls to play; a board can "
                "be restarted at any time, and finishing a level unlocks the next. Progress is saved on the device only.")
SETUP_MERGE = ("no account, login, sample file or configuration. Launch the app and a new run "
               "starts at once; How to play explains the rules. Swipe the board or use the on-screen arrow buttons "
               "to play; Undo and a restart button are always on screen. A run ends when no move is left, and the best "
               "score is saved on the device only.")


SERVICES_NONE = ("none. The app makes no network requests and contains no third-party SDKs, analytics, advertising, "
                 "authentication, payment or AI services. It is built with the Godot engine.")
SERVICES_STATISTICS = ("only our own anonymous usage statistics (app opens, session length and feature counts, with a random "
                       "install ID), sent to our own server. They are on by default and can be switched off with \"Share "
                       "anonymous usage statistics\" in the game's menu. The game plays fully offline. There are no third-party "
                       "SDKs, advertising, authentication, payment or AI services. It is built with the Godot engine.")


def sends_statistics(game: Game) -> bool:
    """True when the listing declares usage data, as every build with telemetry must."""
    return "Usage Data" in str(game.metadata().get("release_decisions", {}).get("privacy_and_data_safety", ""))


def build_notes(game: Game, video_url: str | None) -> str:
    apple = game.metadata()["apple"]
    rec = (f"Physical-device screen recording (launch and typical play): {video_url}" if video_url
           else "Screen recording: not included with this submission. We can provide a physical-device recording on request.")
    own = apple.get("review_items", {})
    notes = "\n".join([
        f"1. {rec}",
        "2. Purpose and audience: " + own.get("purpose",
            f"{apple['name']} is an original, offline single-player puzzle game for adults who enjoy calm "
            f"{'merge' if game.slug in MERGE_GAMES else 'logic and word'} puzzles. It offers readable, "
            "large-touch boards, no timers, and fair rules with no ads or purchases.") + " " + apple["description"],
        "3. Setup and access: " + own.get("setup", SETUP_MERGE if game.slug in MERGE_GAMES else SETUP_LEVELS),
        "4. External services: " + (SERVICES_STATISTICS if sends_statistics(game) else SERVICES_NONE),
        "5. Regional differences: none. The app and its content are identical in every region.",
        "6. Regulated industry or protected third-party material: " + own.get("material",
            "not applicable. All puzzles and art are original to this app."),
    ])
    return notes[:NOTES_LIMIT]


def push(game: Game, app_id: str, video_url: str | None) -> str:
    import asc_client as asc
    ver = asc.get(f"/v1/apps/{app_id}/appStoreVersions?limit=1")["data"][0]
    detail = asc.get(f"/v1/appStoreVersions/{ver['id']}/appStoreReviewDetail")["data"]
    asc.patch("appStoreReviewDetails", f"/v1/appStoreReviewDetails/{detail['id']}", detail["id"],
              {"notes": build_notes(game, video_url)})
    return ver["attributes"]["appStoreState"]


def main(argv: list[str]) -> int:
    apps = json.loads(Path(argv[0]).read_text())
    rest = argv[1:]
    base = None
    if rest[:1] == ["--video-base"]:
        base, rest = rest[1].rstrip("/"), rest[2:]
    for g in select(rest):
        url = f"{base}/{g.slug}.mp4" if base else None
        print(g.slug, push(g, apps[g.slug]["apple_id"], url), flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

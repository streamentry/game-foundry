"""Inventory tracked game evidence. File presence never certifies quality."""
import csv
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TESTS = ("contrast", "text_size", "safe_area", "ui_sweep")


def inventory(paths):
    games = {}
    assets = {}
    for path in paths:
        if path.startswith("games/"):
            _, slug, child = path.split("/", 2)
            games.setdefault(slug, set()).add(child)
        elif path.startswith("store/assets/") and path.count("/") >= 3:
            slug, child = path.split("/", 3)[2:]
            assets.setdefault(slug, set()).add(child)
    for slug, files in sorted(games.items()):
        godot = "project.godot" in files
        unity = "ProjectSettings/ProjectVersion.txt" in files
        engine = "Godot" if godot else "Unity" if unity else "unknown"
        missing = [t for t in TESTS if f"tests/test_{t}.gd" not in files]
        packs = assets.get(slug, set())
        versions = {p.split("/")[0] for p in packs if p.split("/")[0][1:].isdigit()
                    and p.startswith("v")}
        version = max(versions, key=lambda v: int(v[1:]), default="")
        art = {p.partition("/")[2] for p in packs if p.startswith(version + "/")}

        def count(folder):
            return sum(p.startswith("screenshots/" + folder + "/") and p.endswith(".png")
                       for p in art)

        yield [slug, engine, int("DESIGN.md" in files),
               int("docs/store/en-US.json" in files),
               " ".join(missing) or "-" if godot else "manual",
               version, int("icon-1024.png" in art), int("play-feature-1024x500.png" in art),
               count("raw"), count("framed"), count("framed-play"),
               int("docs/store/review-trigger.md" in files)]


def main():
    paths = subprocess.check_output(
        ["git", "ls-files", "-z", "--", "games", "store/assets"], cwd=ROOT
    ).decode().split("\0")
    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow(["game", "engine", "design_md", "en_us_json", "missing_godot_tests",
                     "asset_version", "icon_1024", "play_banner", "raw_png", "framed_png",
                     "framed_play_png", "review_trigger_doc"])
    writer.writerows(inventory(paths))


if __name__ == "__main__":
    main()

"""The Godot puzzle catalog: slugs, display names and store identifiers."""
from __future__ import annotations

import json
import re
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EXCLUDED = {"evergrove"}  # Mosselora ships through its own Unity pipeline.
TEAM_ID = "7MBXZKYSY4"
VERSION_NAME = "1.0.1"
# The 33 Godot puzzle games in this store release. Other Godot projects in games/ (merge-grid,
# mindful-mechanics and later prototypes) are not part of it until added here.
CATALOG = (
    "akari-evening",
    "battleship-harbor",
    "bridge-isles",
    "cage-hearth",
    "futoshiki-terrace",
    "good-eye",
    "hidato-walk",
    "hitori-grove",
    "kakuro-compass",
    "kropki-pairs",
    "kuromasu-windows",
    "loop-lantern",
    "nonogram-canvas",
    "number-pyramid",
    "numberlink-paths",
    "nurikabe-bay",
    "odd-bloom",
    "one-path",
    "pipe-garden",
    "quiet-camp",
    "quiet-shot",
    "renzoku-meadow",
    "ripple-rooms",
    "shikaku-garden",
    "skyline-steps",
    "sliding-tiles",
    "star-atlas",
    "takuzu-lab",
    "thermometer-studio",
    "vowel-garden",
    "word-ladder-lane",
    "word-search-shores",
    "word-square-studio",
)


@dataclass(frozen=True)
class Game:
    slug: str
    name: str

    @property
    def app_id(self) -> str:
        return "com.streamentry." + self.slug.replace("-", "")

    @property
    def path(self) -> Path:
        return ROOT / "games" / self.slug

    @property
    def profile_name(self) -> str:
        return f"{self.name} App Store"

    @property
    def store_dir(self) -> Path:
        """Store copy lives with the game: en-US.json master, i18n/<lang>.json, STORE.md."""
        return self.path / "docs" / "store"

    def metadata(self) -> dict:
        return json.loads((self.store_dir / "en-US.json").read_text())


def games() -> list[Game]:
    out = []
    for project in sorted((ROOT / "games").glob("*/project.godot")):
        slug = project.parent.name
        if slug in EXCLUDED or slug not in CATALOG:
            continue
        name = re.search(r'^config/name="(.*)"', project.read_text(), re.M).group(1)
        out.append(Game(slug, name))
    return out


def select(slugs: list[str]) -> list[Game]:
    allg = games()
    return [g for g in allg if not slugs or g.slug in slugs]

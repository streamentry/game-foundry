"""Page models for runlumi.app/games, built only from files in the repository.

Facts come from these places and nowhere else:
- games/<slug>/docs/store/en-US.json   store copy (features, subtitle, progress note)
- games/<slug>/docs/web/en.json        rules, tips and game-specific answers (site_content.py)
- sites/puzzles/data/store_live.json   which store listings are public, version, size, rating
- sites/puzzles/data/browser_versions.json   which games also have a page at runlumi.app/webgames
"""
from __future__ import annotations

import datetime as dt
import json
import re
from dataclasses import dataclass, field

from site_content import DATA, ROOT, categories, load

ORIGIN = "https://runlumi.app"
BASE = ORIGIN + "/games"
BROWSER_GAMES = ORIGIN + "/webgames"  # the browser games, built and deployed by the web_games repo
SITE_NAME = "Streamentry Puzzles"
PUBLISHER = "Cloudjet Solutions Pte. Ltd."
PUBLISHER_LEGAL = "CLOUDJET SOLUTIONS PTE. LTD."
PUBLISHER_COUNTRY = "SG"
EMAIL = "hi@mosselora.com"
PRIVACY_UPDATED = dt.date(2026, 12, 30)
TERMS_UPDATED = dt.date(2026, 12, 19)
DEFAULT_PROGRESS = "Progress is saved on your device only. Deleting the app removes it; there is no cloud backup."
LANGUAGE_NAMES = {"EN": "English", "DE": "German", "FR": "French", "ES": "Spanish", "JA": "Japanese",
                  "IT": "Italian", "PT": "Portuguese", "NL": "Dutch", "KO": "Korean", "ZH": "Chinese"}

MAX_SPECIFIC_CHIPS = 3  # the hero stays scannable on a 375 px phone; the rest is in the facts box
CHIP_RULES = [
    ("No timer", re.compile(r"\bno timer\b|\bwithout a timer\b|\buntimed\b", re.I)),
    ("2 players on one device", re.compile(r"two players on one|2 players on one|pass[- ]and[- ]play", re.I)),
    ("Daily puzzle", re.compile(r"today's (?:board|puzzle|case)|daily (?:board|puzzle|five|case|grid)|a day\b", re.I)),
    ("Hints", re.compile(r"\bhints?\b", re.I)),
    ("Undo", re.compile(r"\bundo\b", re.I)),
    ("Large print", re.compile(r"large print", re.I)),
    ("Larger text option", re.compile(r"larger text", re.I)),
    ("High contrast option", re.compile(r"high contrast", re.I)),
]


@dataclass(frozen=True)
class Shot:
    path: str          # served path relative to the game page, e.g. "shot-1.webp"
    width: int
    height: int
    alt: str


@dataclass(frozen=True)
class Store:
    apple: dict
    play: dict
    submitted: bool = True  # False only when store_live.json says the game was never sent for review

    @property
    def apple_live(self) -> bool:
        return bool(self.apple.get("live"))

    @property
    def play_live(self) -> bool:
        return bool(self.play.get("live"))

    @property
    def any_live(self) -> bool:
        return self.apple_live or self.play_live

    def devices(self) -> list[str]:
        out = []
        if self.apple_live:
            out.append("iPhone")
            if self.apple.get("ipad"):
                out.append("iPad")
        if self.play_live:
            out.append("Android")
        return out


@dataclass(frozen=True)
class BrowserVersion:
    """Our separate browser game with the same rules, in the web_games repo."""
    url: str
    name: str  # completes "Play ... in your browser"


@dataclass(frozen=True)
class Game:
    slug: str
    name: str
    category: str
    content: dict
    store_copy: dict
    store: Store
    shots: tuple[Shot, ...] = field(default_factory=tuple)
    browser: BrowserVersion | None = None

    @property
    def url(self) -> str:
        return f"{BASE}/{self.slug}/"

    @property
    def game_type(self) -> str:
        return self.content["game_type"]

    @property
    def subtitle(self) -> str:
        return self.store_copy.get("subtitle", "").strip()

    @property
    def progress_note(self) -> str:
        return self.store_copy.get("support_progress_note") or DEFAULT_PROGRESS

    def features(self) -> list[str]:
        text = self.store_copy.get("description", "")
        return [line.lstrip("•").strip() for line in text.splitlines() if line.strip().startswith("•")]

    def chips(self) -> list[str]:
        text = self.store_copy.get("description", "") + " " + self.subtitle
        specific = [label for label, pattern in CHIP_RULES if pattern.search(text)]
        return ["Free", "No ads", "Works offline"] + specific[:MAX_SPECIFIC_CHIPS]

    def languages(self) -> str:
        codes = self.store.apple.get("languages") or []
        if not codes:
            return ""
        if len(codes) > 3:
            return f"{len(codes)} languages"
        return ", ".join(LANGUAGE_NAMES.get(code, code) for code in codes)


@dataclass(frozen=True)
class Category:
    key: str
    name: str
    h1: str
    seo_title: str
    meta_description: str
    lead: str
    body: tuple[str, ...]
    accent: str
    games: tuple[str, ...]

    @property
    def url(self) -> str:
        return f"{BASE}/{self.key}/"


def project_name(slug: str) -> str:
    text = (ROOT / "games" / slug / "project.godot").read_text(encoding="utf-8")
    return re.search(r'^config/name="(.*)"', text, re.M).group(1)


def store_live() -> dict:
    return json.loads((DATA / "store_live.json").read_text(encoding="utf-8"))


def browser_versions() -> dict[str, BrowserVersion]:
    data = json.loads((DATA / "browser_versions.json").read_text(encoding="utf-8"))["games"]
    return {slug: BrowserVersion(url=f"{BROWSER_GAMES}/{entry['path']}", name=entry["name"])
            for slug, entry in data.items()}


def load_categories() -> list[Category]:
    data = categories()
    out = []
    for key in data["order"]:
        raw = data["categories"][key]
        out.append(Category(key=key, name=raw["name"], h1=raw["h1"], seo_title=raw["seo_title"],
                            meta_description=raw["meta_description"], lead=raw["lead"],
                            body=tuple(raw["body"]), accent=raw["accent"], games=tuple(raw["games"])))
    return out


def load_games(categories: list[Category], shots: dict[str, tuple[Shot, ...]] | None = None) -> dict[str, Game]:
    live = store_live()["games"]
    browser = browser_versions()
    games = {}
    for category in categories:
        for slug in category.games:
            content = load(slug)
            if content is None:
                raise SystemExit(f"{slug}: missing docs/web/en.json (run site_content.py)")
            copy = json.loads((ROOT / "games" / slug / "docs" / "store" / "en-US.json").read_text(encoding="utf-8"))
            entry = live.get(slug, {"apple": {"live": False}, "play": {"live": False}})
            games[slug] = Game(slug=slug, name=project_name(slug), category=category.key,
                               content=content, store_copy=copy.get("apple", {}),
                               store=Store(apple=entry["apple"], play=entry["play"],
                                           submitted=entry.get("submitted", True)),
                               shots=(shots or {}).get(slug, ()), browser=browser.get(slug))
    return games


def related(game: Game, games: dict[str, Game], category: Category, limit: int = 6) -> list[Game]:
    """Siblings in the same category, starting after this game so links spread evenly."""
    order = list(category.games)
    start = order.index(game.slug)
    ring = order[start + 1:] + order[:start]
    return [games[slug] for slug in ring[:limit]]


def human_date(value: str | dt.date) -> str:
    day = dt.date.fromisoformat(value) if isinstance(value, str) else value
    return f"{day.day} {day.strftime('%B %Y')}"


def megabytes(size_bytes: int) -> str:
    return f"{round(size_bytes / 1_000_000)} MB" if size_bytes else ""

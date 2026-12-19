"""Per-game web page content for runlumi.app/games: load and validate.

Each released game owns games/<slug>/docs/web/en.json (English master). The site
generator (site.py) reads it together with the store copy (docs/store/en-US.json) and
the verified store snapshot (sites/puzzles/data/store_live.json). This module checks the
file before anything is published, so a page never says more than the build and the
store listing support.

Usage: python3 tools/store_catalog/site_content.py            # check every game
       python3 tools/store_catalog/site_content.py <slug> ...  # check some games
"""
from __future__ import annotations

import json
import re
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "sites" / "puzzles" / "data"
SCHEMA_VERSION = 1

TITLE_MAX = 60
DESC_MIN, DESC_MAX = 110, 160
ANSWER_MIN, ANSWER_MAX = 35, 85
STEP_WORDS_MAX = 45
# Platform words go stale as store state changes; the generator adds them from live data.
PLATFORM_WORDS = re.compile(r"\b(iphone|ipad|android|google play|app store)\b", re.I)
BANNED = re.compile(
    r"(?<!\w)(best|#1|number one|world's|ultimate|awards?|award-winning|brain[- ]training|"
    r"improv\w*\s+(?:your\s+|the\s+)?(?:memory|cognition|cognitive|focus|brain)|"
    r"seniors?|elderly|millions of players|trusted by)\b",
    re.I,
)
# Since 2026-12-19 every game sends anonymous usage statistics (on by default, a Settings switch turns
# it off), so these privacy claims are false. "No ads", "no account" and "plays offline" stay true.
FALSE_PRIVACY = re.compile(
    r"\b(no data collect\w*|collects? (?:no data|nothing)|no analytics|"
    r"no telemetry|zero telemetry|no network|makes no network calls|nothing leaves|data not collected|"
    r"never sent anywhere|no internet)",
    re.I,
)
NUMBER = re.compile(r"\d[\d,.]*")


def categories() -> dict:
    return json.loads((DATA / "categories.json").read_text())


@dataclass(frozen=True)
class Problem:
    slug: str
    message: str

    def __str__(self) -> str:
        return f"{self.slug}: {self.message}"


def path_for(slug: str) -> Path:
    return ROOT / "games" / slug / "docs" / "web" / "en.json"


def load(slug: str) -> dict | None:
    path = path_for(slug)
    return json.loads(path.read_text()) if path.is_file() else None


def _words(text: str) -> int:
    return len(text.split())


UNITS = "zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen " \
        "sixteen seventeen eighteen nineteen".split()
TENS = {"twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90}
SPELLED = re.compile(r"\b(?:(" + "|".join(TENS) + r")(?:[- ](" + "|".join(UNITS[1:10]) + r"))?|(" +
                     "|".join(UNITS) + r"))\b", re.I)


def _numbers(text: str) -> set[str]:
    """Whole numbers in the text, with thousands separators removed (1,000 -> 1000)."""
    out = set()
    for raw in NUMBER.findall(text):
        value = raw.rstrip(".,").replace(",", "")
        if value:
            out.add(value)
    return out


def _evidence_numbers(text: str) -> set[str]:
    """Numbers a source supports, written as digits or as words ("thirty-two")."""
    out = _numbers(re.sub(r"(?<=\d),(?=\d{3}\b)", "", text).replace(",", " "))  # [24,32] is two numbers
    for tens, unit, small in SPELLED.findall(text):
        if small:
            out.add(str(UNITS.index(small.lower())))
        else:
            out.add(str(TENS[tens.lower()] + (UNITS.index(unit.lower()) if unit else 0)))
    return out


def _inside(slug: str, file: str) -> bool:
    """True when the path names a file inside games/<slug>/ (no ../ escapes)."""
    path = (ROOT / file).resolve()
    return path.is_file() and path.is_relative_to((ROOT / "games" / slug).resolve())


def _type_problems(content: dict) -> list[str]:
    """Shape errors that would otherwise surface as tracebacks."""
    out = []
    for key in ("game_type", "seo_title", "meta_description", "answer", "category"):
        if not isinstance(content.get(key, ""), str):
            out.append(f"{key} must be a string")
    for key in ("how_to_play", "tips", "also_called"):
        value = content.get(key, [])
        if not isinstance(value, list) or not all(isinstance(item, str) for item in value):
            out.append(f"{key} must be a list of strings")
    for key, fields in (("faq", ("q", "a")), ("rules_notes", ("heading", "text")), ("sources", ("file",))):
        value = content.get(key, [])
        if not isinstance(value, list) or not all(isinstance(item, dict) for item in value):
            out.append(f"{key} must be a list of objects")
        elif not all(isinstance(item.get(field, ""), str) for item in value for field in fields):
            out.append(f"{key} fields must be strings")
    if content.get("why") is not None and not isinstance(content["why"], dict):
        out.append("why must be an object")
    return out


def _source_text(slug: str, content: dict) -> str:
    parts = []
    store = ROOT / "games" / slug / "docs" / "store" / "en-US.json"
    if store.is_file():
        parts.append(store.read_text())
    for source in content.get("sources", []):
        if _inside(slug, str(source.get("file", ""))):
            parts.append((ROOT / source["file"]).read_text(errors="replace"))
    return "\n".join(parts)


def player_text(content: dict) -> list[tuple[str, str]]:
    """Every player-visible string with a label, for checks and word counts."""
    out = [("seo_title", content.get("seo_title", "")),
           ("meta_description", content.get("meta_description", "")),
           ("answer", content.get("answer", ""))]
    out += [(f"how_to_play[{i}]", s) for i, s in enumerate(content.get("how_to_play", []))]
    for i, note in enumerate(content.get("rules_notes", [])):
        out += [(f"rules_notes[{i}].heading", note.get("heading", "")),
                (f"rules_notes[{i}].text", note.get("text", ""))]
    out += [(f"tips[{i}]", s) for i, s in enumerate(content.get("tips", []))]
    for i, item in enumerate(content.get("faq", [])):
        out += [(f"faq[{i}].q", item.get("q", "")), (f"faq[{i}].a", item.get("a", ""))]
    if content.get("why"):
        out.append(("why.text", content["why"].get("text", "")))
    return out


def check(slug: str, content: dict, known_categories: set[str]) -> list[Problem]:
    problems: list[Problem] = []

    def bad(message: str) -> None:
        problems.append(Problem(slug, message))

    shape = _type_problems(content)
    if shape:
        return [Problem(slug, message) for message in shape]
    if content.get("schema_version") != SCHEMA_VERSION:
        bad(f"schema_version must be {SCHEMA_VERSION}")
    if content.get("category") not in known_categories:
        bad(f"category {content.get('category')!r} is not in categories.json")
    for key in ("game_type", "seo_title", "meta_description", "answer"):
        if not str(content.get(key, "")).strip():
            bad(f"{key} is missing")
    if len(content.get("seo_title", "")) > TITLE_MAX:
        bad(f"seo_title is {len(content['seo_title'])} chars, max {TITLE_MAX}")
    desc = content.get("meta_description", "")
    if not DESC_MIN <= len(desc) <= DESC_MAX:
        bad(f"meta_description is {len(desc)} chars, need {DESC_MIN}-{DESC_MAX}")
    answer_words = _words(content.get("answer", ""))
    if not ANSWER_MIN <= answer_words <= ANSWER_MAX:
        bad(f"answer is {answer_words} words, need {ANSWER_MIN}-{ANSWER_MAX}")
    steps = content.get("how_to_play", [])
    if not 3 <= len(steps) <= 6:
        bad(f"how_to_play has {len(steps)} steps, need 3-6")
    for i, step in enumerate(steps):
        if _words(step) > STEP_WORDS_MAX:
            bad(f"how_to_play[{i}] is {_words(step)} words, max {STEP_WORDS_MAX}")
    if not 2 <= len(content.get("tips", [])) <= 5:
        bad("tips needs 2-5 entries")
    if not 2 <= len(content.get("faq", [])) <= 6:
        bad("faq needs 2-6 entries")
    for i, note in enumerate(content.get("rules_notes", [])):
        if not note.get("heading") or not note.get("text"):
            bad(f"rules_notes[{i}] needs heading and text")
    why = content.get("why")
    if why is not None and (not why.get("text") or not why.get("source")):
        bad("why needs text and source")
    if why and not _inside(slug, str(why.get("source", ""))):
        bad(f"why.source {why.get('source')} is not a file inside games/{slug}/")
    sources = content.get("sources", [])
    if not sources:
        bad("sources is empty: trace every claim about the build to a file")
    for source in sources:
        if not _inside(slug, str(source.get("file", ""))):
            bad(f"source file {source.get('file')} is not a file inside games/{slug}/")

    evidence = _evidence_numbers(_source_text(slug, content))
    for label, text in player_text(content):
        if PLATFORM_WORDS.search(text) and label in ("seo_title", "meta_description", "answer"):
            bad(f"{label} names a platform or store; the generator adds platforms from live data")
        hit = BANNED.search(text.replace("\u2019", "'"))
        if hit:
            bad(f"{label} uses a banned claim: {hit.group(0)!r}")
        privacy_hit = FALSE_PRIVACY.search(text)
        if privacy_hit:
            bad(f"{label} says {privacy_hit.group(0)!r}, but the games send anonymous usage statistics "
                "(owner decision 2026-12-19); say what is sent and that Settings turns it off")
        if label.startswith("tips") or label.startswith("rules_notes"):
            continue  # general game knowledge (e.g. 15 in cribbage) need not come from the build
        for number in _numbers(text):
            if number not in evidence:
                bad(f"{label} states {number!r}, which is not in the store copy or a cited source")
    return problems


def check_all(slugs: list[str]) -> list[Problem]:
    known = set(categories()["categories"].keys())
    problems: list[Problem] = []
    for slug in slugs:
        content = load(slug)
        if content is None:
            problems.append(Problem(slug, f"missing {path_for(slug).relative_to(ROOT)}"))
            continue
        problems += check(slug, content, known)
    return problems


def site_slugs() -> list[str]:
    data = categories()
    return sorted(slug for cat in data["categories"].values() for slug in cat["games"])


def main(argv: list[str]) -> int:
    slugs = argv or site_slugs()
    problems = check_all(slugs)
    for problem in problems:
        print(problem)
    print(f"checked {len(slugs)} games, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

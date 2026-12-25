"""Translations for runlumi.app/games: the English string table, the translator used by the
renderer, and the checker that keeps every published language complete and truthful.

English lives in one place: the UI table below, plus the hub copy in data/categories.json and
the per-game type and first answer sentence in games/<slug>/docs/web/en.json. Translations live
in sites/puzzles/i18n/<path>.json, one file per language:

  {"lang": "de-DE", "review": "machine",
   "entries": {"<key>": {"en": "<the English it was translated from>", "text": "<translation>"}}}

An entry may add "keep": true when the language really uses a short English name unchanged
(a game type such as "Cribbage"); that is the explicit allow-list for the untranslated check.

Keeping the English next to each translation makes a stale entry visible: when the English
changes, the stored "en" no longer matches and the build stops until the entry is redone.

Strings are plain text. Placeholders are {name}; inline markup is a pair such as {a}...{/a}
or {b}...{/b}. A translation must keep exactly the placeholders of its English.

Usage: python3 tools/store_catalog/site_i18n.py            # check every published language
       python3 tools/store_catalog/site_i18n.py --lang de  # check one language
       python3 tools/store_catalog/site_i18n.py --sync     # add missing keys (empty), drop unused ones
       python3 tools/store_catalog/site_i18n.py --words    # English word count per language file
"""
from __future__ import annotations

import json
import re
import sys
from collections import Counter
from html import escape
from pathlib import Path

from site_content import BANNED, ROOT, _evidence_numbers
from site_locales import LOCALES, SOURCE, Locale, published
from site_model import Category, Game

I18N = ROOT / "sites" / "puzzles" / "i18n"

TITLE_MAX = 60           # <title>, CJK characters count double
DESC_MIN, DESC_MAX = 70, 160

# ------------------------------------------------------------------ English UI strings

UI: dict[str, str] = {
    "shell.skip": "Skip to content",
    "shell.llms_title": "Summary for AI assistants",
    "nav.main": "Main",
    "nav.games": "Games",
    "nav.about": "About",
    "nav.breadcrumb": "Breadcrumb",
    "footer.types": "Games by type",
    "footer.all": "All games",
    "footer.browser": "Play free games in your browser",
    "footer.about": "About us and how we test",
    "footer.privacy": "Privacy policy",
    "footer.terms": "Terms of service",
    "footer.help": "Help",
    "footer.help_text": "Questions or a problem with a game? Email {email}. We read every message.",
    "footer.legal": "Published by {publisher}, Singapore. Free games with no ads and no purchases. "
                    "Games send anonymous usage statistics you can switch off.",
    "footer.languages": "Languages",
    "machine.note": "This page was translated by AI and has not been reviewed by a person. {a}Read the English page{/a}.",
    "analytics.note": "This site uses Google Analytics on every page to count visits. Page URLs are sent without "
                      "query or fragment values. Google may use cookies and process device and usage data. "
                      "{a}Google privacy policy{/a}.",
    "card.in_review": "In store review",
    "card.soon": "Coming soon",
    "date.full": "{day} {month} {year}",
    **{f"month.{i}": name for i, name in enumerate(
        "January February March April May June July August September October November December".split(), start=1)},

    "home.title": "Offline Puzzle, Card and Board Games, No Ads | Streamentry",
    "home.description": "{count} free offline games for iPhone, iPad and Android. "
                        "No ads or accounts. First-party usage stats count monthly active devices; turn them off in Settings.",
    "home.og_alt": "{site} game icons",
    "home.list_name": "{site} games",
    "home.kicker": "{count} free games · iPhone, iPad and Android",
    "home.h1": "Puzzle, card and board games that work offline",
    "home.lede": "Classic games made calm and readable: no ads, no timer pressure and no account. "
                 "Each page explains the rules the game uses, so you know what you are getting "
                 "before you download.",
    "home.p1.title": "No ads, ever",
    "home.p1.text": "Free to play, with no in-app purchases or subscriptions.",
    "home.p2.title": "Works offline",
    "home.p2.text": "On a plane, on a train, with Wi-Fi off.",
    "home.p3.title": "No accounts",
    "home.p3.text": "Games send anonymous usage statistics you can switch off in Settings. {a}Privacy policy{/a}",
    "home.types": "Game types",

    "hub.kicker": "{count} free games",
    "hub.og_alt": "{name} icons",

    "about.title": "About Streamentry Puzzles: Who Makes the Games and How We Test",
    "about.description": "Who makes the Streamentry Puzzles games, what every game promises (no ads, offline, "
                         "no account) and the automated tests each game passes before release.",
    "about.crumb": "About",
    "about.page_name": "About {site}",
    "about.kicker": "About us",
    "about.h1": "Calm, readable games that respect your time",
    "about.lede": "{site} is a small catalog of familiar puzzle, card, board and word games, made by {publisher}, "
                  "a software company in Singapore. We make the classic games people already love, and we make "
                  "them quieter, clearer and kinder to play.",
    "about.stat_total": "free games across {types} types",
    "about.stat_apple": "on the App Store (US), checked {date}",
    "about.stat_play": "on Google Play (US), checked {date}",
    "about.stat_zero": "ads, purchases or third-party trackers in any of them",
    "about.promise_h2": "What every game promises",
    "about.promise1": "{b}No ads and nothing to buy.{/b} Every game is free, with no in-app purchases, "
                      "subscriptions or advertising.",
    "about.promise2": "{b}Works offline.{/b} No account and no sign-in. Every game plays with Wi-Fi and mobile "
                      "data turned off.",
    "about.promise3": "{b}Anonymous statistics you can switch off.{/b} Games send anonymous usage statistics, such as when "
                      "a game is opened and how long a session lasts, to our own server, so we can see which games "
                      "people play. The statistics go only to our server; you can turn them off in Settings. Your "
                      "progress stays on your device. Read the {a}privacy policy{/a}.",
    "about.promise4": "{b}No clock on the classics.{/b} None of the puzzle, card, board or word games has a "
                      "countdown or a time penalty. Minesweeper Table has an optional timer, off unless you turn it on.",
    "about.promise5": "{b}Rules you can check.{/b} Every game page lists the rules the game actually uses, "
                      "including any house rules or simplified variants.",
    "about.test_h2": "How we test the games",
    "about.test_intro": "Before a game ships, automated tests run on the real game scene, not on a mock-up. "
                        "Across the {total} games on this site:",
    "about.gate_rules": "{b}{n}{/b} have deterministic tests for their rules and puzzle generators, such as "
                        "checking that every puzzle has exactly one solution.",
    "about.gate_contrast": "{b}{n}{/b} check text contrast against WCAG: at least 4.5:1 for normal text, and 7:1 "
                           "in games with a High contrast setting.",
    "about.gate_text": "{b}{n}{/b} check that every label and button renders at 16 px or larger.",
    "about.gate_sweep": "{b}{n}{/b} check that buttons are at least 44 points, that nothing runs off the screen at "
                        "six phone and tablet sizes with Larger text on and off, and that 3,000 random taps leave "
                        "the game running with its progress intact.",
    "about.gate_help": "{b}{n}{/b} test their in-game \"?\" help sheet: the rules, a key to every mark, and the "
                       "reason behind the last hint.",
    "about.test_outro": "Tests are not the whole story, so we also play every game ourselves on phones and tablets "
                        "and look at real screenshots before release.",
    "about.decide_h2": "How we decide what to make",
    "about.decide": "We start from games people already search for, such as {types}. Then we read the recent one- "
                    "to three-star reviews of the most popular apps for that game and build around the problems "
                    "players keep reporting: ads that interrupt play, tiny text, timers, crashes and rules that "
                    "are never explained.",
    "about.why_intro": "Some examples, each with the numbers on its own page:",
    "about.write_h2": "How this site is written",
    "about.write1": "Rules and features on each page come from the game's own code and store listing, and we "
                    "update the page when the game changes.",
    "about.write2": "Store details (version, size, age rating, availability) are read from the App Store and "
                    "Google Play; each page says when they were last checked.",
    "about.write3": "We do not publish ratings, reviews or player numbers we cannot show, and we do not claim "
                    "that any game improves memory or health.",
    "about.mistake": "Spotted a mistake? Email {email} and we will fix it.",
    "about.company_h2": "Company",
    "about.company": "{legal}, Singapore. Contact: {email}.",

    "nf.title": "Page not found | Streamentry Puzzles",
    "nf.description": "This page is not part of the game catalog.",
    "nf.h1": "Page not found",
    "nf.lede": "This address is not part of the game catalog. It may have moved, or the link may have a typo.",
    "nf.browse": "Browse {a}all games{/a}, or go straight to a type of game:",
}

# Keys whose English states a claim only to deny it ("we do not claim ... improves memory").
CLAIM_DISCLAIMERS = {"about.write3"}
# Keys that are a title or a meta description, with their length limits.
TITLE_KEYS = re.compile(r"^(home|about|nf)\.title$|^cat\.[\w-]+\.seo_title$")
DESC_KEYS = re.compile(r"^(home|about)\.description$|^cat\.[\w-]+\.meta_description$")

# Names and terms that stay in English in every language.
KEEP = ["Streamentry Puzzles", "Streamentry", "Cloudjet Solutions Pte. Ltd.", "CLOUDJET SOLUTIONS PTE. LTD.",
        "App Store", "Google Play", "iPhone", "iPad", "Android", "Wi-Fi", "WCAG", "Minesweeper Table",
        "Hanafuda", "FreeCell", "TriPeaks", "Kakuro", "Sudoku", "Futoshiki", "Hidato", "Takuzu", "Kropki",
        "Hashi", "Slitherlink", "Nurikabe", "Akari", "Star Battle", "Bridge Isles", "Loop Lantern", "Mahjong",
        "hi@mosselora.com", "AI", "px", "US"]


# ------------------------------------------------------------------ the English table

def blurb(game: Game) -> str:
    """The first answer sentence, as the hub cards show it."""
    first = game.content["answer"].split(". ")[0].rstrip(".")
    if first.startswith(game.name + " is "):
        first = first[len(game.name) + 4:]
        first = first[:1].upper() + first[1:]
    return first + "."


def why_line(game: Game) -> str:
    return game.content["why"]["text"].split(". ")[0] + "."


def english(categories: list[Category], games: dict[str, Game]) -> dict[str, str]:
    table = dict(UI)
    for c in categories:
        p = f"cat.{c.key}."
        table[p + "name"] = c.name
        table[p + "name_inline"] = c.name.lower()   # mid-sentence form ("such as card games, ...")
        table[p + "h1"] = c.h1
        table[p + "seo_title"] = c.seo_title
        table[p + "meta_description"] = c.meta_description
        table[p + "lead"] = c.lead
        for i, para in enumerate(c.body):
            table[f"{p}body.{i}"] = para
    for slug, game in games.items():
        table[f"game.{slug}.type"] = game.game_type
        table[f"game.{slug}.blurb"] = blurb(game)
        if game.content.get("why"):
            table[f"game.{slug}.why"] = why_line(game)
    return table


# ------------------------------------------------------------------ translator

TOKEN = re.compile(r"\{(/?[a-z_]+)\}")


def load(loc: Locale) -> dict:
    path = I18N / f"{loc.path}.json"
    return json.loads(path.read_text(encoding="utf-8")) if path.is_file() else {"entries": {}}


class Translator:
    """Looks strings up for one language. English always comes from the table, never a file."""

    def __init__(self, loc: Locale, table: dict[str, str]):
        self.loc = loc
        self.table = table
        self.entries = {} if loc.is_source else load(loc)["entries"]

    def raw(self, key: str) -> str:
        if self.loc.is_source:
            return self.table[key]
        entry = self.entries.get(key)
        if not entry or entry.get("en") != self.table[key] or not entry.get("text"):
            raise SystemExit(f"{self.loc.path}: {key} is missing or stale (run site_i18n.py)")
        return entry["text"]

    def text(self, key: str, **values) -> str:
        """Plain text with placeholders filled, for attributes, titles and JSON-LD."""
        return TOKEN.sub(lambda m: str(values.get(m.group(1), "")), self.raw(key))

    def html(self, key: str, *, quote: bool = False, markup: dict[str, str] | None = None, **values) -> str:
        """Escaped HTML. `values` are escaped; `markup` maps tokens such as a, /a or email to raw HTML."""
        markup = {"b": "<strong>", "/b": "</strong>", **(markup or {})}

        def fill(match: re.Match) -> str:
            name = match.group(1)
            return markup[name] if name in markup else escape(str(values[name]), quote=quote)

        return TOKEN.sub(fill, escape(self.raw(key), quote=quote))

    def date(self, day) -> str:
        import datetime as dt
        day = dt.date.fromisoformat(day) if isinstance(day, str) else day
        return self.text("date.full", day=day.day, month=self.text(f"month.{day.month}"), year=day.year)


# ------------------------------------------------------------------ checks

def width(text: str) -> int:
    """Display length: CJK and other wide characters count double."""
    return sum(2 if re.match(r"[\u1100-\u115f\u2e80-\ua4cf\uac00-\ud7a3\uf900-\ufaff\uff00-\uff60]", ch) else 1
               for ch in text)


# Per-language claim words (superlatives, "number one", awards, brain training, "seniors").
BANNED_LOCAL = {
    "zh-cn": r"最好|最佳|第一名|排名第一|获奖|大脑|健脑|老年人|老人",
    "es-mx": r"\bmejor(?:es)?\b|n[úu]mero uno|premiad|\bcerebro|\bancian|tercera edad|adultos mayores",
    "hi": r"सर्वश्रेष्ठ|सबसे अच्छ|नंबर वन|पुरस्कार|दिमाग|मस्तिष्क|बुज़ुर्ग|बुजुर्ग|वरिष्ठ नागरिक",
    "ar": r"أفضل|الأفضل|رقم واحد|جائز|الدماغ|العقل|كبار السن|المسنين",
    "pt-br": r"\bmelhor(?:es)?\b|n[úu]mero um|premiad|c[ée]rebro|\bidos[oa]s?\b|terceira idade",
    "id": r"terbaik|nomor satu|pemenang penghargaan|\botak\b|lansia|manula",
    "fr": r"meilleur|num[ée]ro un|prim[ée]|cerveau|c[ée]r[ée]bral|\bseniors?\b|personnes [âa]g[ée]es|troisi[èe]me [âa]ge",
    "ja": r"最高|最良|ナンバーワン|No\.?\s?1|受賞|脳|高齢者|シニア|お年寄り",
    "ru": r"лучш|номер один|наград|мозг|пожил|пенсионер",
    "de": r"\bbeste|\bbesten|nummer eins|preisgekr|gehirn|\bsenioren|\bältere menschen",
    "ko": r"최고|최상|1위|수상|두뇌|뇌|노인|어르신|시니어",
    "tr": r"en iyi|bir numara|ödüllü|beyin|yaşlı",
    "vi": r"tốt nhất|số một|đoạt giải|\bnão\b|người cao tuổi|người già",
    "it": r"\bmiglior[ei]?\b|numero uno|premiat|cervello|anzian|terza età",
    "pl": r"najlepsz|numer jeden|nagradzan|\bmózg|senior|starsz[a-z]* osób|osób starszych",
}

# Function words that show an English sentence was left untranslated.
ENGLISH_WORDS = re.compile(r"(?<![\w'])(the|and|with|your|you|are|that|this|from|every|have|without|which|"
                           r"what|when|there|their|our|its|into|also|only|before)(?![\w'])", re.I)


def _numbers(text: str) -> set[str]:
    """Numbers written as digits, whatever the local separators: 3,000 / 3.000 / 3 000 -> 3000; 4,5 -> 4.5."""
    text = re.sub(r"(?<=\d)[,.\u00a0\u202f ](?=\d{3}(?!\d))", "", text)
    out = set()
    for raw in re.findall(r"\d+(?:[.,]\d+)?", text):
        out.add(raw.replace(",", "."))
    return out


def _strip(text: str) -> str:
    text = TOKEN.sub(" ", text)
    for name in sorted(KEEP, key=len, reverse=True):
        text = text.replace(name, " ")
    return text


def entry_problems(loc: Locale, key: str, english_text: str, text: str, names: list[str],
                   keep: bool = False) -> list[str]:
    out = []
    if Counter(TOKEN.findall(english_text)) != Counter(TOKEN.findall(text)):
        out.append(f"{key}: placeholders {sorted(TOKEN.findall(text))} differ from English "
                   f"{sorted(TOKEN.findall(english_text))}")
    residue = _strip(text)
    for name in sorted(names, key=len, reverse=True):
        residue = residue.replace(name, " ")
    if keep:
        # The explicit allow-list: a short name the language uses unchanged (e.g. "Cribbage").
        if text != english_text or len(english_text.split()) > 4:
            out.append(f"{key}: keep is only for short names left exactly as in English")
    elif text.strip() == english_text.strip() and re.search(r"[A-Za-z]{3}", residue):
        out.append(f"{key}: not translated (if the language really uses the English name, add \"keep\": true)")
    elif len(ENGLISH_WORDS.findall(residue)) >= 2:
        out.append(f"{key}: looks like English is left in: {', '.join(ENGLISH_WORDS.findall(residue)[:4])}")
    if not keep and loc.script and re.search(r"[A-Za-z]{3}", residue) and not re.search(f"[{loc.script}]", residue):
        out.append(f"{key}: has no {loc.lang} script")
    if key not in CLAIM_DISCLAIMERS:
        flat = text.replace("\u2019", "'")
        for pattern in (BANNED, re.compile(BANNED_LOCAL.get(loc.path, r"(?!)"), re.I)):
            hit = pattern.search(flat)
            if hit:
                out.append(f"{key}: uses a banned claim: {hit.group(0)!r}")
    allowed = _evidence_numbers(english_text) | _numbers(english_text)
    if key.startswith("month."):
        allowed.add(key.split(".")[1])
    # "December 2026" may be written with the month as a number (2026年12月, tháng 12).
    allowed |= {k.split(".")[1] for k, name in UI.items()
                if k.startswith("month.") and re.search(rf"\b{name} \d{{4}}\b", english_text)}
    for number in _numbers(TOKEN.sub(" ", text)) - allowed:
        out.append(f"{key}: states {number!r}, which is not in the English")
    if TITLE_KEYS.match(key) and width(text) > TITLE_MAX:
        out.append(f"{key}: title is {width(text)} wide, max {TITLE_MAX} (CJK counts double)")
    if DESC_KEYS.match(key):
        filled = TOKEN.sub("00", text)
        if not DESC_MIN <= width(filled) <= DESC_MAX:
            out.append(f"{key}: description is {width(filled)} wide, need {DESC_MIN}-{DESC_MAX}")
    return out


def check_locale(loc: Locale, table: dict[str, str], names: list[str]) -> list[str]:
    data = load(loc)
    entries = data.get("entries", {})
    problems = []
    if not (I18N / f"{loc.path}.json").is_file():
        return [f"{loc.path}: missing {I18N.relative_to(ROOT) / (loc.path + '.json')}"]
    if data.get("lang") != loc.lang:
        problems.append(f"lang is {data.get('lang')!r}, expected {loc.lang!r}")
    if data.get("review") != loc.review:
        problems.append(f"review is {data.get('review')!r}, the locale catalog says {loc.review!r}")
    for key, english_text in table.items():
        entry = entries.get(key)
        if not entry or not str(entry.get("text", "")).strip():
            problems.append(f"{key}: missing")
        elif entry.get("en") != english_text:
            problems.append(f"{key}: stale (English changed since it was translated)")
        else:
            problems += entry_problems(loc, key, english_text, entry["text"], names, bool(entry.get("keep")))
    for key in sorted(set(entries) - set(table)):
        problems.append(f"{key}: not in the English table (run --sync to drop it)")
    return [f"{loc.path}: {p}" for p in problems]


def catalog_problems() -> list[str]:
    out = []
    codes = Counter(code for loc in published() for code in loc.hreflang)
    for code, n in codes.items():
        if n > 1:
            out.append(f"hreflang {code} is used by {n} locales")
        if code != "x-default" and not re.fullmatch(r"[a-z]{2}(-[A-Z]{2})?", code):
            out.append(f"hreflang {code} is not ISO 639-1 with an optional ISO 3166-1 region")
    if len({loc.path for loc in LOCALES}) != len(LOCALES):
        out.append("duplicate locale path")
    if SOURCE.hreflang[-1] != "x-default":
        out.append("English must carry x-default")
    return out


def check_all(table: dict[str, str], names: list[str]) -> list[str]:
    problems = catalog_problems()
    for loc in published():
        if not loc.is_source:
            problems += check_locale(loc, table, names)
    return problems


def sync(table: dict[str, str]) -> None:
    """Add missing keys with empty text and drop keys English no longer has. Stale entries keep their
    old English, so they stay visible as stale until someone re-translates them."""
    I18N.mkdir(parents=True, exist_ok=True)
    for loc in LOCALES:
        if loc.is_source:
            continue
        data = load(loc)
        entries = data.get("entries", {})
        new = {}
        for key, english_text in table.items():
            new[key] = entries.get(key) or {"en": english_text, "text": ""}
        out = {"lang": loc.lang, "review": loc.review, "entries": new}
        (I18N / f"{loc.path}.json").write_text(json.dumps(out, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


def context() -> tuple[dict[str, str], list[str]]:
    from site_model import load_categories, load_games
    categories = load_categories()
    games = load_games(categories)
    return english(categories, games), sorted({g.name for g in games.values()})


def main(argv: list[str]) -> int:
    table, names = context()
    if "--sync" in argv:
        sync(table)
        print("synced; run without --sync to check")
        return 0
    if "--words" in argv:
        print(f"{len(table)} strings, {sum(len(TOKEN.sub(' ', t).split()) for t in table.values())} English words")
        return 0
    if "--lang" in argv:
        from site_locales import by_path
        problems = check_locale(by_path(argv[argv.index("--lang") + 1]), table, names)
    else:
        problems = check_all(table, names)
    for problem in problems:
        print(problem)
    print(f"checked {len([l for l in published() if not l.is_source])} languages x {len(table)} strings, "
          f"{len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

"""Shikaku Garden's store and web text must describe the build that ships.

Apple rejected it under guideline 4.2 (too little content) while the listing named only the
100 journey gardens. Every language must name the endless Big gardens and their sizes, and a
language the game does not speak must say so.
"""
import json
import re
import unittest
from pathlib import Path

GAME = Path(__file__).resolve().parents[2] / "games" / "shikaku-garden"
STORE = GAME / "docs" / "store"
IN_GAME = {"no": "nb", "es-ES": "es", "es-419": "es_MX", "fr-CA": "fr_CA", "pt-PT": "pt", "pt-BR": "pt_BR",
           "zh-Hans": "zh_Hans", "zh-Hant": "zh_Hant"}
BULLETS_EN = 8


def sizes() -> list[str]:
    """Big garden sizes as the text writes them: columns × rows."""
    source = (GAME / "scripts" / "big_factory.gd").read_text(encoding="utf-8")
    table = re.search(r"const SIZES: Array = (\[\[.*?\]\])", source).group(1)
    return [f"{columns} × {rows}" for rows, columns in json.loads(table)]


def languages() -> set[str]:
    return {path.stem for path in (GAME / "i18n" / "ui").glob("*.json")}


def listings() -> dict[str, dict]:
    return {path.stem: json.loads(path.read_text(encoding="utf-8")) for path in sorted((STORE / "i18n").glob("*.json"))}


class ShikakuListing(unittest.TestCase):
    def setUp(self) -> None:
        self.master = json.loads((STORE / "en-US.json").read_text(encoding="utf-8"))

    def test_both_stores_get_the_same_english_text(self):
        apple, play = self.master["apple"], self.master["google_play"]
        english = listings()["en"]
        self.assertEqual(apple["description"], play["full_description"])
        self.assertEqual(apple["description"], english["description"])
        self.assertEqual(play["short_description"], english["short_description"])
        self.assertIn("Big gardens", apple["description"])

    def test_every_language_names_the_content_that_ships(self):
        count = str(len(languages()))
        for lang, text in listings().items():
            with self.subTest(lang=lang):
                body = text["description"]
                for fact in ["100", "4 × 4", "7 × 7", *sizes()]:
                    self.assertIn(fact, body)
                self.assertRegex(body, rf"(?<!\d){count}(?!\d)")
                bullets = [line for line in body.split("\n") if line.startswith("• ")]
                self.assertEqual(len(bullets), BULLETS_EN)

    def test_reasoned_hints_are_promised_for_big_gardens_only(self):
        """In the 100 gardens a hint may only say how many rectangles still fit."""
        for lang, text in listings().items():
            with self.subTest(lang=lang):
                bullets = [line for line in text["description"].split("\n") if line.startswith("• ")]
                name = re.split(r"\s*[(（:：፦՝៖]|\s-\s", bullets[1][2:])[0].strip("„“”«»「」״\"' ")
                self.assertIn(name, bullets[4])
                self.assertNotIn("9 × 12", bullets[4])

    def test_mode_names_match_the_game(self):
        for lang, text in listings().items():
            code = IN_GAME.get(lang, lang)
            table = GAME / "i18n" / "ui" / f"{code}.json"
            if not table.is_file():
                continue
            words = json.loads(table.read_text(encoding="utf-8"))
            for name in ["Big gardens", "Gentle", "Steady", "Deep"]:
                with self.subTest(lang=lang, name=name):
                    self.assertIn(words[name].casefold(), text["description"].casefold())

    def test_languages_missing_from_the_game_are_named_as_missing(self):
        spoken = languages()
        for lang, text in listings().items():
            with self.subTest(lang=lang):
                missing = IN_GAME.get(lang, lang) not in spoken
                self.assertEqual(text.get("game_language", "") == "not in the game yet", missing)

    def test_web_page_names_the_big_gardens(self):
        page = json.loads((GAME / "docs" / "web" / "en.json").read_text(encoding="utf-8"))
        text = json.dumps(page, ensure_ascii=False)
        self.assertIn("Big gardens", page["answer"])
        for size in sizes():
            self.assertIn(size.replace(" ", ""), text.replace(" ", ""))
        self.assertNotIn("in Settings", text + self.master["apple"]["description"])


if __name__ == "__main__":
    unittest.main()

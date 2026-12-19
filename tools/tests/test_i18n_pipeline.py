import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("i18n_pipeline", ROOT / "tools/i18n_pipeline.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


class I18nPipelineTests(unittest.TestCase):
    def test_check_and_build_roundtrip(self):
        with tempfile.TemporaryDirectory() as tmp:
            game = Path(tmp) / "demo"
            (game / "i18n/ui").mkdir(parents=True)
            (game / "scripts").mkdir(parents=True)
            (game / "project.godot").write_text("config_version=5\n", encoding="utf-8")
            (game / "scripts/main.gd").write_text('var s = I18n.t("Hello %s")\n', encoding="utf-8")
            (game / "i18n/ui/en.json").write_text(json.dumps({"Hello %s": "Hello %s", "Play": "Play"}), encoding="utf-8")
            (game / "i18n/ui/fr.json").write_text(json.dumps({"Hello %s": "Bonjour %s", "Play": "Jouer"}), encoding="utf-8")

            count, errs = mod.build_game(game)
            self.assertEqual(errs, [])
            self.assertEqual(count, 2)
            self.assertTrue((game / "i18n/strings.csv").exists())
            self.assertIn("res://i18n/strings.fr.translation", (game / "project.godot").read_text(encoding="utf-8"))

            # Broken placeholder must fail
            (game / "i18n/ui/fr.json").write_text(json.dumps({"Hello %s": "Bonjour %d", "Play": "Jouer"}), encoding="utf-8")
            _, bad = mod.check_game(game)
            self.assertTrue(any("placeholders" in e for e in bad))

    def test_check_all_repo_localized_games(self):
        games = mod.localized_games(ROOT)
        self.assertGreaterEqual(len(games), 5)
        for g in games:
            count, errs = mod.check_game(g)
            self.assertGreater(count, 10, g.name)
            self.assertEqual(errs, [], f"{g.name}: {errs[:5]}")

    def test_ttf_cmap_parser_on_repo_font(self):
        font = ROOT / "games/spades-table/fonts/Lato-Spades-Bold.ttf"
        if font.exists():
            cps = mod.read_ttf_codepoints(font)
            self.assertIn(ord("A"), cps)
            self.assertGreater(len(cps), 100)


if __name__ == "__main__":
    unittest.main()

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
        self.assertGreaterEqual(len(games), 16)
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

    def test_font_audit_all_repo_localized_games(self):
        games = mod.localized_games(ROOT)
        self.assertGreaterEqual(len(games), 16)
        issues = {g.name: missing for g in games if (missing := mod.audit_fonts(g))}
        self.assertEqual(issues, {})

    def test_uses_system_font_skips_bundled_check(self):
        with tempfile.TemporaryDirectory() as tmp:
            game = Path(tmp) / "sysfont_game"
            (game / "i18n/ui").mkdir(parents=True)
            (game / "theme").mkdir(parents=True)
            (game / "project.godot").write_text('config_version=5\n[gui]\ntheme/custom_font="res://theme/sys.tres"\n', encoding="utf-8")
            (game / "theme/sys.tres").write_text('[gd_resource type="SystemFont" format=3]\n', encoding="utf-8")
            (game / "i18n/ui/el.json").write_text(json.dumps({"Play": "Παίξε"}), encoding="utf-8")
            self.assertTrue(mod.uses_system_font(game))
            self.assertEqual(mod.audit_fonts(game), {})


if __name__ == "__main__":
    unittest.main()

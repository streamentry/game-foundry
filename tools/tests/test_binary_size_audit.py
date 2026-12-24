import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("binary_size_audit", ROOT / "tools/templates_2d/binary_size_audit.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


class BinarySizeAuditTests(unittest.TestCase):
    def test_custom_2d_profile_is_valid_python(self):
        profile = (ROOT / "tools/templates_2d/custom_2d.py").read_text(encoding="utf-8")
        ns = {}
        exec(compile(profile, "custom_2d.py", "exec"), ns)
        self.assertEqual(ns["disable_3d"], "yes")
        self.assertEqual(ns["optimize"], "size")
        self.assertEqual(ns["module_text_server_adv_enabled"], "yes")

    def test_parse_preset_excludes(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "export_presets.cfg"
            cfg.write_text(
                '[preset.0]\nplatform="iOS"\nexclude_filter="tests/*, tools/*"\n'
                '[preset.1]\nplatform="Android"\nexclude_filter="tests/*, tools/*, docs/*"\n',
                encoding="utf-8",
            )
            parsed = mod.parse_preset_excludes(cfg)
            self.assertEqual(len(parsed), 2)
            self.assertEqual(parsed[0]["missing"], ["docs/*"])
            self.assertEqual(parsed[1]["missing"], [])

    def test_audit_runs_on_repo(self):
        rep = mod.audit(ROOT)
        self.assertGreaterEqual(rep["ios_live_measured"], 68)
        self.assertIsNotNone(rep["median_mb"])
        self.assertEqual(
            rep["preset_exclude_gaps_count"],
            0,
            f"iOS/Android export presets missing recommended excludes: {rep['preset_exclude_gaps_sample']}",
        )

    def test_fix_preset_excludes_updates_mobile_only_and_is_idempotent(self):
        sample = (
            '[preset.0]\nplatform="Web"\nexclude_filter=""\n\n'
            '[preset.1]\nplatform="iOS"\nexclude_filter="tests/*, tools/*, icon_fg.png"\n\n'
            '[preset.2]\nplatform="Android"\nexclude_filter=""\n'
        )
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "export_presets.cfg"
            cfg.write_text(sample, encoding="utf-8")

            dry = mod.fix_preset_excludes(cfg, write=False)
            self.assertTrue(dry["changed"])
            self.assertEqual(len(dry["updated_presets"]), 2)
            self.assertEqual(cfg.read_text(encoding="utf-8"), sample)

            applied = mod.fix_preset_excludes(cfg, write=True)
            self.assertTrue(applied["changed"])
            updated = cfg.read_text(encoding="utf-8")
            self.assertIn('[preset.0]\nplatform="Web"\nexclude_filter=""', updated)
            self.assertIn('exclude_filter="tests/*, tools/*, icon_fg.png, docs/*"', updated)
            self.assertIn('exclude_filter="tests/*, tools/*, docs/*"', updated)
            self.assertEqual([p["missing"] for p in mod.parse_preset_excludes(cfg)], [[], []])

            again = mod.fix_preset_excludes(cfg, write=True)
            self.assertFalse(again["changed"])
            self.assertEqual(again["updated_presets"], [])


if __name__ == "__main__":
    unittest.main()

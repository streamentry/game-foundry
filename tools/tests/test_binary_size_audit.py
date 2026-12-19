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
        self.assertGreater(rep["ios_live_measured"], 40)
        self.assertIsNotNone(rep["median_mb"])


if __name__ == "__main__":
    unittest.main()

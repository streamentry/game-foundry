import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class ContentCheckScriptTests(unittest.TestCase):
    def test_all_game_check_content_scripts_pass(self):
        scripts = sorted((ROOT / "games").glob("*/tests/check_content.py"))
        self.assertGreaterEqual(len(scripts), 8)
        for script in scripts:
            rel = script.relative_to(ROOT).as_posix()
            with self.subTest(script=rel):
                run = subprocess.run(
                    [sys.executable, str(script)],
                    cwd=ROOT,
                    capture_output=True,
                    text=True,
                    timeout=30,
                )
                self.assertEqual(
                    run.returncode,
                    0,
                    f"{rel} failed (exit {run.returncode}):\n{run.stdout}\n{run.stderr}",
                )


if __name__ == "__main__":
    unittest.main()

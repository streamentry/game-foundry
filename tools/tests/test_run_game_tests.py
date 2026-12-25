"""tools/run_game_tests.sh must give Godot a clean HOME path."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "run_game_tests.sh"


class RunGameTests(unittest.TestCase):
    def test_home_has_no_double_slash_when_tmpdir_ends_with_one(self) -> None:
        """macOS sets TMPDIR with a trailing slash; Godot then opened res:// as user://."""
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder).resolve()
            (root / "game" / "tests").mkdir(parents=True)
            (root / "game" / "tests" / "test_one.gd").write_text("")
            seen = root / "home.txt"
            godot = root / "godot"
            godot.write_text(f'#!/bin/sh\nprintf "%s\\n" "$HOME" >> "{seen}"\n')
            godot.chmod(0o755)
            env = {**os.environ, "GODOT": str(godot), "TMPDIR": f"{root}/"}
            run = subprocess.run(["bash", str(SCRIPT), str(root / "game")], env=env, capture_output=True, text=True)
            self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
            homes = seen.read_text().split("\n")[:-1]
            self.assertEqual(len(homes), 2)
            for home in homes:
                self.assertTrue(home.startswith(f"{root}/gametests."), home)
                self.assertNotIn("//", home)


if __name__ == "__main__":
    unittest.main()

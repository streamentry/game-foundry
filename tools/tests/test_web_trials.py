import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TRIALS_DIR = ROOT / "prototypes" / "web-trials"


class WebTrialsTests(unittest.TestCase):
    EXPECTED = {
        "kakuro.html": "https://runlumi.app/games/kakuro-compass/",
        "minesweeper.html": "https://runlumi.app/games/mine-sweep-table/",
        "nonogram.html": "https://runlumi.app/games/nonogram-canvas/",
    }

    def test_trials_meet_size_privacy_accessibility_and_cta_contracts(self):
        for fname, cta_url in self.EXPECTED.items():
            path = TRIALS_DIR / fname
            self.assertTrue(path.is_file(), fname)
            size = path.stat().st_size
            self.assertLess(size, 50_000, f"{fname} exceeds 50 KB budget ({size} bytes)")
            html = path.read_text(encoding="utf-8")
            # Zero external scripts/styles/fonts/trackers
            self.assertNotRegex(html, r'<script[^>]+src=')
            self.assertNotRegex(html, r'<link[^>]+href="https?://')
            self.assertNotIn("http://", html)
            # Accessibility fundamentals
            self.assertIn('lang="en"', html)
            self.assertIn('role="status"', html)
            self.assertIn('aria-live="polite"', html)
            self.assertIn("High contrast", html)
            self.assertIn("min-height:48px", html)
            # Canonical live game CTA
            self.assertIn(cta_url, html)

    def test_kakuro_trial_boards_are_valid_and_unique_given_clues(self):
        html = (TRIALS_DIR / "kakuro.html").read_text(encoding="utf-8")
        boards = re.findall(r'sol:\[\[(\d,\d,\d)\],\[(\d,\d,\d)\],\[(\d,\d,\d)\]\]', html)
        self.assertEqual(len(boards), 4)
        for rows in boards:
            sol = [[int(x) for x in r.split(",")] for r in rows]
            row_sums = [sum(r) for r in sol]
            col_sums = [sum(sol[r][c] for r in range(3)) for c in range(3)]
            # Distinct digits 1..9 per row and col
            for r in range(3):
                self.assertEqual(len(set(sol[r])), 3)
            for c in range(3):
                self.assertEqual(len({sol[r][c] for r in range(3)}), 3)
            # Verify uniqueness with diagonal givens (0,0), (1,1), (2,2)
            solutions = 0
            g00, g11, g22 = sol[0][0], sol[1][1], sol[2][2]
            for a01 in range(1, 10):
                a02 = row_sums[0] - g00 - a01
                if not (1 <= a02 <= 9) or len({g00, a01, a02}) < 3:
                    continue
                for a10 in range(1, 10):
                    a12 = row_sums[1] - a10 - g11
                    if not (1 <= a12 <= 9) or len({a10, g11, a12}) < 3:
                        continue
                    a20 = col_sums[0] - g00 - a10
                    a21 = col_sums[1] - a01 - g11
                    if not (1 <= a20 <= 9 and 1 <= a21 <= 9):
                        continue
                    if a20 + a21 + g22 != row_sums[2]:
                        continue
                    if a02 + a12 + g22 != col_sums[2]:
                        continue
                    if len({a20, a21, g22}) < 3 or len({g00, a10, a20}) < 3 or len({a01, g11, a21}) < 3 or len({a02, a12, g22}) < 3:
                        continue
                    solutions += 1
            self.assertEqual(solutions, 1, f"Kakuro trial board not unique: {sol}")


if __name__ == "__main__":
    unittest.main()

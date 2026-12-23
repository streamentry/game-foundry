"""The note to Apple's reviewers must not deny statistics that a build sends."""
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "store_catalog"))
import review_notes  # noqa: E402


def game(privacy: str) -> SimpleNamespace:
    meta = {"apple": {"name": "Demo", "description": "A demo."}, "release_decisions": {"privacy_and_data_safety": privacy}}
    return SimpleNamespace(slug="demo", metadata=lambda: meta)


class ReviewNotesTests(unittest.TestCase):
    def test_statistics_are_named_when_the_listing_declares_them(self):
        notes = review_notes.build_notes(game("Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID)."), None)
        self.assertIn("anonymous usage statistics", notes)
        self.assertNotIn("makes no network requests", notes)

    def test_a_game_without_them_says_so(self):
        self.assertIn("makes no network requests", review_notes.build_notes(game("No data collected."), None))


if __name__ == "__main__":
    unittest.main()

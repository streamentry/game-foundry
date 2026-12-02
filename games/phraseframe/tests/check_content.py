"""Structural checks, not proof of unrestricted semantic uniqueness."""
import json
from pathlib import Path
puzzles = json.loads((Path(__file__).parents[1] / "content/puzzles.json").read_text(encoding="utf-8"))
assert puzzles["schema"] == 1
items = puzzles["puzzles"]
assert len(items) == 18
assert [p["id"] for p in items] == list(range(1, 19))
assert len({p["clue"] for p in items}) == len(items)
for p in items:
    assert all(isinstance(p[k], str) and p[k].strip() for k in ("clue", "answer", "hint", "explanation"))
    assert len(p["options"]) == len(set(p["options"])) == 3
    assert p["options"].count(p["answer"]) == 1
    assert max(map(len, p["clue"].splitlines())) <= 18
    assert len(p["answer"]) <= 31
print(f"PASS: {len(items)} editorial fixtures; no claim of semantic uniqueness.")

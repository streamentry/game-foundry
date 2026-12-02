"""Independent standard-library content audit; not natural-language uniqueness."""
import itertools
import json
from pathlib import Path

puzzles = json.loads((Path(__file__).resolve().parents[1] / "content/puzzles.json").read_text())
assert len(puzzles) == 21
assert len({p["id"] for p in puzzles}) == len(puzzles)
for p in puzzles:
    bank = p["bank"]
    assert len(bank) == len(set(bank)) == 6
    assert p["start"] not in bank and p["end"] not in bank
    accepted = []
    for mid in itertools.permutations(bank, 3):
        chain = [p["start"], *mid, p["end"]]
        if all(f"{a}|{b}" in p["edges"] for a, b in zip(chain, chain[1:])):
            accepted.append(list(mid))
    assert accepted == [p["answer"]], (p["id"], accepted)
    assert all(label and "|" in key for key, label in p["edges"].items())
print(f"PASS {len(puzzles)} curated graphs; {len(puzzles) * 120} tile permutations")

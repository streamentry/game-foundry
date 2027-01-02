"""Independent content audit. No Godot, network or third-party dependencies."""
from itertools import permutations, product
from pathlib import Path
import json
import re
import sys

ROOT = Path(__file__).resolve().parents[1]

def constant(slug, name):
    path = ROOT / "games" / slug / "scripts" / "rules.gd"
    match = re.search(r"^const " + name + r"\s*=\s*(.+)$", path.read_text(encoding="utf-8"), re.M)
    if not match:
        raise AssertionError(f"{slug}: missing {name}")
    return json.loads(match.group(1))

def crossings(words, slots, given=None):
    board = [""] * 25
    if given is not None:
        board[11] = given
    for word, slot in zip(words, slots):
        for c, index in zip(word, slot):
            if board[index] and board[index] != c:
                return None
            board[index] = c
    return board

def check_fill():
    """Daily Fill-In: the 390 papers of version 1.0 and the sets of 1.1, each with exactly one answer."""
    sys.path.insert(0, str(ROOT / "tools/levelgen"))
    import fill_in_papers as papers
    text = (ROOT / "games/daily-fill-in/scripts/old_papers.gd").read_text(encoding="utf-8")
    old = json.loads(text[text.index("PAPERS := ") + 10:].replace(",\n]", "\n]"))
    assert len(old) == 390 and len({bank for _, bank, _ in old}) == 390
    for grid, bank, printed in old:
        slots = papers.slots(grid, 5)
        words = ["".join(grid[c] for c in s) for s in slots]
        assert sorted(words) == bank.split()
        given = {ord(c) - 97: grid[ord(c) - 97] for c in printed}
        fits = [order for order in permutations(words) if _agree(order, slots, given)]
        assert fits == [tuple(words)]
    total = len(old)
    for name in papers.SETS:
        _, count, bad = papers.verify(name)
        assert count == 538 and not bad, (name, bad[:3])
        total += count
    return total


def _agree(words, slots, given):
    board = dict(given)
    return all(board.setdefault(c, ch) == ch for word, slot in zip(words, slots) for ch, c in zip(word, slot))


def check_logic():
    cases = constant("daily-logic-mystery", "CASES")
    perms = list(permutations(range(3)))
    def satisfies(a, c):
        t, g, i, v = c
        if t < 2:
            return (a[g][i] == v) == (t == 0)
        return (a[1][a[0].index(i)] == v) == (t == 2)
    for p in cases:
        solutions = [a for a in product(perms, repeat=2) if all(satisfies(a,c) for c in p["clues"])]
        assert len(solutions) == 1
        assert [list(g) for g in solutions[0]] == p["answer"]
        assert len(p["text"]) == len(p["clues"])
    assert len(cases) == 12
    expanded = constant("daily-logic-mystery", "FILES")
    assert len(expanded) == 12
    perms4 = list(permutations(range(4)))
    for p in expanded:
        solutions = [a for a in product(perms4, repeat=2) if all(satisfies(a,c) for c in p["clues"])]
        assert len(solutions) == 1
        assert [list(g) for g in solutions[0]] == p["answer"]
        assert len(p["text"]) == len(p["clues"])
    return len(cases) + len(expanded)

def check_codeword():
    slots = constant("codeword-press", "SLOTS")
    levels = constant("codeword-press", "LEVELS")
    for p in levels:
        solutions = []
        for words in permutations(p["bank"]):
            b = crossings(words, slots)
            if b is None:
                continue
            forward, inverse = {}, {}
            ok = True
            for code, char in zip(p["codes"], b):
                if code == 0:
                    ok &= char == ""
                    continue
                if not char or (code in forward and forward[code] != char) or (char in inverse and inverse[char] != code):
                    ok = False
                    break
                forward[code], inverse[char] = char, code
            if ok and all(forward.get(n) == p["answer"][n] for n in p["givens"]):
                solutions.append(forward)
        assert len(solutions) == 1
        assert all(p["answer"][n] == c for n,c in solutions[0].items())
    assert len(levels) == 16
    return len(levels)

def full_acrostics():
    """The generated list: one JSON object a line between "const LIST = [" and "]"."""
    text = (ROOT / "games/acrostic-notes/scripts/full_puzzles.gd").read_text(encoding="utf-8")
    body = text.split("const LIST = [\n", 1)[1].rsplit("\n]", 1)[0]
    return json.loads("[" + body + "]")

def check_acrostic():
    """The twelve warm-ups of 1.0 and the full acrostics of 1.1."""
    minis = constant("acrostic-notes", "MINIS")
    full = full_acrostics()
    for p in minis + full:
        used = set()
        for item in p["items"]:
            assert len(item["answer"]) == len(item["positions"])
            for letter, n in zip(item["answer"], item["positions"]):
                assert n not in used and p["phrase"][n] == letter
                used.add(n)
        assert len(p["items"]) >= 3
    for p in full:
        letters = {n for n, c in enumerate(p["phrase"]) if c.isalpha()}
        assert letters == {n for item in p["items"] for n in item["positions"]}
        assert "".join(item["answer"][0] for item in p["items"]) == p["title"].replace(" ", "")
        assert all(item["answer"] not in item["clue"].upper() for item in p["items"])
    assert len(minis) == 12
    assert len(full) == 90
    assert len({p["phrase"] for p in minis + full}) == 102
    return len(minis) + len(full)

def main():
    counts = [check_fill(), check_logic(), check_codeword(), check_acrostic()]
    print(f"Validated {sum(counts)} original fixtures: fill-ins, logic cases, assisted codewords, acrostics = {counts}.")
    print("This proves constrained fixture correctness, not UI runtime, clue quality, difficulty or commercial demand.")

if __name__ == "__main__":
    main()

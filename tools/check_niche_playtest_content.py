"""Independent content audit. No Godot, network or third-party dependencies."""
from itertools import permutations, product
from pathlib import Path
import json
import re

ROOT = Path(__file__).resolve().parents[1]

def constant(slug, name):
    path = ROOT / "games" / slug / "scripts" / "rules.gd"
    match = re.search(r"^const " + name + r"\s*=\s*(.+)$", path.read_text(encoding="utf8"), re.M)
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
    slots = constant("daily-fill-in", "SLOTS")
    levels = constant("daily-fill-in", "LEVELS")
    assert len(levels) == 24
    assert len({p["answer"][0] for p in levels}) == 24
    assert len({tuple(p["words"]) for p in levels}) == 24
    for p in levels:
        solutions = [w for w in permutations(p["words"]) if crossings(w, slots, p["given"])]
        assert len(solutions) == 1 and list(solutions[0]) == p["answer"]
    expanded = constant("daily-fill-in", "EDITIONS")
    assert len(expanded) == 46
    for p in expanded:
        def valid(words):
            board = [""] * 25
            for i, c in p["givens"]:
                board[i] = c
            for word, slot in zip(words, p["slots"]):
                for c, i in zip(word, slot):
                    if board[i] and board[i] != c:
                        return False
                    board[i] = c
            return True
        solutions = [w for w in permutations(p["words"]) if valid(w)]
        assert len(solutions) == 1 and list(solutions[0]) == p["answer"]
    return len(levels) + len(expanded)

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

def check_acrostic():
    levels = constant("acrostic-notes", "PUZZLES")
    for p in levels:
        used = set()
        for item in p["items"]:
            assert len(item["answer"]) == len(item["positions"])
            for letter, n in zip(item["answer"], item["positions"]):
                assert n not in used and p["phrase"][n] == letter
                used.add(n)
        assert len(p["items"]) >= 3
    assert len(levels) == 12
    return len(levels)

def main():
    counts = [check_fill(), check_logic(), check_codeword(), check_acrostic()]
    print(f"Validated {sum(counts)} original fixtures: fill-ins, logic cases, assisted codewords, mini acrostics = {counts}.")
    print("This proves constrained fixture correctness, not UI runtime, clue quality, difficulty or commercial demand.")

if __name__ == "__main__":
    main()

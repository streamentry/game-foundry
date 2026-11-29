#!/usr/bin/env python3
"""Generate and verify Odd Bloom levels (stdlib only, fixed seed, deterministic).

Level model (matches games/odd-bloom/scripts/pattern_factory.gd):
  - Each level is a typical motif shown on every card except one answer card,
    which differs from the typical motif in exactly one field.
  - Fields: petals, rings, leaves, style, mark. Only values the card renderer
    draws distinctly are used (rings: 1 vs 2; style and mark: 0 vs 1).
  - A level may carry a "base" motif for the typical card. Levels without one
    use the factory default motif.

Verification: for every level and every possible answer position, an
exhaustive solver tries each card as the answer. A card is a solution when all
other cards are identical to each other and it differs from them in exactly
one field. A level passes only when that set is exactly the stored answer.
Duplicates are rejected on the (count, typical motif, different motif) key.

Usage:
  python3 tools/levelgen/odd-bloom.py          # verify all levels, print new entries
  python3 tools/levelgen/odd-bloom.py --write  # also splice new entries and COUNT
                                               # into scripts/pattern_factory.gd
"""
import argparse
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "odd-bloom" / "scripts" / "pattern_factory.gd"

SEED = 20261129
TARGET_COUNT = 60
EXISTING_COUNT = 12
FIELDS = ["petals", "rings", "leaves", "style", "mark"]
DEFAULT_MOTIF = {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}
DRAWN_VALUES = {
    "petals": list(range(3, 9)),
    "rings": [1, 2],
    "leaves": list(range(0, 4)),
    "style": [0, 1],
    "mark": [0, 1],
}
BOARD_SIZES = (6, 9, 12, 16)
TEACHING_COUNT = 6  # boards 1-6 introduce one feature each and never move
BREATHER_POSITIONS = (9, 18, 27, 36, 45, 54)  # 1-based board numbers

# Four tiers, twelve levels each, ordered from salient to subtle differences.
# Board size stays at 16 for every new level: the 4-column grid is the widest
# that fits a 414-pt portrait screen with 76-pt cells, and sizes never shrink.
TIERS = [
    ("salient shapes", [
        ("style", 1, 0), ("style", 0, 1), ("mark", 1, 0), ("mark", 0, 1),
        ("rings", 1, 2), ("rings", 2, 1),
        ("leaves", 0, 1), ("leaves", 1, 0), ("leaves", 1, 2), ("leaves", 2, 1),
        ("leaves", 2, 3), ("leaves", 3, 2),
    ]),
    ("small counts", [
        ("petals", 3, 4), ("petals", 4, 3), ("petals", 4, 5), ("petals", 5, 4),
        ("petals", 5, 6), ("petals", 6, 5), ("petals", 3, 5), ("petals", 5, 3),
        ("petals", 4, 6), ("petals", 6, 4), ("leaves", 1, 3), ("leaves", 3, 1),
    ]),
    ("larger counts", [
        ("petals", 5, 6), ("petals", 6, 5), ("petals", 6, 7), ("petals", 7, 6),
        ("petals", 7, 8), ("petals", 8, 7), ("petals", 5, 7), ("petals", 7, 5),
        ("petals", 6, 8), ("petals", 8, 6), ("petals", 5, 8), ("petals", 8, 5),
    ]),
    ("subtle counts", [
        ("petals", 7, 8), ("petals", 8, 7), ("petals", 6, 7), ("petals", 7, 6),
    ] * 3),
]

TITLES = [
    "Open palm", "Morning dew", "Quiet garden", "Sunday bloom", "Tilted stem",
    "Two rings", "Ringed heart", "Dot or cross", "Diamond edge", "Hidden cross",
    "Left leaves", "Three to two",
    "Gentle count", "Five and four", "Stepping stones", "Soft sixes",
    "Pressed flower", "Half open", "Evening walk", "Long shadow",
    "Count by twos", "Narrow choice", "Quiet leaf", "Three to one",
    "Six or seven", "Garden path", "Pale corner", "Fine detail",
    "Stillwater", "Ring around", "Seven steps", "Full crown",
    "Steady hand", "Eight to six", "Bigger bouquet", "Sixes and eights",
    "Look twice", "Careful eyes", "Slow looking", "Round again",
    "Shine lightly", "Last leaf", "Almost equal", "Nearly the same",
    "Tiny difference", "Eight petals", "Seven petals", "Quiet bloom",
]

ENTRY_RE = re.compile(
    r'^\s*\{"title": "(?P<title>[^"]+)", "count": (?P<count>\d+), '
    r'"field": "(?P<field>\w+)", "usual": (?P<usual>\d+), '
    r'"different": (?P<different>\d+)'
    r'(?:, "base": \{(?P<base>[^}]*)\})?\},?\s*$')
BASE_RE = re.compile(r'"(\w+)": (\d+)')


Motif = dict[str, int]
Level = dict[str, object]


def diff_count(a: Motif, b: Motif) -> int:
    return sum(1 for f in FIELDS if a[f] != b[f])


def typical_of(level: Level) -> Motif:
    motif: Motif = dict(level.get("base", DEFAULT_MOTIF))  # type: ignore[arg-type]
    motif[str(level["field"])] = int(level["usual"])  # type: ignore[arg-type]
    return motif


def different_of(level: Level) -> Motif:
    motif = typical_of(level)
    motif[str(level["field"])] = int(level["different"])  # type: ignore[arg-type]
    return motif


def board_cards(level: Level, answer: int) -> list[Motif]:
    typical = typical_of(level)
    different = different_of(level)
    return [dict(different) if i == answer else dict(typical)
            for i in range(int(level["count"]))]  # type: ignore[arg-type]


def solve(cards: list[Motif]) -> list[int]:
    """Exhaustive solver: every card is tried as the answer."""
    solutions: list[int] = []
    for i, card in enumerate(cards):
        rest = [c for j, c in enumerate(cards) if j != i]
        if all(c == rest[0] for c in rest) and diff_count(rest[0], card) == 1:
            solutions.append(i)
    return solutions


def key_of(level: Level) -> tuple:
    typical = typical_of(level)
    different = different_of(level)
    return (level["count"],
            tuple(typical[f] for f in FIELDS),
            tuple(different[f] for f in FIELDS))


def verify(level: Level) -> list[str]:
    problems: list[str] = []
    count = int(level["count"])  # type: ignore[arg-type]
    if count not in BOARD_SIZES:
        problems.append("board size %d not allowed" % count)
    if level["field"] not in FIELDS:
        problems.append("unknown field %s" % level["field"])
        return problems
    if level["usual"] == level["different"]:
        problems.append("no difference")
    if set(typical_of(level)) != set(FIELDS):
        problems.append("base motif incomplete")
    typical = typical_of(level)
    different = different_of(level)
    for f in FIELDS:
        for name, motif in (("typical", typical), ("different", different)):
            if motif[f] not in DRAWN_VALUES[f]:
                problems.append("%s %s=%s is not drawn distinctly" % (name, f, motif[f]))
    for answer in range(count):
        found = solve(board_cards(level, answer))
        if found != [answer]:
            problems.append("answer %d: solver found %s" % (answer, found))
    return problems


def read_factory(text: str) -> tuple[list[str], int, int, list[Level]]:
    lines = text.split("\n")
    start = next(i for i, line in enumerate(lines) if line.startswith("const LEVELS: Array = ["))
    end = next(i for i in range(start + 1, len(lines)) if lines[i] == "]")
    levels: list[Level] = []
    for line in lines[start + 1:end]:
        match = ENTRY_RE.match(line)
        if match is None:
            raise SystemExit("unparsed level line: " + line)
        level = {
            "title": match["title"],
            "count": int(match["count"]),
            "field": match["field"],
            "usual": int(match["usual"]),
            "different": int(match["different"]),
        }
        if match["base"] is not None:
            level["base"] = {name: int(value) for name, value in BASE_RE.findall(match["base"])}
        levels.append(level)
    return lines, start, end, levels


def span(field: str) -> int:
    values = DRAWN_VALUES[field]
    return max(values) - min(values)


def difficulty(level: Level) -> int:
    """Higher is harder. Board size dominates, then subtlety, then distractor load.

    subtle  = 100 - gap * 100 // span, where gap is the odd flower's change and span
              is the range the field can draw. A 7-vs-8 petal count is subtler than a
              1-vs-2 ring, so the score is relative to what the field can show.
    variety = fields where the distractor flowers differ from DEFAULT_MOTIF. All
              distractors on one board are identical, so this counts how many
              features the surrounding flowers carry, not variation among them.
    score   = count * 1000 + subtle * 10 + variety
    """
    typical = typical_of(level)
    gap = abs(int(level["usual"]) - int(level["different"]))  # type: ignore[arg-type]
    subtle = 100 - gap * 100 // span(str(level["field"]))
    variety = sum(1 for f in FIELDS if typical[f] != DEFAULT_MOTIF[f])
    return int(level["count"]) * 1000 + subtle * 10 + variety  # type: ignore[arg-type]


def _runs(levels: list[Level], start: int) -> list[tuple[int, int, int]]:
    """Consecutive runs of equal board size from index start: (count, first, last), 0-based."""
    runs: list[tuple[int, int, int]] = []
    for i in range(start, len(levels)):
        count = int(levels[i]["count"])  # type: ignore[arg-type]
        if runs and runs[-1][0] == count:
            runs[-1] = (count, runs[-1][1], i)
        else:
            runs.append((count, i, i))
    return runs


def breather_order(levels: list[Level]) -> list[int]:
    """Fixed permutation (old 0-based index per new position).

    Teaching boards stay in place. Inside each board-size run, the easiest boards
    become the breathers at the breather positions in that run; the rest keep
    ascending difficulty, so the sequence rises between breathers.
    """
    order: list[int] = list(range(TEACHING_COUNT))
    for count, first, last in _runs(levels, TEACHING_COUNT):
        pool = list(range(first, last + 1))
        by_score = sorted(pool, key=lambda i: (difficulty(levels[i]), i))
        run_breathers = [p - 1 for p in BREATHER_POSITIONS if first + 1 <= p <= last + 1]
        chosen = by_score[:len(run_breathers)]
        rest = [i for i in by_score if i not in chosen]
        slots = iter(chosen)
        fill = iter(rest)
        for position in range(first, last + 1):
            order.append(next(slots) if position in run_breathers else next(fill))
    return order


def breather_problems(levels: list[Level]) -> list[str]:
    """Checks a list already in its final board order (1-based numbers in messages)."""
    problems: list[str] = []
    scores = [difficulty(level) for level in levels]
    counts = [int(level["count"]) for level in levels]  # type: ignore[arg-type]
    if len(levels) > 0:
        easiest = sorted(range(len(levels)), key=lambda i: (scores[i], i))
        if 0 not in easiest[:3]:
            problems.append("board 1 is not among the 3 easiest")
    for p in BREATHER_POSITIONS:
        i = p - 1
        if i >= len(levels):
            continue
        prior = [q for q in range(max(0, i - 4), i) if counts[q] == counts[i]]
        if not prior:
            problems.append("board %d: no same-size boards before it" % p)
            continue
        mean_prior = sum(scores[q] for q in prior) / len(prior)
        if not scores[i] < mean_prior:
            problems.append("board %d: score %d not below mean of boards before (%.1f)"
                            % (p, scores[i], mean_prior))
        if i + 1 < len(levels) and counts[i + 1] == counts[i] and not scores[i] < scores[i + 1]:
            problems.append("board %d: score %d not below board %d (%d)"
                            % (p, scores[i], p + 1, scores[i + 1]))
    return problems


def random_base(rng: random.Random, field: str, usual: int) -> Motif:
    base: Motif = {}
    for f in FIELDS:
        base[f] = usual if f == field else rng.choice(DRAWN_VALUES[f])
    return base


def generate(existing: list[Level]) -> list[Level]:
    rng = random.Random(SEED)
    seen = {key_of(level) for level in existing}
    titles_taken = {str(level["title"]) for level in existing}
    new_levels: list[Level] = []
    titles = iter(TITLES)
    for tier_name, combos in TIERS:
        for field, usual, different in combos:
            for _attempt in range(1000):
                level = {
                    "title": next(titles),
                    "count": 16,
                    "field": field,
                    "usual": usual,
                    "different": different,
                    "base": random_base(rng, field, usual),
                    "tier": tier_name,
                }
                if key_of(level) not in seen:
                    break
            else:
                raise SystemExit("could not draw a unique base for %s %d->%d" % (field, usual, different))
            if level["title"] in titles_taken:
                raise SystemExit("duplicate title " + level["title"])
            seen.add(key_of(level))
            titles_taken.add(level["title"])
            new_levels.append(level)
    return new_levels


def format_entry(level: Level) -> str:
    base_motif: Motif = level["base"]  # type: ignore[assignment]
    base = ", ".join('"%s": %d' % (f, base_motif[f]) for f in FIELDS)
    return ('    {"title": "%s", "count": %d, "field": "%s", "usual": %d, "different": %d, "base": {%s}},'
            % (level["title"], level["count"], level["field"], level["usual"], level["different"], base))


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--write", action="store_true",
                        help="splice new levels and COUNT into pattern_factory.gd")
    parser.add_argument("--reorder", action="store_true",
                        help="reorder existing boards for breathers in pattern_factory.gd")
    args = parser.parse_args()

    text = FACTORY.read_text(encoding="utf-8")
    lines, start, end, existing = read_factory(text)
    if len(existing) != EXISTING_COUNT and len(existing) != TARGET_COUNT:
        raise SystemExit("expected %d or %d levels, found %d" % (EXISTING_COUNT, TARGET_COUNT, len(existing)))

    failures = []
    for index, level in enumerate(existing):
        for problem in verify(level):
            failures.append("level %d (%s): %s" % (index + 1, level["title"], problem))
    if failures:
        print("\n".join(failures))
        raise SystemExit("existing levels failed verification; nothing written")

    new_levels = []
    if len(existing) == EXISTING_COUNT:
        new_levels = generate(existing)
        for index, level in enumerate(new_levels, start=EXISTING_COUNT + 1):
            for problem in verify(level):
                failures.append("level %d (%s): %s" % (index, level["title"], problem))
    if failures:
        print("\n".join(failures))
        raise SystemExit("generated levels failed verification; nothing written")

    all_levels = existing + new_levels
    keys = [key_of(level) for level in all_levels]
    titles = [level["title"] for level in all_levels]
    if len(set(keys)) != len(keys):
        raise SystemExit("duplicate level data found")
    if len(set(titles)) != len(titles):
        raise SystemExit("duplicate level titles found")

    solutions = [len(solve(board_cards(level, level_answer)))
                 for level in all_levels
                 for level_answer in [0]]
    sizes = {}
    for level in all_levels:
        sizes[level["count"]] = sizes.get(level["count"], 0) + 1
    print("levels: %d (existing %d, new %d)" % (len(all_levels), len(existing), len(new_levels)))
    print("board sizes: %s" % ", ".join("%d x%d" % (k, v) for k, v in sorted(sizes.items())))
    print("solver: every level has exactly one solution at every answer position "
          "(%d levels, %d answer positions checked)" % (
              len(all_levels), sum(level["count"] for level in all_levels)))
    print("solutions per level at answer 0: %s" % set(solutions))
    for level in new_levels:
        print(format_entry(level))

    if args.reorder:
        order = breather_order(existing)
        reordered = [existing[i] for i in order]
        problems = breather_problems(reordered)
        if problems:
            print("\n".join(problems))
            raise SystemExit("breather order failed; nothing written")
        for new_no, old_no in enumerate(order, start=1):
            if new_no != old_no + 1:
                print("board %2d -> %2d  %s  (score %d)" % (old_no + 1, new_no,
                      existing[old_no]["title"], difficulty(existing[old_no])))
        raw = lines[start + 1:end]
        updated = lines[:start + 1] + [raw[i] for i in order] + lines[end:]
        FACTORY.write_text("\n".join(updated), encoding="utf-8")
        print("reordered %s; breather positions %s" % (FACTORY, ", ".join(map(str, BREATHER_POSITIONS))))
        return 0

    breathers = breather_problems(existing)
    print("breathers: %s" % ("ok" if not breathers else "; ".join(breathers)))
    if breathers:
        return 1

    if args.write and new_levels:
        entries = [line for line in lines[start + 1:end]]
        entries.extend(format_entry(level) for level in new_levels)
        updated = lines[:start + 1] + entries + lines[end:]
        out = "\n".join(updated)
        out = re.sub(r"const COUNT: int = \d+", "const COUNT: int = %d" % len(all_levels), out, count=1)
        FACTORY.write_text(out, encoding="utf-8")
        print("wrote %s with COUNT = %d" % (FACTORY, len(all_levels)))
    return 0


if __name__ == "__main__":
    sys.exit(main())

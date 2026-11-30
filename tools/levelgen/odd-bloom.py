#!/usr/bin/env python3
"""Plan, generate and verify Odd Bloom boards (stdlib only, fixed seed, deterministic).

Board model (matches games/odd-bloom/scripts/pattern_factory.gd):
  - A board is a typical motif shown on every flower except one answer flower,
    which differs from the typical motif in exactly one field.
  - Fields: petals, rings, leaves, style, mark. Only values the card renderer
    draws distinctly are used (rings 1 or 2, style and mark 0 or 1).
  - Sizes 6, 9, 12, 16, 20 and 25 flowers. Sizes 20 and 25 use five columns.

Ideas (scripts/level_plan.gd, IDEA_NAMES): tags_of() reads each board's data and
returns the ideas it uses. The schedule below introduces one idea at a time, so
each board adds at most one tag not seen on an earlier board.

Board 1 is the easiest board of all (one ring, default motif), so the difficulty
test (board 1 among the 3 easiest) holds.

Usage:
  python3 tools/levelgen/odd-bloom.py           # plan, verify and print the schedule
  python3 tools/levelgen/odd-bloom.py --write   # also rewrite LEVELS and COUNT in pattern_factory.gd
  python3 tools/levelgen/odd-bloom.py --fresh SEED [--count N] [--out PATH]
      # N new boards from another seed; same builder and same verify(); never equal to a
      # shipped board; never writes into games/ (only to --out). Prints one FRESH line.
"""
import argparse
import json
import random
import re
import sys
import time
from itertools import permutations, product
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "odd-bloom" / "scripts" / "pattern_factory.gd"

SEED = 20261129
BOARD_COUNT = 200
FIELDS = ["petals", "rings", "leaves", "style", "mark"]
DEFAULT_MOTIF = {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}
DRAWN_VALUES = {
    "petals": list(range(3, 9)),
    "rings": [1, 2],
    "leaves": list(range(0, 4)),
    "style": [0, 1],
    "mark": [0, 1],
}
SPAN = {f: max(v) - min(v) for f, v in DRAWN_VALUES.items()}
SIZES = (6, 9, 12, 16, 20, 25)
BREATHER_STEP = 9
LAST_INTRO = 188          # the last idea arrives at or after BOARD_COUNT - 12
MAX_GAP = 12

# Idea introduction order. Board 1 introduces the first idea alone; board 2 adds the
# first distractor twist, because one feature alone has too few distinct boards to fill
# the first ten. Leaves cannot be introduced alone (every leaf pair is one step apart or
# uses 0 or 3), so the 3-leaf value arrives first on a petal board. The other eighteen
# ideas are spread evenly from board 12 to LAST_INTRO.
IDEA_ORDER = [
    "odd:rings", "surround:1", "odd:petals", "size:9", "value:leaves:3",
    "odd:leaves", "near:petals", "surround:2", "odd:style", "size:12",
    "value:petals:8", "odd:mark", "size:16", "near:leaves", "surround:3",
    "value:petals:3", "size:20", "value:leaves:0", "surround:4", "size:25",
]

IDEA_NAMES = {
    "odd:petals": "the odd flower differs in petal count",
    "odd:rings": "the odd flower differs in centre rings",
    "odd:leaves": "the odd flower differs in leaf count",
    "odd:style": "the odd flower differs in petal shape",
    "odd:mark": "the odd flower differs in centre mark",
    "near:petals": "the odd flower differs by one petal (subtle)",
    "near:leaves": "the odd flower differs by one leaf (subtle)",
    "surround:1": "the other flowers carry one feature away from the default",
    "surround:2": "the other flowers carry two features away from the default",
    "surround:3": "the other flowers carry three features away from the default",
    "surround:4": "the other flowers carry four features away from the default",
    "size:9": "a board of 9 flowers",
    "size:12": "a board of 12 flowers",
    "size:16": "a board of 16 flowers",
    "size:20": "a board of 20 flowers in five columns",
    "size:25": "a board of 25 flowers in five columns",
    "value:petals:3": "a flower with 3 petals appears",
    "value:petals:8": "a flower with 8 petals appears",
    "value:leaves:0": "a flower with no leaves appears",
    "value:leaves:3": "a flower with 3 leaves appears",
}

ADJECTIVES = ["Soft", "Quiet", "Pale", "Still", "Warm", "Gentle", "Morning", "Evening",
              "Tall", "Low", "Bright", "Mossy", "Plain", "Round", "Early", "Slow",
              "Clear", "Dappled", "Golden", "Wild"]
NOUNS = ["bloom", "garden", "petal", "bed", "path", "stem", "meadow", "border", "bud", "lawn"]

Motif = dict
Level = dict


def typical_of(level: Level) -> Motif:
    motif = dict(level["base"])
    motif[level["field"]] = level["usual"]
    return motif


def different_of(level: Level) -> Motif:
    motif = typical_of(level)
    motif[level["field"]] = level["different"]
    return motif


def board_cards(level: Level, answer: int) -> list:
    typical = typical_of(level)
    different = different_of(level)
    return [dict(different) if i == answer else dict(typical) for i in range(level["count"])]


def solve(cards: list) -> list:
    """Exhaustive solver: every card is tried as the answer."""
    solutions = []
    for i, card in enumerate(cards):
        rest = [c for j, c in enumerate(cards) if j != i]
        if all(c == rest[0] for c in rest) and sum(1 for f in FIELDS if rest[0][f] != card[f]) == 1:
            solutions.append(i)
    return solutions


def verify(level: Level) -> list:
    problems = []
    if level["count"] not in SIZES:
        problems.append("board size %d not allowed" % level["count"])
    if level["field"] not in FIELDS:
        return problems + ["unknown field %s" % level["field"]]
    if level["usual"] == level["different"]:
        problems.append("no difference")
    if set(level["base"]) != set(FIELDS):
        problems.append("base motif incomplete")
    for motif in (typical_of(level), different_of(level)):
        for f in FIELDS:
            if motif[f] not in DRAWN_VALUES[f]:
                problems.append("%s=%s is not drawn distinctly" % (f, motif[f]))
    for answer in range(level["count"]):
        found = solve(board_cards(level, answer))
        if found != [answer]:
            problems.append("answer %d: solver found %s" % (answer, found))
    return problems


def tags_of(level: Level) -> frozenset:
    """The ideas a board uses, read from its data. Mirrors scripts/level_plan.gd."""
    field = level["field"]
    typical = typical_of(level)
    different = different_of(level)
    tags = {"odd:" + field}
    if level["count"] != 6:
        tags.add("size:%d" % level["count"])
    if field in ("petals", "leaves") and abs(level["usual"] - level["different"]) == 1:
        tags.add("near:" + field)
    surround = sum(1 for f in FIELDS if f != field and typical[f] != DEFAULT_MOTIF[f])
    if surround:
        tags.add("surround:%d" % surround)
    petals = {typical["petals"], different["petals"]}
    leaves = {typical["leaves"], different["leaves"]}
    if 3 in petals:
        tags.add("value:petals:3")
    if 8 in petals:
        tags.add("value:petals:8")
    if 0 in leaves:
        tags.add("value:leaves:0")
    if 3 in leaves:
        tags.add("value:leaves:3")
    return frozenset(tags)


def difficulty(level: Level) -> int:
    """Higher is harder: count * 1000 + subtle * 10 + variety (same as test_breathers.gd)."""
    gap = abs(level["usual"] - level["different"])
    subtle = 100 - gap * 100 // SPAN[level["field"]]
    variety = sum(1 for f in FIELDS if typical_of(level)[f] != DEFAULT_MOTIF[f])
    return level["count"] * 1000 + subtle * 10 + variety


def key_of(level: Level) -> tuple:
    typical = typical_of(level)
    different = different_of(level)
    return (level["count"], tuple(typical[f] for f in FIELDS), tuple(different[f] for f in FIELDS))


def candidates() -> list:
    out = []
    for count in SIZES:
        for field in FIELDS:
            others = [f for f in FIELDS if f != field]
            for usual, different in permutations(DRAWN_VALUES[field], 2):
                for values in product(*(DRAWN_VALUES[f] for f in others)):
                    base = dict(zip(others, values))
                    base[field] = usual
                    level = {"count": count, "field": field, "usual": usual,
                             "different": different, "base": base}
                    out.append({"level": level, "tags": tags_of(level), "score": difficulty(level),
                                "key": key_of(level),
                                "order": (difficulty(level), count, FIELDS.index(field), usual,
                                          different, tuple(base[f] for f in FIELDS))})
    return out


def intro_schedule() -> dict:
    """Board number (1-based) -> idea introduced on that board."""
    schedule = {1: IDEA_ORDER[0], 2: IDEA_ORDER[1]}
    for j, tag in enumerate(IDEA_ORDER[2:], start=1):
        position = 2 + round((LAST_INTRO - 2) * j / (len(IDEA_ORDER) - 2))
        if position % BREATHER_STEP == 0:
            position += 1   # a breather board is the easiest of its size; an idea is not
        schedule[position] = tag
    return schedule


def size_positions(schedule: dict) -> dict:
    return {int(tag.split(":")[1]): pos for pos, tag in schedule.items() if tag.startswith("size:")}


def size_for(position: int, intro: str, sizes_at: dict) -> int:
    if intro and intro.startswith("size:"):
        return int(intro.split(":")[1])
    current, previous = 6, None
    for size in (9, 12, 16, 20, 25):
        if sizes_at[size] <= position:
            previous, current = current, size
    if previous is not None and position % 4 == 0:
        return previous
    return current


def quantile_for(position: int) -> float:
    step = position % BREATHER_STEP
    if step == 0:
        return 0.0
    return 0.2 + 0.7 * (step - 1) / (BREATHER_STEP - 2)


def build() -> list:
    rng = random.Random(SEED)
    pool_by_size = {s: [] for s in SIZES}
    for cand in candidates():
        pool_by_size[cand["level"]["count"]].append(cand)
    for size in SIZES:
        pool_by_size[size].sort(key=lambda c: c["order"])

    schedule = intro_schedule()
    sizes_at = size_positions(schedule)
    seen, used, boards = set(), set(), []
    intro_positions = sorted(schedule)
    for position in range(1, BOARD_COUNT + 1):
        new = schedule.get(position)
        size = size_for(position, new, sizes_at)
        recent = [p for p in intro_positions if position - 2 <= p < position]
        need = schedule[recent[-1]] if recent and not schedule[recent[-1]].startswith("size:") else None

        def admissible(cand, want):
            tags = cand["tags"]
            if cand["key"] in used or not (tags - seen) <= ({new} if new else set()):
                return False
            if new and new not in tags:
                return False
            return want is None or want in tags

        pool = [c for c in pool_by_size[size] if admissible(c, need)]
        if not pool and need:
            pool = [c for c in pool_by_size[size] if admissible(c, None)]
        if not pool:
            raise SystemExit("no board for position %d (size %d, idea %s)" % (position, size, new))
        if position == 1 or quantile_for(position) == 0.0:
            chosen = pool[0]
        else:
            index = round(quantile_for(position) * (len(pool) - 1))
            window = pool[max(0, index - 3): index + 4]
            chosen = rng.choice(window)
        seen |= chosen["tags"]
        used.add(chosen["key"])
        boards.append(chosen["level"])
    return boards


def titles(count: int) -> list:
    rng = random.Random(SEED + 1)
    combos = ["%s %s" % (a, n) for a in ADJECTIVES for n in NOUNS]
    rng.shuffle(combos)
    chosen = combos[:count]
    if any(len(t) > 16 for t in chosen) or len(set(chosen)) != count:
        raise SystemExit("title pool is not unique or too long")
    return chosen


def plan_problems(boards: list) -> list:
    """The same checks as tests/test_level_plan.gd and tests/test_breathers.gd."""
    problems = []
    seen = set()
    schedule = []
    tag_counts = [len(tags_of(b)) for b in boards]
    if any(tag_counts[0] > c for c in tag_counts[1:]):
        problems.append("board 1 does not have the fewest tags")
    last_new = 0
    gaps = []
    for index, board in enumerate(boards, start=1):
        tags = tags_of(board)
        new = sorted(tags - seen)
        if len(new) > 1:
            problems.append("board %d adds %d new ideas: %s" % (index, len(new), ", ".join(new)))
        for tag in new:
            if tag not in IDEA_NAMES:
                problems.append("board %d: idea %s has no name" % (index, tag))
            schedule.append((index, tag))
            if last_new:
                gaps.append(index - last_new)
            last_new = index
        seen |= tags
    if last_new < BOARD_COUNT - MAX_GAP:
        problems.append("last idea on board %d is before board %d" % (last_new, BOARD_COUNT - MAX_GAP))
    if gaps and max(gaps) > MAX_GAP:
        problems.append("gap of %d boards between new ideas" % max(gaps))
    scores = [difficulty(b) for b in boards]
    counts = [b["count"] for b in boards]
    ranked = sorted(range(len(boards)), key=lambda i: (scores[i], i))
    if 0 not in ranked[:3]:
        problems.append("board 1 is not among the 3 easiest")
    for k in range(1, BOARD_COUNT // BREATHER_STEP + 1):
        window = [b for b in range(9 * k - 1, 9 * k + 2) if 1 <= b <= BOARD_COUNT]
        if not any(is_breather(scores, counts, b - 1) for b in window):
            problems.append("no breather in boards %d-%d" % (window[0], window[-1]))
    return problems, schedule


def is_breather(scores: list, counts: list, index: int) -> bool:
    prior = [scores[q] for q in range(max(0, index - 4), index) if counts[q] == counts[index]]
    if not prior:
        return False
    if not scores[index] < sum(prior) / len(prior):
        return False
    if index + 1 < len(scores) and counts[index + 1] == counts[index]:
        return scores[index] < scores[index + 1]
    return True


def format_entry(level: Level, title: str) -> str:
    base = ", ".join('"%s": %d' % (f, level["base"][f]) for f in FIELDS)
    return ('    {"title": "%s", "count": %d, "field": "%s", "usual": %d, "different": %d, "base": {%s}},'
            % (title, level["count"], level["field"], level["usual"], level["different"], base))


# Titles for fresh boards only, given in order and skipping every shipped title. They avoid the
# ADJECTIVES x NOUNS combinations, which the shipped titles use up entirely.
FRESH_NAMES = [
    "Hazy orchard", "Cloud hedge", "Sunken pond", "Honey hush", "Dewy arbour",
    "Linen dapple", "Fern hollow", "Thistle ring", "Velvet hedge", "Apricot knot",
    "Tulip cup", "Pearl mist", "Lilac arch", "Cedar lane", "Ember thread",
    "Copper vine", "Marigold dot", "Rose lattice", "Pansy bed", "Snow crocus",
    "Mallow loop", "Bluebell swirl", "Cherry stripe", "Heath blush", "Nutmeg ring",
    "Thyme halo", "Foxglove spot", "Aster crown", "Wisteria fold", "Peony dome",
    "Sage tuft", "Lupin fleck", "Poppy freckle", "Daisy crest", "Iris curl",
    "Hyacinth whorl", "Dahlia spiral", "Quince blush", "Sorrel dapple", "Willow sprig",
    "Gentian crown", "Teasel ruff", "Cosmos fringe", "Lavender ring", "Phlox band",
    "Saffron tuft", "Mint stripe", "Cowslip halo", "Ivy fan", "Holly glint",
    "Viola dot", "Zinnia ruff", "Clematis swirl", "Snapdragon crest", "Lily fold",
    "Thrift cushion", "Rosehip band", "Chicory ring", "Hollyhock tuft", "Anemone cup",
    "Columbine spur", "Primrose halo", "Foxtail plume", "Nasturtium dot", "Vetch petal",
]


def fresh_main(seed: int, count: int, out: str | None) -> int:
    """New boards from `seed`: the existing candidate builder, verify() on every board,
    and no board equal to a shipped board. Writes only to `out` (never under games/)."""
    started = time.perf_counter()
    if seed == SEED:
        raise SystemExit("--fresh seed must differ from the shipped seed %d" % SEED)
    if out is not None and (ROOT / "games") in Path(out).resolve().parents:
        raise SystemExit("--out must not point into games/")
    shipped = {key_of(b) for b in build()}
    pool = [c["level"] for c in candidates()]
    random.Random(seed).shuffle(pool)
    made, seen = [], set()
    for level in pool:
        if len(made) == count:
            break
        key = key_of(level)
        if key in shipped or key in seen:
            continue
        seen.add(key)
        made.append(level)
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        print("FRESH_NAMES contains duplicates")
        return 1
    shipped_titles = set(titles(BOARD_COUNT))
    name_pool = [name for name in FRESH_NAMES if name not in shipped_titles]
    if len(name_pool) < len(made):
        print("not enough unused fresh names: need %d, have %d" % (len(made), len(name_pool)))
        return 1
    for level, name in zip(made, name_pool):
        level["name"] = name
    verified = [level for level in made if not verify(level)]
    shipped_duplicates = sum(1 for level in made if key_of(level) in shipped)
    seconds = time.perf_counter() - started
    if out is not None and verified == made:
        Path(out).write_text(json.dumps({"slug": "odd-bloom", "seed": seed, "boards": made},
                                        indent=1), encoding="utf-8")
    print("FRESH odd-bloom seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f" % (
        seed, len(made), len(verified), shipped_duplicates, seconds))
    return 0 if len(made) == len(verified) == count and shipped_duplicates == 0 else 1


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--write", action="store_true",
                        help="rewrite LEVELS and COUNT in pattern_factory.gd")
    parser.add_argument("--fresh", type=int, metavar="SEED",
                        help="make new boards from SEED instead of the shipped plan")
    parser.add_argument("--count", type=int, default=20, help="boards for --fresh (default 20)")
    parser.add_argument("--out", metavar="PATH", help="--fresh only: write the boards as JSON here")
    args = parser.parse_args()
    if args.fresh is not None:
        if args.write:
            parser.error("--fresh does not write pattern_factory.gd")
        return fresh_main(args.fresh, args.count, args.out)

    boards = build()
    failures = []
    for index, board in enumerate(boards, start=1):
        for problem in verify(board):
            failures.append("board %d: %s" % (index, problem))
    if len({key_of(b) for b in boards}) != len(boards):
        failures.append("duplicate boards found")
    problems, schedule = plan_problems(boards)
    failures.extend(problems)
    if failures:
        print("\n".join(failures))
        raise SystemExit("plan failed; nothing written")

    names = titles(len(boards))
    print("boards: %d, sizes: %s" % (len(boards), ", ".join(
        "%d x%d" % (s, sum(1 for b in boards if b["count"] == s)) for s in SIZES)))
    print("ideas: %d introduced" % len(schedule))
    for index, tag in schedule:
        print("  board %3d  %-16s %s" % (index, tag, IDEA_NAMES[tag]))
    breathers = [b for b in range(1, BOARD_COUNT + 1)
                 if b % BREATHER_STEP == 0 and is_breather([difficulty(x) for x in boards],
                                                          [x["count"] for x in boards], b - 1)]
    print("breathers at: %s" % " ".join(str(b) for b in breathers))
    minutes = BOARD_COUNT * 1
    print("runway: %d boards x about 1 minute = %d minutes (about %.1f hours), unmeasured" % (
        BOARD_COUNT, minutes, minutes / 60))

    if args.write:
        text = FACTORY.read_text(encoding="utf-8")
        start = text.index("const COUNT: int")
        end = text.index("static func _default_motif")
        lines = ["const COUNT: int = %d" % BOARD_COUNT,
                 'const FIELDS: Array = ["petals", "rings", "leaves", "style", "mark"]',
                 "const LEVELS: Array = ["]
        lines += [format_entry(b, names[i]) for i, b in enumerate(boards)]
        lines += ["]", "", "", ""]
        FACTORY.write_text(text[:start] + "\n".join(lines) + text[end:], encoding="utf-8")
        print("wrote %s with COUNT = %d" % (FACTORY, BOARD_COUNT))
    return 0


if __name__ == "__main__":
    sys.exit(main())

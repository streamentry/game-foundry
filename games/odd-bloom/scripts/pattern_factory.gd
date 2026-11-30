extends RefCounted
## Each level is a reproducible set of identical drawings plus EXACTLY ONE
## structurally different bloom. Difference is never based on color alone.

const COUNT: int = 200
const FIELDS: Array = ["petals", "rings", "leaves", "style", "mark"]
const LEVELS: Array = [
    {"title": "Mossy bed", "count": 6, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Pale path", "count": 6, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Round bed", "count": 6, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 7, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Slow bud", "count": 6, "field": "rings", "usual": 2, "different": 1, "base": {"petals": 5, "rings": 2, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Mossy bloom", "count": 6, "field": "rings", "usual": 2, "different": 1, "base": {"petals": 5, "rings": 2, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Low stem", "count": 6, "field": "rings", "usual": 2, "different": 1, "base": {"petals": 4, "rings": 2, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Low garden", "count": 6, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 6, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Evening stem", "count": 6, "field": "rings", "usual": 2, "different": 1, "base": {"petals": 6, "rings": 2, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Plain garden", "count": 6, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Round petal", "count": 6, "field": "rings", "usual": 2, "different": 1, "base": {"petals": 5, "rings": 2, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Morning bud", "count": 6, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 5, "rings": 1, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Plain stem", "count": 6, "field": "petals", "usual": 5, "different": 7, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Low bud", "count": 6, "field": "petals", "usual": 7, "different": 5, "base": {"petals": 7, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Bright lawn", "count": 6, "field": "petals", "usual": 5, "different": 7, "base": {"petals": 5, "rings": 1, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Warm stem", "count": 6, "field": "petals", "usual": 6, "different": 4, "base": {"petals": 6, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Tall path", "count": 6, "field": "petals", "usual": 6, "different": 4, "base": {"petals": 6, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Wild garden", "count": 6, "field": "petals", "usual": 6, "different": 4, "base": {"petals": 6, "rings": 1, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Warm path", "count": 6, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Pale garden", "count": 6, "field": "petals", "usual": 4, "different": 7, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Mossy petal", "count": 6, "field": "petals", "usual": 4, "different": 7, "base": {"petals": 4, "rings": 1, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Pale bud", "count": 6, "field": "petals", "usual": 7, "different": 4, "base": {"petals": 7, "rings": 2, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Quiet stem", "count": 6, "field": "petals", "usual": 5, "different": 7, "base": {"petals": 5, "rings": 2, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Plain bed", "count": 9, "field": "petals", "usual": 5, "different": 7, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Early stem", "count": 6, "field": "petals", "usual": 4, "different": 6, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Plain lawn", "count": 9, "field": "petals", "usual": 6, "different": 4, "base": {"petals": 6, "rings": 1, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Soft border", "count": 9, "field": "petals", "usual": 7, "different": 5, "base": {"petals": 7, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Slow petal", "count": 9, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Wild border", "count": 6, "field": "petals", "usual": 4, "different": 7, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Bright bud", "count": 9, "field": "petals", "usual": 4, "different": 7, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Wild meadow", "count": 9, "field": "rings", "usual": 2, "different": 1, "base": {"petals": 7, "rings": 2, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Plain bud", "count": 9, "field": "petals", "usual": 7, "different": 4, "base": {"petals": 7, "rings": 1, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Soft path", "count": 6, "field": "petals", "usual": 4, "different": 6, "base": {"petals": 4, "rings": 1, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Clear petal", "count": 9, "field": "petals", "usual": 6, "different": 4, "base": {"petals": 6, "rings": 1, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Dappled bloom", "count": 9, "field": "petals", "usual": 4, "different": 7, "base": {"petals": 4, "rings": 1, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Low border", "count": 9, "field": "petals", "usual": 7, "different": 4, "base": {"petals": 7, "rings": 1, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Plain border", "count": 6, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 5, "rings": 1, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Morning stem", "count": 9, "field": "rings", "usual": 2, "different": 1, "base": {"petals": 5, "rings": 2, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Early garden", "count": 9, "field": "rings", "usual": 2, "different": 1, "base": {"petals": 6, "rings": 2, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Gentle bloom", "count": 9, "field": "petals", "usual": 4, "different": 7, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Soft stem", "count": 6, "field": "petals", "usual": 7, "different": 4, "base": {"petals": 7, "rings": 1, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Dappled path", "count": 9, "field": "petals", "usual": 5, "different": 7, "base": {"petals": 5, "rings": 1, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Plain bloom", "count": 9, "field": "petals", "usual": 4, "different": 6, "base": {"petals": 4, "rings": 1, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Bright path", "count": 9, "field": "leaves", "usual": 3, "different": 1, "base": {"petals": 5, "rings": 1, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Golden meadow", "count": 6, "field": "leaves", "usual": 3, "different": 1, "base": {"petals": 5, "rings": 1, "leaves": 3, "style": 0, "mark": 1}},
    {"title": "Warm bud", "count": 9, "field": "leaves", "usual": 1, "different": 3, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Mossy lawn", "count": 9, "field": "rings", "usual": 2, "different": 1, "base": {"petals": 5, "rings": 2, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Low bloom", "count": 9, "field": "leaves", "usual": 1, "different": 3, "base": {"petals": 6, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Pale bloom", "count": 6, "field": "leaves", "usual": 3, "different": 1, "base": {"petals": 7, "rings": 1, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Round stem", "count": 9, "field": "petals", "usual": 7, "different": 4, "base": {"petals": 7, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Bright bloom", "count": 9, "field": "petals", "usual": 5, "different": 7, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Evening path", "count": 9, "field": "petals", "usual": 4, "different": 6, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Morning lawn", "count": 6, "field": "petals", "usual": 6, "different": 4, "base": {"petals": 6, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Round path", "count": 9, "field": "petals", "usual": 7, "different": 5, "base": {"petals": 7, "rings": 1, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Pale lawn", "count": 9, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Quiet petal", "count": 9, "field": "petals", "usual": 5, "different": 6, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Evening bed", "count": 6, "field": "petals", "usual": 5, "different": 6, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Dappled bud", "count": 9, "field": "petals", "usual": 4, "different": 5, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Soft lawn", "count": 9, "field": "petals", "usual": 4, "different": 6, "base": {"petals": 4, "rings": 1, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Plain petal", "count": 9, "field": "petals", "usual": 5, "different": 4, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Tall meadow", "count": 6, "field": "petals", "usual": 5, "different": 6, "base": {"petals": 5, "rings": 2, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Pale petal", "count": 9, "field": "petals", "usual": 6, "different": 5, "base": {"petals": 6, "rings": 1, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Golden garden", "count": 9, "field": "petals", "usual": 7, "different": 6, "base": {"petals": 7, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Low path", "count": 9, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Quiet garden", "count": 6, "field": "leaves", "usual": 1, "different": 3, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Warm bloom", "count": 9, "field": "leaves", "usual": 3, "different": 1, "base": {"petals": 4, "rings": 1, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Morning path", "count": 9, "field": "petals", "usual": 7, "different": 4, "base": {"petals": 7, "rings": 1, "leaves": 2, "style": 1, "mark": 0}},
    {"title": "Wild stem", "count": 9, "field": "petals", "usual": 5, "different": 7, "base": {"petals": 5, "rings": 2, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Still border", "count": 6, "field": "petals", "usual": 7, "different": 5, "base": {"petals": 7, "rings": 1, "leaves": 2, "style": 1, "mark": 0}},
    {"title": "Round lawn", "count": 9, "field": "petals", "usual": 4, "different": 5, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Gentle meadow", "count": 9, "field": "petals", "usual": 6, "different": 5, "base": {"petals": 6, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Golden bed", "count": 9, "field": "petals", "usual": 6, "different": 5, "base": {"petals": 6, "rings": 1, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Wild bed", "count": 6, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Warm garden", "count": 9, "field": "leaves", "usual": 1, "different": 3, "base": {"petals": 7, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Warm lawn", "count": 9, "field": "style", "usual": 0, "different": 1, "base": {"petals": 4, "rings": 2, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Evening bud", "count": 9, "field": "style", "usual": 0, "different": 1, "base": {"petals": 5, "rings": 2, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Gentle bed", "count": 6, "field": "style", "usual": 1, "different": 0, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 1, "mark": 1}},
    {"title": "Gentle path", "count": 9, "field": "petals", "usual": 7, "different": 5, "base": {"petals": 7, "rings": 1, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Still lawn", "count": 9, "field": "petals", "usual": 5, "different": 6, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Evening garden", "count": 9, "field": "petals", "usual": 5, "different": 4, "base": {"petals": 5, "rings": 2, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Early petal", "count": 6, "field": "petals", "usual": 6, "different": 5, "base": {"petals": 6, "rings": 1, "leaves": 2, "style": 0, "mark": 1}},
    {"title": "Early bed", "count": 9, "field": "style", "usual": 0, "different": 1, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Round bud", "count": 9, "field": "style", "usual": 1, "different": 0, "base": {"petals": 7, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Plain meadow", "count": 9, "field": "style", "usual": 1, "different": 0, "base": {"petals": 6, "rings": 1, "leaves": 1, "style": 1, "mark": 1}},
    {"title": "Clear stem", "count": 6, "field": "leaves", "usual": 3, "different": 1, "base": {"petals": 5, "rings": 2, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Mossy meadow", "count": 12, "field": "petals", "usual": 7, "different": 4, "base": {"petals": 7, "rings": 1, "leaves": 2, "style": 0, "mark": 1}},
    {"title": "Morning bed", "count": 12, "field": "petals", "usual": 6, "different": 4, "base": {"petals": 6, "rings": 1, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Gentle bud", "count": 12, "field": "petals", "usual": 7, "different": 5, "base": {"petals": 7, "rings": 1, "leaves": 1, "style": 1, "mark": 1}},
    {"title": "Dappled border", "count": 9, "field": "petals", "usual": 5, "different": 6, "base": {"petals": 5, "rings": 1, "leaves": 3, "style": 0, "mark": 1}},
    {"title": "Low petal", "count": 12, "field": "petals", "usual": 4, "different": 5, "base": {"petals": 4, "rings": 1, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Gentle border", "count": 12, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Clear path", "count": 12, "field": "style", "usual": 1, "different": 0, "base": {"petals": 7, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Plain path", "count": 9, "field": "style", "usual": 1, "different": 0, "base": {"petals": 5, "rings": 2, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Low lawn", "count": 12, "field": "leaves", "usual": 3, "different": 1, "base": {"petals": 7, "rings": 1, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Morning petal", "count": 12, "field": "petals", "usual": 4, "different": 7, "base": {"petals": 4, "rings": 2, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Bright border", "count": 12, "field": "petals", "usual": 6, "different": 8, "base": {"petals": 6, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Wild bud", "count": 9, "field": "petals", "usual": 6, "different": 8, "base": {"petals": 6, "rings": 1, "leaves": 1, "style": 1, "mark": 1}},
    {"title": "Wild lawn", "count": 12, "field": "petals", "usual": 7, "different": 8, "base": {"petals": 7, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Soft bed", "count": 12, "field": "petals", "usual": 4, "different": 5, "base": {"petals": 4, "rings": 1, "leaves": 3, "style": 0, "mark": 1}},
    {"title": "Still path", "count": 12, "field": "style", "usual": 0, "different": 1, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Clear bloom", "count": 9, "field": "rings", "usual": 2, "different": 1, "base": {"petals": 7, "rings": 2, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Soft petal", "count": 12, "field": "petals", "usual": 8, "different": 4, "base": {"petals": 8, "rings": 1, "leaves": 1, "style": 1, "mark": 1}},
    {"title": "Bright bed", "count": 12, "field": "leaves", "usual": 3, "different": 1, "base": {"petals": 5, "rings": 2, "leaves": 3, "style": 0, "mark": 1}},
    {"title": "Still garden", "count": 12, "field": "petals", "usual": 4, "different": 7, "base": {"petals": 4, "rings": 1, "leaves": 3, "style": 0, "mark": 1}},
    {"title": "Round meadow", "count": 9, "field": "petals", "usual": 5, "different": 7, "base": {"petals": 5, "rings": 2, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Slow stem", "count": 12, "field": "mark", "usual": 1, "different": 0, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 1, "mark": 1}},
    {"title": "Still bloom", "count": 12, "field": "mark", "usual": 1, "different": 0, "base": {"petals": 5, "rings": 1, "leaves": 3, "style": 1, "mark": 1}},
    {"title": "Mossy garden", "count": 12, "field": "mark", "usual": 1, "different": 0, "base": {"petals": 7, "rings": 1, "leaves": 3, "style": 0, "mark": 1}},
    {"title": "Mossy border", "count": 9, "field": "mark", "usual": 0, "different": 1, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Golden lawn", "count": 12, "field": "mark", "usual": 0, "different": 1, "base": {"petals": 7, "rings": 2, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Slow border", "count": 12, "field": "style", "usual": 1, "different": 0, "base": {"petals": 8, "rings": 2, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Mossy stem", "count": 12, "field": "leaves", "usual": 1, "different": 3, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Dappled stem", "count": 9, "field": "leaves", "usual": 3, "different": 1, "base": {"petals": 8, "rings": 2, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Still meadow", "count": 12, "field": "petals", "usual": 4, "different": 6, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Slow meadow", "count": 12, "field": "petals", "usual": 4, "different": 6, "base": {"petals": 4, "rings": 2, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Soft bud", "count": 12, "field": "petals", "usual": 7, "different": 8, "base": {"petals": 7, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Golden bloom", "count": 16, "field": "petals", "usual": 8, "different": 7, "base": {"petals": 8, "rings": 1, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Tall garden", "count": 16, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Bright stem", "count": 16, "field": "mark", "usual": 0, "different": 1, "base": {"petals": 8, "rings": 1, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Warm petal", "count": 16, "field": "style", "usual": 1, "different": 0, "base": {"petals": 8, "rings": 1, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Dappled garden", "count": 12, "field": "petals", "usual": 8, "different": 4, "base": {"petals": 8, "rings": 2, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Evening border", "count": 16, "field": "petals", "usual": 5, "different": 8, "base": {"petals": 5, "rings": 2, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Pale border", "count": 16, "field": "petals", "usual": 5, "different": 7, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Slow garden", "count": 16, "field": "petals", "usual": 4, "different": 6, "base": {"petals": 4, "rings": 1, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Clear border", "count": 12, "field": "petals", "usual": 7, "different": 6, "base": {"petals": 7, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Tall bloom", "count": 16, "field": "petals", "usual": 4, "different": 5, "base": {"petals": 4, "rings": 1, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Slow path", "count": 16, "field": "style", "usual": 0, "different": 1, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Morning garden", "count": 16, "field": "leaves", "usual": 1, "different": 2, "base": {"petals": 7, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Bright petal", "count": 12, "field": "leaves", "usual": 2, "different": 1, "base": {"petals": 4, "rings": 1, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Dappled meadow", "count": 16, "field": "leaves", "usual": 2, "different": 3, "base": {"petals": 5, "rings": 1, "leaves": 2, "style": 1, "mark": 0}},
    {"title": "Soft garden", "count": 16, "field": "petals", "usual": 8, "different": 5, "base": {"petals": 8, "rings": 1, "leaves": 3, "style": 0, "mark": 1}},
    {"title": "Quiet lawn", "count": 16, "field": "petals", "usual": 4, "different": 6, "base": {"petals": 4, "rings": 2, "leaves": 2, "style": 0, "mark": 0}},
    {"title": "Gentle lawn", "count": 12, "field": "leaves", "usual": 2, "different": 1, "base": {"petals": 5, "rings": 1, "leaves": 2, "style": 0, "mark": 1}},
    {"title": "Early border", "count": 16, "field": "leaves", "usual": 3, "different": 2, "base": {"petals": 7, "rings": 1, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Pale meadow", "count": 16, "field": "petals", "usual": 7, "different": 8, "base": {"petals": 7, "rings": 1, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Still bud", "count": 16, "field": "mark", "usual": 0, "different": 1, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Round bloom", "count": 12, "field": "rings", "usual": 2, "different": 1, "base": {"petals": 4, "rings": 2, "leaves": 2, "style": 1, "mark": 0}},
    {"title": "Warm meadow", "count": 16, "field": "style", "usual": 1, "different": 0, "base": {"petals": 8, "rings": 2, "leaves": 2, "style": 1, "mark": 0}},
    {"title": "Bright meadow", "count": 16, "field": "petals", "usual": 8, "different": 4, "base": {"petals": 8, "rings": 2, "leaves": 2, "style": 0, "mark": 1}},
    {"title": "Golden petal", "count": 16, "field": "petals", "usual": 7, "different": 4, "base": {"petals": 7, "rings": 1, "leaves": 3, "style": 0, "mark": 1}},
    {"title": "Mossy bud", "count": 12, "field": "petals", "usual": 6, "different": 4, "base": {"petals": 6, "rings": 2, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Early bloom", "count": 16, "field": "leaves", "usual": 2, "different": 1, "base": {"petals": 5, "rings": 1, "leaves": 2, "style": 0, "mark": 1}},
    {"title": "Quiet bed", "count": 16, "field": "leaves", "usual": 2, "different": 3, "base": {"petals": 8, "rings": 2, "leaves": 2, "style": 0, "mark": 1}},
    {"title": "Low bed", "count": 16, "field": "petals", "usual": 5, "different": 4, "base": {"petals": 5, "rings": 2, "leaves": 3, "style": 0, "mark": 1}},
    {"title": "Quiet bloom", "count": 12, "field": "mark", "usual": 0, "different": 1, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Evening petal", "count": 16, "field": "style", "usual": 1, "different": 0, "base": {"petals": 6, "rings": 1, "leaves": 2, "style": 1, "mark": 0}},
    {"title": "Still petal", "count": 16, "field": "mark", "usual": 1, "different": 0, "base": {"petals": 4, "rings": 1, "leaves": 3, "style": 1, "mark": 1}},
    {"title": "Tall petal", "count": 16, "field": "petals", "usual": 7, "different": 3, "base": {"petals": 7, "rings": 2, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Round border", "count": 12, "field": "leaves", "usual": 3, "different": 1, "base": {"petals": 3, "rings": 2, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Mossy path", "count": 16, "field": "petals", "usual": 3, "different": 6, "base": {"petals": 3, "rings": 2, "leaves": 1, "style": 1, "mark": 1}},
    {"title": "Slow bed", "count": 16, "field": "leaves", "usual": 1, "different": 2, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Quiet border", "count": 16, "field": "leaves", "usual": 2, "different": 1, "base": {"petals": 6, "rings": 2, "leaves": 2, "style": 0, "mark": 1}},
    {"title": "Still bed", "count": 12, "field": "petals", "usual": 4, "different": 3, "base": {"petals": 4, "rings": 1, "leaves": 3, "style": 0, "mark": 1}},
    {"title": "Early path", "count": 16, "field": "petals", "usual": 3, "different": 8, "base": {"petals": 3, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Evening bloom", "count": 16, "field": "style", "usual": 1, "different": 0, "base": {"petals": 5, "rings": 2, "leaves": 1, "style": 1, "mark": 1}},
    {"title": "Golden path", "count": 16, "field": "style", "usual": 1, "different": 0, "base": {"petals": 8, "rings": 1, "leaves": 3, "style": 1, "mark": 1}},
    {"title": "Slow bloom", "count": 12, "field": "leaves", "usual": 1, "different": 3, "base": {"petals": 3, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Morning meadow", "count": 20, "field": "petals", "usual": 4, "different": 7, "base": {"petals": 4, "rings": 1, "leaves": 2, "style": 0, "mark": 1}},
    {"title": "Wild petal", "count": 20, "field": "petals", "usual": 6, "different": 8, "base": {"petals": 6, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Tall bud", "count": 20, "field": "leaves", "usual": 1, "different": 2, "base": {"petals": 6, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Golden border", "count": 16, "field": "leaves", "usual": 2, "different": 1, "base": {"petals": 6, "rings": 2, "leaves": 2, "style": 1, "mark": 0}},
    {"title": "Gentle stem", "count": 20, "field": "petals", "usual": 4, "different": 3, "base": {"petals": 4, "rings": 2, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Quiet meadow", "count": 20, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Warm border", "count": 20, "field": "style", "usual": 1, "different": 0, "base": {"petals": 5, "rings": 2, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Dappled lawn", "count": 16, "field": "style", "usual": 1, "different": 0, "base": {"petals": 7, "rings": 2, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Tall bed", "count": 20, "field": "leaves", "usual": 1, "different": 3, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Bright garden", "count": 20, "field": "petals", "usual": 3, "different": 6, "base": {"petals": 3, "rings": 2, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Gentle garden", "count": 20, "field": "petals", "usual": 7, "different": 4, "base": {"petals": 7, "rings": 1, "leaves": 0, "style": 1, "mark": 0}},
    {"title": "Dappled bed", "count": 16, "field": "petals", "usual": 3, "different": 5, "base": {"petals": 3, "rings": 2, "leaves": 0, "style": 0, "mark": 1}},
    {"title": "Soft meadow", "count": 20, "field": "leaves", "usual": 0, "different": 1, "base": {"petals": 4, "rings": 1, "leaves": 0, "style": 0, "mark": 1}},
    {"title": "Slow lawn", "count": 20, "field": "petals", "usual": 3, "different": 4, "base": {"petals": 3, "rings": 2, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Early meadow", "count": 20, "field": "style", "usual": 0, "different": 1, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Round garden", "count": 16, "field": "style", "usual": 1, "different": 0, "base": {"petals": 4, "rings": 2, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Early bud", "count": 20, "field": "style", "usual": 1, "different": 0, "base": {"petals": 4, "rings": 1, "leaves": 3, "style": 1, "mark": 1}},
    {"title": "Quiet bud", "count": 20, "field": "leaves", "usual": 1, "different": 3, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 1}},
    {"title": "Morning border", "count": 20, "field": "petals", "usual": 3, "different": 6, "base": {"petals": 3, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Low meadow", "count": 16, "field": "petals", "usual": 4, "different": 6, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Clear garden", "count": 20, "field": "petals", "usual": 7, "different": 5, "base": {"petals": 7, "rings": 2, "leaves": 1, "style": 1, "mark": 1}},
    {"title": "Tall border", "count": 20, "field": "leaves", "usual": 0, "different": 1, "base": {"petals": 7, "rings": 2, "leaves": 0, "style": 1, "mark": 1}},
    {"title": "Morning bloom", "count": 20, "field": "petals", "usual": 3, "different": 4, "base": {"petals": 3, "rings": 2, "leaves": 2, "style": 1, "mark": 1}},
    {"title": "Clear meadow", "count": 16, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 3, "rings": 1, "leaves": 0, "style": 1, "mark": 1}},
    {"title": "Pale stem", "count": 20, "field": "mark", "usual": 0, "different": 1, "base": {"petals": 7, "rings": 2, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Gentle petal", "count": 20, "field": "mark", "usual": 0, "different": 1, "base": {"petals": 8, "rings": 2, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Wild bloom", "count": 20, "field": "petals", "usual": 7, "different": 3, "base": {"petals": 7, "rings": 2, "leaves": 3, "style": 0, "mark": 1}},
    {"title": "Soft bloom", "count": 16, "field": "leaves", "usual": 3, "different": 1, "base": {"petals": 6, "rings": 2, "leaves": 3, "style": 1, "mark": 1}},
    {"title": "Evening lawn", "count": 20, "field": "petals", "usual": 8, "different": 6, "base": {"petals": 8, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Warm bed", "count": 20, "field": "petals", "usual": 8, "different": 6, "base": {"petals": 8, "rings": 1, "leaves": 3, "style": 1, "mark": 1}},
    {"title": "Dappled petal", "count": 20, "field": "leaves", "usual": 3, "different": 2, "base": {"petals": 5, "rings": 1, "leaves": 3, "style": 1, "mark": 1}},
    {"title": "Clear bed", "count": 25, "field": "petals", "usual": 4, "different": 3, "base": {"petals": 4, "rings": 1, "leaves": 0, "style": 0, "mark": 1}},
    {"title": "Clear bud", "count": 25, "field": "rings", "usual": 1, "different": 2, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Golden bud", "count": 25, "field": "mark", "usual": 0, "different": 1, "base": {"petals": 8, "rings": 1, "leaves": 2, "style": 1, "mark": 0}},
    {"title": "Clear lawn", "count": 25, "field": "mark", "usual": 0, "different": 1, "base": {"petals": 8, "rings": 2, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Golden stem", "count": 20, "field": "petals", "usual": 8, "different": 4, "base": {"petals": 8, "rings": 1, "leaves": 3, "style": 1, "mark": 1}},
    {"title": "Pale bed", "count": 25, "field": "leaves", "usual": 3, "different": 1, "base": {"petals": 6, "rings": 2, "leaves": 3, "style": 1, "mark": 1}},
    {"title": "Evening meadow", "count": 25, "field": "petals", "usual": 3, "different": 5, "base": {"petals": 3, "rings": 1, "leaves": 1, "style": 1, "mark": 0}},
    {"title": "Tall lawn", "count": 25, "field": "petals", "usual": 8, "different": 6, "base": {"petals": 8, "rings": 2, "leaves": 2, "style": 0, "mark": 1}},
    {"title": "Tall stem", "count": 20, "field": "leaves", "usual": 3, "different": 2, "base": {"petals": 7, "rings": 1, "leaves": 3, "style": 1, "mark": 0}},
    {"title": "Quiet path", "count": 25, "field": "petals", "usual": 4, "different": 3, "base": {"petals": 4, "rings": 1, "leaves": 1, "style": 1, "mark": 1}},
    {"title": "Early lawn", "count": 25, "field": "style", "usual": 0, "different": 1, "base": {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}},
    {"title": "Still stem", "count": 25, "field": "mark", "usual": 0, "different": 1, "base": {"petals": 7, "rings": 2, "leaves": 3, "style": 0, "mark": 0}},
    {"title": "Wild path", "count": 20, "field": "mark", "usual": 0, "different": 1, "base": {"petals": 7, "rings": 2, "leaves": 0, "style": 1, "mark": 0}},
]


static func _default_motif() -> Dictionary:
    return {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}


static func make(index: int) -> Dictionary:
    var safe: int = clampi(index, 0, COUNT - 1)
    var template: Dictionary = LEVELS[safe]
    var typical: Dictionary = (template.get("base", _default_motif()) as Dictionary).duplicate(true)
    typical[template["field"]] = int(template["usual"])
    var different: Dictionary = typical.duplicate(true)
    different[template["field"]] = int(template["different"])

    var rng := RandomNumberGenerator.new()
    rng.seed = 73856093 * (safe + 1) + 19349663
    var n: int = int(template["count"])
    var answer: int = rng.randi_range(0, n - 1)
    var cards: Array = []
    for i in range(n):
        cards.append(different.duplicate(true) if i == answer else typical.duplicate(true))
    return {
        "name": template["title"],
        "count": n,
        "columns": columns_for(n),
        "cards": cards,
        "answer": answer,
        "feature": template["field"]
    }


## 3 columns up to 9 flowers, 4 up to 16, 5 above (60 pt tiles, which fit 375 pt wide).
static func columns_for(n: int) -> int:
    if n <= 9:
        return 3
    return 4 if n <= 16 else 5


static func difference_count(first: Dictionary, second: Dictionary) -> int:
    var changed: int = 0
    for field in FIELDS:
        if first.get(field) != second.get(field):
            changed += 1
    return changed


static func valid(level: Dictionary) -> bool:
    var cards: Array = level.get("cards", [])
    var n: int = level.get("count", 0)
    var answer: int = level.get("answer", -1)
    if n < 6 or n > 25 or cards.size() != n or answer < 0 or answer >= n:
        return false
    var common: Dictionary = cards[0] if answer != 0 else cards[1]
    var differences: int = 0
    for card in cards:
        var count: int = difference_count(common, card)
        if count == 1:
            differences += 1
        elif count != 0:
            return false
    return differences == 1 and difference_count(common, cards[answer]) == 1

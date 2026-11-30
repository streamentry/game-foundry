extends RefCounted
## Colour sets unlocked by banked progress (order matches dust_rules.gd PALETTE_UNLOCKS).
## Original hex values, named in palette.gd; tiles stay distinct by shape as well as colour.

const Palette = preload("res://scripts/palette.gd")


static func get_set(index: int) -> Dictionary:
    var sets: Array = [
        {
            "name": "Sand",
            "plot": Palette.SAND_PLOT,
            "dust": Palette.SAND_DUST,
            "stone": Palette.SAND_STONE,
            "reed": Palette.SAND_REED,
            "pool": Palette.SAND_POOL,
        },
        {
            "name": "Moss",
            "plot": Palette.MOSS_PLOT,
            "dust": Palette.MOSS_DUST,
            "stone": Palette.MOSS_STONE,
            "reed": Palette.MOSS_REED,
            "pool": Palette.MOSS_POOL,
        },
        {
            "name": "Koi",
            "plot": Palette.KOI_PLOT,
            "dust": Palette.KOI_DUST,
            "stone": Palette.KOI_STONE,
            "reed": Palette.KOI_REED,
            "pool": Palette.KOI_POOL,
        },
        {
            "name": "Moon",
            "plot": Palette.MOON_PLOT,
            "dust": Palette.MOON_DUST,
            "stone": Palette.MOON_STONE,
            "reed": Palette.MOON_REED,
            "pool": Palette.MOON_POOL,
        },
    ]
    return sets[clampi(index, 0, sets.size() - 1)]

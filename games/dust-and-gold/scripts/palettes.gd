extends RefCounted
## Colour sets unlocked by banked progress (order matches dust_rules.gd PALETTE_UNLOCKS).
## Original hex values; tiles stay distinct by shape as well as colour.


static func get_set(index: int) -> Dictionary:
    var sets: Array = [
        {
            "name": "Sand",
            "plot": Color("#E6DAC0"),
            "dust": Color("#8A8478"),
            "stone": Color("#6E6257"),
            "reed": Color("#4A7040"),
            "pool": Color("#2F5F78"),
        },
        {
            "name": "Moss",
            "plot": Color("#D5DEC3"),
            "dust": Color("#8C8A7E"),
            "stone": Color("#5B5346"),
            "reed": Color("#3E6B35"),
            "pool": Color("#2D5B6E"),
        },
        {
            "name": "Koi",
            "plot": Color("#F0D9C4"),
            "dust": Color("#8A8078"),
            "stone": Color("#7A5A1E"),
            "reed": Color("#A2472B"),
            "pool": Color("#2E5B73"),
        },
        {
            "name": "Moon",
            "plot": Color("#D3D9E4"),
            "dust": Color("#7B7F8A"),
            "stone": Color("#4B4F5C"),
            "reed": Color("#3F6A5E"),
            "pool": Color("#2B4A7A"),
        },
    ]
    return sets[clampi(index, 0, sets.size() - 1)]

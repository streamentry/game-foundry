extends RefCounted
## Sixty authored mirror arrangements with target placement derived from a known
## physical trajectory. Generation is deterministic and never changes at runtime.

const Rules = preload("res://scripts/ray_rules.gd")
const COUNT: int = 60

# "Solution" angles are used for authoring verification, not revealed in gameplay.
const TEMPLATES: Array = [
    {"name": "First light", "angle": -37.0, "mirrors": [], "count": 3},
    {"name": "Clear sky", "angle": -54.0, "mirrors": [], "count": 3},
    {"name": "Soft return", "angle": -38.0, "mirrors": [[0.72, 0.16, 0.72, 0.80]], "count": 3},
    {"name": "Blue horizon", "angle": -63.0, "mirrors": [[0.16, 0.24, 0.86, 0.24]], "count": 3},
    {"name": "Two reflections", "angle": -33.0, "mirrors": [[0.73, 0.16, 0.73, 0.85], [0.14, 0.20, 0.86, 0.20]], "count": 4},
    {"name": "Around the bend", "angle": -55.0, "mirrors": [[0.14, 0.21, 0.90, 0.21], [0.83, 0.18, 0.83, 0.92]], "count": 4},
    {"name": "Golden angle", "angle": -42.0, "mirrors": [[0.76, 0.10, 0.76, 0.86], [0.12, 0.18, 0.92, 0.18]], "count": 4},
    {"name": "Last turn", "angle": -57.0, "mirrors": [[0.12, 0.23, 0.90, 0.23], [0.84, 0.10, 0.84, 0.94]], "count": 4},
    {"name": "Wide Sky", "angle": -37.2, "mirrors": [[0.53, 0.21, 0.94, 0.21]], "count": 3},
    {"name": "Far Shore", "angle": -27.7, "mirrors": [[0.42, 0.19, 0.86, 0.65]], "count": 3},
    {"name": "Second Glance", "angle": -45.2, "mirrors": [[0.46, 0.28, 0.76, 0.28]], "count": 3},
    {"name": "Pale Ember", "angle": -38.3, "mirrors": [[0.7, 0.29, 0.7, 0.65]], "count": 3},
    {"name": "Paper Moon", "angle": -48.2, "mirrors": [[0.26, 0.2, 0.75, 0.2]], "count": 3},
    {"name": "Silver Lane", "angle": -49.4, "mirrors": [[0.45, 0.22, 0.94, 0.22]], "count": 3},
    {"name": "Cedar Path", "angle": -49.7, "mirrors": [[0.47, 0.2, 0.82, 0.2]], "count": 3},
    {"name": "Harbor Bell", "angle": -50.3, "mirrors": [[0.23, 0.18, 0.74, 0.18]], "count": 3},
    {"name": "Hollow Bell", "angle": -53.0, "mirrors": [[0.39, 0.17, 0.94, 0.17]], "count": 3},
    {"name": "Still Water", "angle": -42.1, "mirrors": [[0.53, 0.35, 0.94, 0.35]], "count": 3},
    {"name": "Long Shadow", "angle": -31.7, "mirrors": [[0.9, 0.26, 0.9, 0.94]], "count": 3},
    {"name": "Low Lantern", "angle": -31.7, "mirrors": [[0.87, 0.15, 0.87, 0.7]], "count": 3},
    {"name": "Morning Glass", "angle": -38.0, "mirrors": [[0.78, 0.27, 0.78, 0.71]], "count": 3},
    {"name": "Warm Stone", "angle": -53.5, "mirrors": [[0.28, 0.17, 0.67, 0.17], [0.61, 0.45, 0.61, 0.94]], "count": 3},
    {"name": "Owl Corner", "angle": -63.6, "mirrors": [[0.45, 0.39, 0.8, 0.75], [0.28, 0.12, 0.58, 0.06]], "count": 3},
    {"name": "Lantern Row", "angle": -36.0, "mirrors": [[0.54, 0.12, 0.94, 0.47], [0.21, 0.62, 0.06, 0.33]], "count": 3},
    {"name": "Ferry Light", "angle": -70.6, "mirrors": [[0.18, 0.17, 0.81, 0.17], [0.81, 0.53, 0.41, 0.83]], "count": 3},
    {"name": "Tin Roof", "angle": -31.8, "mirrors": [[0.31, 0.37, 0.06, 0.06], [0.74, 0.26, 0.74, 0.84]], "count": 4},
    {"name": "Open Window", "angle": -53.3, "mirrors": [[0.14, 0.15, 0.79, 0.15], [0.83, 0.5, 0.94, 0.8]], "count": 3},
    {"name": "Night Mirror", "angle": -71.1, "mirrors": [[0.41, 0.77, 0.94, 0.77], [0.13, 0.15, 0.47, 0.06]], "count": 4},
    {"name": "Quiet Bay", "angle": -59.6, "mirrors": [[0.37, 0.77, 0.84, 0.77], [0.36, 0.35, 0.69, 0.35]], "count": 3},
    {"name": "Plum Dusk", "angle": -23.8, "mirrors": [[0.06, 0.52, 0.37, 0.52], [0.86, 0.16, 0.86, 0.76]], "count": 4},
    {"name": "Thin Thread", "angle": -56.5, "mirrors": [[0.38, 0.32, 0.06, 0.06], [0.72, 0.11, 0.34, 0.06]], "count": 4},
    {"name": "Copper Sun", "angle": -76.6, "mirrors": [[0.19, 0.21, 0.47, 0.06], [0.85, 0.18, 0.85, 0.52]], "count": 3},
    {"name": "Glass Garden", "angle": -69.5, "mirrors": [[0.15, 0.19, 0.5, 0.19], [0.51, 0.83, 0.94, 0.83]], "count": 3},
    {"name": "Keel Line", "angle": -65.8, "mirrors": [[0.4, 0.1, 0.84, 0.06], [0.42, 0.49, 0.94, 0.49]], "count": 4},
    {"name": "Bright Angle", "angle": -63.4, "mirrors": [[0.43, 0.11, 0.77, 0.06], [0.53, 0.56, 0.94, 0.56], [0.13, 0.46, 0.06, 0.06]], "count": 4},
    {"name": "Narrow Bridge", "angle": -54.2, "mirrors": [[0.52, 0.84, 0.94, 0.84], [0.39, 0.25, 0.94, 0.25], [0.35, 0.1, 0.06, 0.06]], "count": 4},
    {"name": "Sleeping Pond", "angle": -74.8, "mirrors": [[0.54, 0.25, 0.94, 0.25], [0.2, 0.08, 0.66, 0.06], [0.75, 0.47, 0.94, 0.75]], "count": 4},
    {"name": "Fern Gate", "angle": -27.5, "mirrors": [[0.32, 0.82, 0.71, 0.82], [0.89, 0.08, 0.89, 0.86], [0.26, 0.32, 0.26, 0.66]], "count": 4},
    {"name": "Ribbon Bend", "angle": -22.3, "mirrors": [[0.19, 0.27, 0.06, 0.56], [0.42, 0.31, 0.94, 0.31], [0.85, 0.5, 0.85, 0.94]], "count": 4},
    {"name": "Half Moon", "angle": -59.0, "mirrors": [[0.71, 0.53, 0.71, 0.94], [0.34, 0.16, 0.94, 0.16], [0.15, 0.09, 0.15, 0.53]], "count": 4},
    {"name": "Ivory Hall", "angle": -32.6, "mirrors": [[0.74, 0.4, 0.74, 0.94], [0.48, 0.09, 0.48, 0.41], [0.15, 0.63, 0.06, 0.29]], "count": 4},
    {"name": "Cloud Break", "angle": -58.0, "mirrors": [[0.34, 0.23, 0.69, 0.23], [0.33, 0.69, 0.67, 0.69], [0.33, 0.41, 0.76, 0.41]], "count": 4},
    {"name": "North Wall", "angle": -65.7, "mirrors": [[0.32, 0.82, 0.69, 0.82], [0.22, 0.18, 0.94, 0.18], [0.28, 0.35, 0.94, 0.35]], "count": 4},
    {"name": "Dial Sun", "angle": -20.6, "mirrors": [[0.82, 0.12, 0.94, 0.62], [0.7, 0.11, 0.7, 0.77], [0.3, 0.31, 0.3, 0.66]], "count": 4},
    {"name": "Field Mirror", "angle": -70.4, "mirrors": [[0.15, 0.15, 0.44, 0.06], [0.84, 0.52, 0.84, 0.94], [0.43, 0.52, 0.43, 0.94]], "count": 4},
    {"name": "Salt Wind", "angle": -66.7, "mirrors": [[0.48, 0.4, 0.92, 0.4], [0.33, 0.82, 0.94, 0.82], [0.32, 0.29, 0.69, 0.29]], "count": 4},
    {"name": "Dove Feather", "angle": -25.9, "mirrors": [[0.41, 0.22, 0.84, 0.22], [0.64, 0.42, 0.94, 0.68], [0.47, 0.86, 0.94, 0.86]], "count": 4},
    {"name": "Maple Turn", "angle": -58.5, "mirrors": [[0.5, 0.15, 0.94, 0.15], [0.44, 0.83, 0.94, 0.83], [0.12, 0.17, 0.06, 0.48], [0.41, 0.4, 0.41, 0.71]], "count": 4},
    {"name": "Iron Arch", "angle": -67.6, "mirrors": [[0.78, 0.36, 0.78, 0.94], [0.41, 0.54, 0.41, 0.94], [0.14, 0.14, 0.92, 0.14], [0.52, 0.52, 0.52, 0.94]], "count": 4},
    {"name": "Jade Pool", "angle": -40.2, "mirrors": [[0.41, 0.12, 0.82, 0.06], [0.6, 0.4, 0.6, 0.94], [0.89, 0.25, 0.89, 0.68], [0.38, 0.32, 0.06, 0.67]], "count": 4},
    {"name": "Wheat Field", "angle": -57.4, "mirrors": [[0.63, 0.47, 0.63, 0.94], [0.26, 0.17, 0.7, 0.17], [0.77, 0.51, 0.94, 0.06], [0.17, 0.52, 0.06, 0.06]], "count": 4},
    {"name": "Lamp Post", "angle": -68.5, "mirrors": [[0.16, 0.4, 0.47, 0.4], [0.34, 0.85, 0.94, 0.85], [0.66, 0.44, 0.94, 0.7], [0.12, 0.18, 0.51, 0.18]], "count": 4},
    {"name": "Clock Glass", "angle": -58.8, "mirrors": [[0.27, 0.71, 0.84, 0.71], [0.15, 0.22, 0.06, 0.67], [0.35, 0.43, 0.67, 0.43], [0.49, 0.9, 0.94, 0.9]], "count": 4},
    {"name": "Last Lantern", "angle": -24.8, "mirrors": [[0.69, 0.22, 0.31, 0.06], [0.18, 0.48, 0.06, 0.2], [0.38, 0.9, 0.94, 0.9], [0.86, 0.15, 0.86, 0.59]], "count": 4},
    {"name": "Bell Tower", "angle": -60.3, "mirrors": [[0.28, 0.44, 0.94, 0.44], [0.4, 0.77, 0.72, 0.77], [0.66, 0.33, 0.21, 0.06], [0.73, 0.14, 0.45, 0.06]], "count": 4},
    {"name": "Velvet Hour", "angle": -63.5, "mirrors": [[0.63, 0.28, 0.94, 0.06], [0.51, 0.18, 0.1, 0.06], [0.3, 0.41, 0.94, 0.41], [0.46, 0.82, 0.94, 0.82]], "count": 4},
    {"name": "Feather Drop", "angle": -54.4, "mirrors": [[0.15, 0.23, 0.7, 0.23], [0.18, 0.5, 0.86, 0.5], [0.53, 0.78, 0.94, 0.78], [0.5, 0.36, 0.94, 0.36]], "count": 4},
    {"name": "Kite String", "angle": -69.3, "mirrors": [[0.75, 0.57, 0.94, 0.22], [0.25, 0.7, 0.9, 0.7], [0.43, 0.88, 0.94, 0.88], [0.21, 0.27, 0.63, 0.06]], "count": 4},
    {"name": "Garden Wall", "angle": -18.3, "mirrors": [[0.65, 0.54, 0.65, 0.94], [0.77, 0.53, 0.77, 0.94], [0.41, 0.18, 0.72, 0.18], [0.13, 0.65, 0.06, 0.24]], "count": 4},
    {"name": "Sand Ledge", "angle": -60.2, "mirrors": [[0.7, 0.35, 0.94, 0.06], [0.41, 0.11, 0.81, 0.06], [0.51, 0.52, 0.94, 0.52], [0.19, 0.06, 0.19, 0.6]], "count": 4},
]


static func authored_angle(index: int) -> float:
    return float(TEMPLATES[clampi(index, 0, COUNT - 1)]["angle"])


static func _position_on_route(path: PackedVector2Array, fraction: float) -> Vector2:
    var total: float = 0.0
    for j in range(path.size() - 1):
        total += path[j].distance_to(path[j + 1])
    var remaining: float = total * fraction
    for j in range(path.size() - 1):
        var segment_length: float = path[j].distance_to(path[j + 1])
        if remaining <= segment_length:
            return path[j].lerp(path[j + 1], remaining / maxf(0.0001, segment_length))
        remaining -= segment_length
    return path[path.size() - 1]


static func make(index: int) -> Dictionary:
    var template: Dictionary = TEMPLATES[clampi(index, 0, COUNT - 1)]
    var mirrors: Array = []
    for coords in template["mirrors"]:
        mirrors.append({
            "a": Vector2(coords[0], coords[1]),
            "b": Vector2(coords[2], coords[3])
        })

    var level: Dictionary = {
        "name": template["name"],
        "mirrors": mirrors,
        "targets": [],
        "radius": 0.055
    }
    var calibration: Dictionary = Rules.simulate(level, float(template["angle"]), false)
    var route: PackedVector2Array = calibration["path"]
    var fractions: Array = [0.19, 0.45, 0.74]
    if int(template["count"]) == 4:
        fractions = [0.17, 0.37, 0.60, 0.81]
    for fraction in fractions:
        level["targets"].append(_position_on_route(route, float(fraction)))
    return level

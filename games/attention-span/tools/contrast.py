import sys
def lum(h):
    h = h.lstrip('#')
    c = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
def ratio(a, b):
    la, lb = sorted([lum(a), lum(b)], reverse=True)
    return (la + 0.05) / (lb + 0.05)
pairs = [
    ("INK", "#1F2933", "BG", "#F4F1E9"),
    ("INK", "#1F2933", "SURFACE", "#E6E0D2"),
    ("INK_MUTED", "#4B5563", "SURFACE", "#E6E0D2"),
    ("INK", "#1F2933", "NOISE1", "#FBF1D2"),
    ("INK", "#1F2933", "NOISE2", "#F7DCC4"),
    ("INK", "#1F2933", "NOISE3", "#F1C7C0"),
    ("INK", "#1F2933", "THREAD", "#DCEBE6"),
    ("AURA_INK", "#7A3E06", "NOISE1", "#FBF1D2"),
    ("AURA_INK", "#7A3E06", "NOISE2", "#F7DCC4"),
    ("AURA_INK", "#7A3E06", "NOISE3", "#F1C7C0"),
    ("INK", "#1F2933", "FOCUS5", "#9FD3C6"),
    ("WHITE", "#FFFFFF", "FOCUS6", "#3C8A7B"),
    ("WHITE", "#FFFFFF", "FOCUS7", "#2A7568"),
    ("WHITE", "#FFFFFF", "FOCUS8", "#0F5E58"),
    ("DOOM_INK", "#2F2A24", "DOOM", "#BDB6A8"),
    ("ACCENT_BTN_INK", "#FFFFFF", "ACCENT", "#0F5E58"),
    ("INK", "#1F2933", "SURFACE_ALT", "#D8D1C0"),
    ("INK", "#1F2933", "EMPTY", "#ECE7DB"),
    ("INK", "#1F2933", "BTN", "#FFFFFF"),
    ("ACCENT_TEXT", "#0F5E58", "BG", "#F4F1E9"),
    ("AURA_EDGE", "#B45309", "SURFACE", "#E6E0D2"),
]
for name, fg, bgname, bg in pairs:
    print("%-16s %-8s on %-12s %-8s %.2f" % (name, fg, bgname, bg, ratio(fg, bg)))

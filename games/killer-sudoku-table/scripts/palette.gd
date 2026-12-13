extends RefCounted
## Killer Sudoku Table palette: warm graph paper, graphite ink, a violet pen for your
## numbers and cages, a yellow highlighter for the square you are on. See ../DESIGN.md.

const PAPER := Color("#F1EEE5")        # page
const PAPER_DEEP := Color("#E4DFD0")   # tool tray, sheet wells
const CELL := Color("#FBF9F2")         # board squares
const INK := Color("#1D2327")          # sums, rules, text
const INK_SOFT := Color("#565D62")     # secondary text, pencil notes
const VIOLET := Color("#4A3FA6")       # your numbers, cage outlines, primary keys
const VIOLET_DEEP := Color("#2F2680")  # pressed keys, selected frame
const VIOLET_TINT := Color("#E3E0F2")  # row, column and box of the selected square
const HILITE := Color("#F7DE5A")       # selected square (highlighter)
const HILITE_SOFT := Color("#FBEEA6")  # squares a hint is about
const RED := Color("#B3261E")          # a number that does not fit
const RED_TINT := Color("#F6DAD6")
const ON_VIOLET := Color("#FFFFFF")
const LINE := Color("#D5CFBE")         # sheet hairlines
const SHADOW := Color(0.08, 0.08, 0.16, 0.38)

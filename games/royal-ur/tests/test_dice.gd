extends SceneTree
## The app dice: published vectors, the formula recomputed by hand, the distribution over
## 200,000 throws, the code and the seed.
const Dice = preload("res://scripts/dice.gd")

const THROWS := 200000
## Computed outside the engine with Python's hashlib:
## popcount(sha256("ur:<seed>:<index>")[0] & 15), and sha256("ur-seed:<seed>")[:8].
const VECTORS := [
	[0, "c0057376", [2, 2, 2, 2, 2, 1, 1, 3, 2, 1, 2, 2, 3, 3, 3, 1], 2],
	[1, "a35e59ca", [2, 1, 1, 4, 4, 2, 1, 2, 2, 3, 2, 3, 3, 2, 2, 2], 0],
	[42, "c56ab9f8", [3, 2, 2, 2, 2, 3, 3, 4, 2, 3, 3, 3, 1, 1, 0, 3], 4],
	[123456789, "0889fdf5", [2, 1, 3, 2, 2, 2, 2, 3, 2, 1, 1, 2, 2, 2, 2, 1], 4],
	[9007199254740991, "2fb04c29", [1, 1, 3, 1, 2, 1, 3, 3, 3, 2, 2, 1, 0, 2, 1, 3], 1],
]
## Python's counts of totals 0..4 for seed 20270102, indices 0..199999.
const COUNTS := [12435, 49877, 75154, 50170, 12364]

var checks := 0
var failed := 0
var catch: Catch


class Catch extends Logger:
	var errors := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type != 1:
			errors += 1


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		if failed <= 20:
			print("FAIL: " + message)


func _initialize() -> void:
	catch = Catch.new()
	OS.add_logger(catch)
	var sections := 0
	sections += _vectors()
	sections += _formula()
	sections += _distribution()
	sections += _seeds()
	expect(sections == 4, "every section ran to its end (%d of 4)" % sections)
	expect(catch.errors == 0, "the engine reported no error (%d)" % catch.errors)
	print("test_dice: %d checks, %d failed" % [checks, failed])
	quit(1 if failed > 0 else 0)


func _vectors() -> int:
	for v: Array in VECTORS:
		var seed_value: int = v[0]
		expect(Dice.code(seed_value) == v[1], "code of %d is %s, got %s" % [seed_value, v[1], Dice.code(seed_value)])
		var first: Array = v[2]
		for i in first.size():
			expect(Dice.throw_at(seed_value, i) == first[i], "throw %d of seed %d is %d" % [i, seed_value, first[i]])
		expect(Dice.throw_at(seed_value, 1000) == v[3], "throw 1000 of seed %d" % seed_value)
	# Pure: the same question gets the same answer, whatever was asked in between.
	var a := Dice.throw_at(42, 7)
	Dice.throw_at(42, 900)
	Dice.throw_at(7, 7)
	expect(Dice.throw_at(42, 7) == a, "throw_at is pure")
	return 1


## The formula as the app tells it to the player, recomputed here step by step.
func _formula() -> int:
	for i in 500:
		var seed_value := 5550000 + i * 977
		var text := "ur:%d:%d" % [seed_value, i]
		expect(Dice.throw_text(seed_value, i) == text, "throw_text")
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(text.to_ascii_buffer())
		var byte := int(ctx.finish()[0])
		var marks := [(byte & 1) != 0, (byte & 2) != 0, (byte & 4) != 0, (byte & 8) != 0]
		var value := marks.count(true)
		expect(Dice.throw_at(seed_value, i) == value, "the four low bits of the first byte, %s" % text)
		expect(Dice.faces(seed_value, i) == marks, "faces are those four bits, %s" % text)
		expect(Dice.code_text(seed_value) == "ur-seed:%d" % seed_value, "code_text")
		expect(Dice.code(seed_value) == ("ur-seed:%d" % seed_value).sha256_text().left(8), "code of %d" % seed_value)
	return 1


func _distribution() -> int:
	var counts := [0, 0, 0, 0, 0]
	for i in THROWS:
		var v := Dice.throw_at(20270102, i)
		expect_quiet(v >= 0 and v <= 4, "a throw is 0..4")
		counts[v] += 1
	expect(counts == COUNTS, "counts over %d throws match Python: %s" % [THROWS, str(counts)])
	var chi := 0.0
	var weights := [1, 4, 6, 4, 1]
	for t in 5:
		var want: float = THROWS * weights[t] / 16.0
		chi += pow(counts[t] - want, 2) / want
		var sigma := sqrt(THROWS * (weights[t] / 16.0) * (1.0 - weights[t] / 16.0))
		expect(absf(counts[t] - want) < 4.0 * sigma, "total %d within 4 sigma of %d/16" % [t, weights[t]])
	# 18.47 is the 0.1% point of chi-square with 4 degrees of freedom.
	expect(chi < 18.47, "chi-square %.2f under 18.47" % chi)
	print("  distribution over %d throws: %s, chi-square %.2f" % [THROWS, str(counts), chi])
	return 1


## A check that is counted only when it fails (inside a long loop).
func expect_quiet(ok: bool, message: String) -> void:
	if not ok:
		expect(false, message)


func _seeds() -> int:
	var seen := {}
	var high := 0
	var low := 0
	for i in 4000:
		var s := Dice.new_seed()
		expect_quiet(s >= 0 and s < (1 << 53), "a seed is in 0..2^53-1, got %d" % s)
		seen[s] = true
		if s >= (1 << 52):
			high += 1
		if (s & 1) == 1:
			low += 1
	expect(seen.size() == 4000, "4000 seeds, all different")
	expect(high > 1700 and high < 2300, "the top bit of the seed is used (%d of 4000)" % high)
	expect(low > 1700 and low < 2300, "the bottom bit of the seed is used (%d of 4000)" % low)
	return 1

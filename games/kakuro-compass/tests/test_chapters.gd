extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Chapters = preload("res://scripts/chapters.gd")
var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    var names: Array = Chapters.NAMES
    expect(names.size() == 6, "six chapter names")
    var unique: Dictionary = {}
    for name in names:
        unique[name] = true
        expect(String(name).length() <= 22, "chapter name fits: " + String(name))
    expect(unique.size() == 6, "chapter names are unique")
    var counts: Dictionary = {}
    for level in range(Factory.COUNT):
        var chapter: int = Chapters.chapter_of(level)
        counts[chapter] = int(counts.get(chapter, 0)) + 1
        var position: int = Chapters.position_in_chapter(level)
        expect(position >= 1 and position <= 10, "position in chapter is 1..10 at level %d" % level)
    expect(counts.size() == 6, "every chapter has boards")
    for chapter in counts:
        expect(counts[chapter] == 10, "chapter %d has exactly 10 boards" % chapter)
    var heading: String = Chapters.heading(13)
    expect(heading.contains("Chapter 2"), "heading names chapter 2")
    expect(heading.contains("board 4 of 10"), "heading gives position 4 of 10")
    var first: String = Chapters.milestone(10, 11)
    expect(first.contains("Harbor Mornings") and first.contains("Lantern Streets"),
        "first milestone names both chapters")
    expect(Chapters.milestone(5, 6) == "", "no milestone between multiples of ten")
    expect(Chapters.milestone(11, 11) == "", "no milestone when nothing unlocked")
    var fifth: String = Chapters.milestone(50, 51)
    expect(fifth.contains("Ridge and Ferry"), "fifth milestone names Ridge and Ferry")
    expect(not Chapters.final_message().is_empty(), "final message is non-empty")
    expect(not Chapters.final_message().contains("!"), "final message has no exclamation")
    print("Kakuro chapters: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)

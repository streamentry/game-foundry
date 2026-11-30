using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261130-2001 idea 2: every village choice makes a different next board. For each
/// reactive chapter (1 to Count-1) and each pair of the three choices, the two boards must differ
/// in anchored cell, start rotations or layout. Measured counts are pinned: the current catalog has
/// no identical pair, and the anchor cell and layout sometimes match, so start rotations are the
/// reliable difference. Every board must have exactly one solution. Pure and deterministic.
/// </summary>
internal static class ChoiceChangesBoardTests
{
    private static int assertions;

    // Measured on the 11 reactive chapters (1..10 of 0..Count-1 minus chapter 0): 33 pairs.
    private const int ExpectedChapters = 11;
    private const int ExpectedPairs = 33;
    private const int ExpectedIdenticalPairs = 0;
    private const int ExpectedAnchorDifferPairs = 30;
    private const int ExpectedInitialDifferPairs = 33;
    private const int ExpectedLayoutDifferPairs = 32;
    // Finding (not fixed): catalog index 3, ShadeTree vs Flowers, share layout and protected cell, so with
    // one unique solution they are the same puzzle; only the starting turns differ. The choice changes the
    // shuffle there, not the puzzle. Changing it alters saved and matched-control boards (founder call).
    private const int ExpectedSamePuzzlePairs = 1;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("ChoiceChangesBoardTests failed: " + message);
    }

    private static string LayoutOf(Puzzle puzzle)
    {
        char[] layout = new char[puzzle.CellCount];
        for (int i = 0; i < layout.Length; i++)
            layout[i] = puzzle.Kinds[i] == PipeKind.End ? 'E' :
                puzzle.Kinds[i] == PipeKind.Straight ? 'I' : 'L';
        return new string(layout);
    }

    private static bool SameInitial(Puzzle a, Puzzle b)
    {
        for (int i = 0; i < a.CellCount; i++)
            if (a.Initial[i] != b.Initial[i]) return false;
        return true;
    }

    public static int Run()
    {
        VillageChoice[] choices = { VillageChoice.ShadeTree, VillageChoice.Bridge, VillageChoice.Flowers };
        int chapters = 0, pairs = 0, identical = 0, samePuzzle = 0, anchorDiffer = 0, initialDiffer = 0, layoutDiffer = 0;

        for (int chapter = 1; chapter < PuzzleCatalog.Count; chapter++)
        {
            chapters++;
            Puzzle[] boards = new Puzzle[choices.Length];
            for (int c = 0; c < choices.Length; c++)
            {
                boards[c] = ReactiveWatercourses.ForChapter(chapter,
                    ReactiveWatercourses.VariantAfterChoice(choices[c]));
                string id = "chapter " + chapter + " choice " + choices[c];
                Expect(PipeRules.CountSolutions(boards[c], 2) == 1, id + " must have exactly one solution");
                Expect(PipeRules.IsComplete(boards[c], boards[c].Solution), id + " solution must be complete");
            }

            for (int a = 0; a < choices.Length; a++)
            {
                for (int b = a + 1; b < choices.Length; b++)
                {
                    pairs++;
                    bool anchorDiffers = boards[a].AnchoredTile != boards[b].AnchoredTile;
                    bool initialDiffers = !SameInitial(boards[a], boards[b]);
                    bool layoutDiffers = LayoutOf(boards[a]) != LayoutOf(boards[b]);
                    if (anchorDiffers) anchorDiffer++;
                    if (initialDiffers) initialDiffer++;
                    if (layoutDiffers) layoutDiffer++;
                    if (!anchorDiffers && !layoutDiffers) samePuzzle++;
                    bool differs = anchorDiffers || initialDiffers || layoutDiffers;
                    if (!differs) identical++;
                    Expect(differs || identical <= ExpectedIdenticalPairs,
                        "chapter " + chapter + " " + choices[a] + " and " + choices[b] + " must differ");
                }
            }
        }

        Expect(chapters == ExpectedChapters, "reactive chapter count changed to " + chapters);
        Expect(pairs == ExpectedPairs, "pair count changed to " + pairs);
        Expect(identical == ExpectedIdenticalPairs, "identical pair count changed to " + identical);
        Expect(anchorDiffer == ExpectedAnchorDifferPairs, "anchor-differing pair count changed to " + anchorDiffer);
        Expect(initialDiffer == ExpectedInitialDifferPairs, "initial-differing pair count changed to " + initialDiffer);
        Expect(layoutDiffer == ExpectedLayoutDifferPairs, "layout-differing pair count changed to " + layoutDiffer);
        Expect(samePuzzle == ExpectedSamePuzzlePairs, "same-puzzle pair count changed to " + samePuzzle);
        return assertions;
    }
}

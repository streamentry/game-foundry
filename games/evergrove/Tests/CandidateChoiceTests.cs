using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261205-0101 idea 1: would the pending pin rule (CandidateBoard) end the one choice pair
/// that changes only the shuffle? Measure only; nothing is wired into play. For each reactive chapter
/// (1 to Count-1) and each pair of the three choices, the candidate boards must keep a unique solution
/// and count how often a pair is the same puzzle (same layout and same protected cell). ForChapter
/// counts are measured alongside for comparison. Pure and deterministic.
/// </summary>
internal static class CandidateChoiceTests
{
    private static int assertions;

    // Measured on the 11 reactive chapters (1 to Count-1): 33 pairs. CandidateBoard leaves one
    // same-puzzle pair, at chapter index 3 (ForChapter also has exactly one same-puzzle pair; the
    // choices were not re-identified here). So the pending pin rule does not end that shuffle-only
    // choice pair. Its anchor differs in 31 pairs (ForChapter: 30). Nothing is wired.
    private const int ExpectedChapters = 11;
    private const int ExpectedPairs = 33;
    private const int ExpectedCandidateSamePuzzlePairs = 1;
    private const int ExpectedCandidateAnchorDifferPairs = 31;
    private const int ExpectedForChapterSamePuzzlePairs = 1;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("CandidateChoiceTests failed: " + message);
    }

    private static string LayoutOf(Puzzle puzzle)
    {
        char[] layout = new char[puzzle.CellCount];
        for (int i = 0; i < layout.Length; i++)
            layout[i] = puzzle.Kinds[i] == PipeKind.End ? 'E' :
                puzzle.Kinds[i] == PipeKind.Straight ? 'I' : 'L';
        return new string(layout);
    }

    public static int Run()
    {
        VillageChoice[] choices = { VillageChoice.ShadeTree, VillageChoice.Bridge, VillageChoice.Flowers };
        int chapters = 0, pairs = 0;
        int candidateSame = 0, candidateAnchorDiffer = 0;
        int forSame = 0;

        for (int chapter = 1; chapter < PuzzleCatalog.Count; chapter++)
        {
            chapters++;
            Puzzle[] candidate = new Puzzle[choices.Length];
            Puzzle[] production = new Puzzle[choices.Length];
            for (int c = 0; c < choices.Length; c++)
            {
                int variant = ReactiveWatercourses.VariantAfterChoice(choices[c]);
                candidate[c] = ReactiveWatercourses.CandidateBoard(chapter, variant);
                production[c] = ReactiveWatercourses.ForChapter(chapter, variant);
                string id = "chapter " + chapter + " choice " + choices[c];
                Expect(PipeRules.CountSolutions(candidate[c], 2) == 1, id + " candidate must have exactly one solution");
                Expect(PipeRules.IsComplete(candidate[c], candidate[c].Solution), id + " candidate solution must be complete");
            }

            for (int a = 0; a < choices.Length; a++)
            {
                for (int b = a + 1; b < choices.Length; b++)
                {
                    pairs++;
                    bool anchorDiffers = candidate[a].AnchoredTile != candidate[b].AnchoredTile;
                    if (anchorDiffers) candidateAnchorDiffer++;
                    bool candidateSamePuzzle = !anchorDiffers && LayoutOf(candidate[a]) == LayoutOf(candidate[b]);
                    if (candidateSamePuzzle) candidateSame++;

                    bool forAnchorDiffers = production[a].AnchoredTile != production[b].AnchoredTile;
                    if (!forAnchorDiffers && LayoutOf(production[a]) == LayoutOf(production[b])) forSame++;
                }
            }
        }

        Expect(chapters == ExpectedChapters, "reactive chapter count changed to " + chapters);
        Expect(pairs == ExpectedPairs, "pair count changed to " + pairs);
        Expect(candidateSame == ExpectedCandidateSamePuzzlePairs,
            "candidate same-puzzle pair count changed to " + candidateSame);
        Expect(candidateAnchorDiffer == ExpectedCandidateAnchorDifferPairs,
            "candidate anchor-differing pair count changed to " + candidateAnchorDiffer);
        Expect(forSame == ExpectedForChapterSamePuzzlePairs,
            "ForChapter same-puzzle pair count changed to " + forSame);
        return assertions;
    }
}

using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261210-0101, idea 1: the opening board always has work to do. Measures, for all 12 base boards
/// and 33 rotated variants, how much of each board is already laid and how far the stream runs on the first
/// frame. Changes no board. Observed: 3x3 base boards open with 3-5 of 9 tiles already turned right; 4x4 open
/// with none.
/// </summary>
internal static class OpeningWorkTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("OpeningWorkTests failed: " + message);
    }

    /// <summary>Tiles whose starting rotation differs from the solution, compared modulo the tile's orientations.</summary>
    private static int CountMisaligned(Puzzle puzzle)
    {
        int misaligned = 0;
        for (int i = 0; i < puzzle.CellCount; i++)
        {
            int n = PipeRules.OrientationCount(puzzle.Kinds[i]);
            int diff = puzzle.Initial[i] - puzzle.Solution[i];
            if (((diff % n) + n) % n != 0) misaligned++;
        }
        return misaligned;
    }

    private static void CheckPresentation(Puzzle p, int chapter, int variant)
    {
        int[] initial = (int[])p.Initial.Clone();

        Expect(!PipeRules.IsComplete(p, initial), p.Name + " chapter " + chapter + " variant " + variant + " starts complete");

        int misaligned = CountMisaligned(p);
        Expect(misaligned >= 1, p.Name + " chapter " + chapter + " variant " + variant + " has no misaligned tile");

        int connected = PipeRules.Inspect(p, initial).ConnectedCount;
        if (p.Size == 4)
        {
            Expect(connected * 2 < p.CellCount,
                p.Name + " chapter " + chapter + " variant " + variant + " has " + connected + " of " + p.CellCount + " connected at start");
        }

        Console.WriteLine($"OpeningWorkTests {p.Name} c{chapter} v{variant}: {misaligned}/{p.CellCount} misaligned, {connected} connected at start");
    }

    public static int Run()
    {
        assertions = 0;
        for (int chapter = 0; chapter < PuzzleCatalog.Count; chapter++)
        {
            int maxVariant = chapter == 0 ? 0 : 3;
            for (int variant = 0; variant <= maxVariant; variant++)
            {
                Puzzle p = ReactiveWatercourses.ForChapter(chapter, variant);
                CheckPresentation(p, chapter, variant);
            }
        }
        return assertions;
    }
}

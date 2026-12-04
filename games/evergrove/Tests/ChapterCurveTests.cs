using System;
using Evergrove.Core;

/// <summary>
/// Pins the work curve of the twelve base stream boards. StepBacks is checked on hand-built
/// rungs, the base table is pinned to the measured values, and the variant measures are recorded.
/// </summary>
internal static class ChapterCurveTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("ChapterCurveTests failed: " + message);
    }

    // Measured on the base boards (variant 0). Size, Turnable (= cells, every tile can turn
    // with the landmark ignored), Misaligned, MinTaps. Computed from the authored fixtures.
    private static readonly int[] ExpectedSize = { 3, 3, 3, 3, 3, 3, 4, 4, 4, 4, 4, 4 };
    private static readonly int[] ExpectedTurnable = { 9, 9, 9, 9, 9, 9, 16, 16, 16, 16, 16, 16 };
    private static readonly int[] ExpectedMisaligned = { 4, 5, 5, 4, 5, 6, 16, 16, 16, 16, 16, 16 };
    private static readonly int[] ExpectedMinTaps = { 6, 6, 6, 6, 8, 9, 27, 24, 28, 22, 28, 24 };

    public static int Run()
    {
        assertions = 0;
        CheckStepBacksByHand();
        CheckBaseDeterministic();
        CheckBasePinned();
        CheckMinTapsMatchDiagnostics();
        CheckStepBacksOnBase();
        CheckVariants();
        return assertions;
    }

    private static ChapterCurve.Rung R(int size, int turnable, int misaligned)
    {
        return new ChapterCurve.Rung(0, size, turnable, misaligned, 0, 0);
    }

    private static void CheckStepBacksByHand()
    {
        int[] none = ChapterCurve.StepBacks(new[] { R(3, 9, 2), R(3, 9, 3), R(4, 16, 4), R(4, 16, 5) });
        Expect(none.Length == 0, "a growing list has no step-backs");

        int[] one = ChapterCurve.StepBacks(new[] { R(3, 9, 1), R(3, 9, 2), R(4, 16, 3), R(3, 8, 2) });
        Expect(one.Length == 1 && one[0] == 3, "a dip on all three measures is reported at its index");

        int[] atTwo = ChapterCurve.StepBacks(new[] { R(3, 9, 2), R(3, 9, 3), R(3, 8, 2) });
        Expect(atTwo.Length == 1 && atTwo[0] == 2, "a dip at index 2 is reported");

        int[] sizeAndTurnable = ChapterCurve.StepBacks(new[] { R(3, 9, 2), R(3, 9, 3), R(4, 16, 4), R(3, 8, 5) });
        Expect(sizeAndTurnable.Length == 0, "a dip on only size and turnable is not reported");

        int[] equalTurnable = ChapterCurve.StepBacks(new[] { R(3, 9, 2), R(3, 9, 3), R(3, 9, 2) });
        Expect(equalTurnable.Length == 0, "equal turnable is not a step-back even with fewer misaligned");

        int[] onlyTwo = ChapterCurve.StepBacks(new[] { R(3, 9, 5), R(3, 8, 1) });
        Expect(onlyTwo.Length == 0, "index 1 is never reported");

        Expect(ChapterCurve.StepBacks(new ChapterCurve.Rung[0]).Length == 0, "an empty list has no step-backs");
        bool rejected = false;
        try { ChapterCurve.StepBacks(null); }
        catch (ArgumentNullException) { rejected = true; }
        Expect(rejected, "null rungs are rejected");
    }

    private static void CheckBaseDeterministic()
    {
        ChapterCurve.Rung[] first = ChapterCurve.Base();
        ChapterCurve.Rung[] second = ChapterCurve.Base();
        Expect(first.Length == 12 && PuzzleCatalog.Count == 12, "the base curve has twelve rungs");
        for (int i = 0; i < first.Length; i++)
        {
            Expect(first[i].Chapter == i + 1, "rung chapters are 1-based stream numbers in order");
            Expect(first[i].Size == second[i].Size && first[i].Turnable == second[i].Turnable &&
                   first[i].Misaligned == second[i].Misaligned && first[i].MinTaps == second[i].MinTaps &&
                   first[i].Forced == second[i].Forced,
                "two base curves are equal");
        }
    }

    private static void CheckBasePinned()
    {
        ChapterCurve.Rung[] rungs = ChapterCurve.Base();
        Console.WriteLine("ChapterCurve base rungs (chapter, size, turnable, misaligned, minTaps, forced):");
        for (int i = 0; i < rungs.Length; i++)
        {
            ChapterCurve.Rung r = rungs[i];
            Console.WriteLine("  " + r.Chapter + ", " + r.Size + ", " + r.Turnable + ", " +
                r.Misaligned + ", " + r.MinTaps + ", " + r.Forced);
            Expect(r.Size == ExpectedSize[i], "base size is pinned");
            Expect(r.Turnable == ExpectedTurnable[i], "base turnable count is pinned");
            Expect(r.Misaligned == ExpectedMisaligned[i], "base misaligned count is pinned");
            Expect(r.MinTaps == ExpectedMinTaps[i], "base minimum taps is pinned");
        }
    }

    private static void CheckMinTapsMatchDiagnostics()
    {
        ChapterCurve.Rung[] rungs = ChapterCurve.Base();
        for (int c = 0; c < rungs.Length; c++)
        {
            PuzzleProfile profile = PuzzleDiagnostics.Analyze(c, 0);
            Expect(rungs[c].MinTaps == profile.minimumClockwiseTaps, "MinTaps equals the diagnostics taps");
            Expect(rungs[c].Misaligned == profile.initiallyMisalignedTiles, "Misaligned equals the diagnostics count");
            Expect(rungs[c].Size == PuzzleCatalog.Get(c).Size, "Size equals the catalogue board size");
        }
    }

    private static void CheckStepBacksOnBase()
    {
        int[] steps = ChapterCurve.StepBacks(ChapterCurve.Base());
        int[] remaining = new int[steps.Length];
        int kept = 0;
        for (int i = 0; i < steps.Length; i++)
        {
            bool rested = false;
            foreach (int rest in ChapterCurve.IntendedRests)
                if (rest == steps[i]) rested = true;
            if (!rested) remaining[kept++] = steps[i];
        }
        Console.WriteLine("ChapterCurve step-backs on base: " + steps.Length +
            ", after intended rests: " + kept);
        Expect(kept == 0, "no base chapter steps back without an intended rest");
    }

    private static void CheckVariants()
    {
        ChapterCurve.Rung[] baseRungs = ChapterCurve.Base();
        int differentMisaligned = 0;
        Console.WriteLine("ChapterCurve variants (chapter, variant, turnable same as base, misaligned, base misaligned):");
        for (int c = 1; c < baseRungs.Length; c++)
        {
            for (int v = 1; v <= 3; v++)
            {
                ChapterCurve.Rung rung = ChapterCurve.Measure(c, v);
                Expect(rung.Size == baseRungs[c].Size, "a variant keeps the base board size");
                Expect(rung.Turnable == baseRungs[c].Turnable, "a variant has the base turnable count");
                Expect(rung.Misaligned >= 0 && rung.Misaligned <= rung.Size * rung.Size,
                    "variant misaligned count is within the board");
                if (rung.Misaligned != baseRungs[c].Misaligned) differentMisaligned++;
                Console.WriteLine("  " + rung.Chapter + ", " + v + ", " +
                    (rung.Turnable == baseRungs[c].Turnable) + ", " + rung.Misaligned + ", " +
                    baseRungs[c].Misaligned);
            }
        }
        Console.WriteLine("ChapterCurve variants with a different misaligned count: " + differentMisaligned);

        bool rejected = false;
        try { ChapterCurve.Measure(0, 1); }
        catch (ArgumentOutOfRangeException) { rejected = true; }
        Expect(rejected, "the opener has no variants");
    }
}

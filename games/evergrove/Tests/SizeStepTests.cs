using System;
using System.Globalization;
using Evergrove.Core;

// Vision run 20261201-0401, idea 1: every "Size" step is really bigger. The hard-coded table in
// DifficultyChoice must match a fresh measurement over seeds 1..200 for all 12 kinds, ChooserLabel
// must follow the rule, and water reports its tiles out of place per tier.
internal static class SizeStepTests
{
    private static int assertions;
    private const int Seeds = 200;

    private static readonly PuzzleKind[] AllKinds = (PuzzleKind[])Enum.GetValues(typeof(PuzzleKind));

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("SizeStepTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        Expect(AllKinds.Length == 12, "twelve puzzle kinds");

        var means = new double[AllKinds.Length][];
        var grows = new bool[AllKinds.Length];
        for (int k = 0; k < AllKinds.Length; k++)
        {
            PuzzleKind kind = AllKinds[k];
            // A logic kind is labelled by leaves, never by size, so its measured size-growth is false.
            if (DifficultyChoice.MeasuresLogic(kind)) continue;
            means[k] = MeanSizes(kind);
            grows[k] = means[k][1] > means[k][0] && means[k][2] > means[k][1];
            Console.WriteLine(kind.ToString() + ": mean size tier 0 "
                + Format(means[k][0]) + ", tier 1 " + Format(means[k][1]) + ", tier 2 " + Format(means[k][2])
                + (grows[k] ? " (grows)" : " (does not grow)"));
        }

        for (int k = 0; k < AllKinds.Length; k++)
        {
            PuzzleKind kind = AllKinds[k];
            Expect(DifficultyChoice.SizeGrowsAtEveryLevel(kind) == grows[k],
                "hard-coded table matches measurement for " + kind);
        }

        Expect(!DifficultyChoice.SizeGrowsAtEveryLevel(PuzzleKind.Water), "water does not grow at every level");
        Expect(DifficultyChoice.ChooserLabel(PuzzleKind.Water) == "Level", "water is labelled Level");

        for (int k = 0; k < AllKinds.Length; k++)
        {
            PuzzleKind kind = AllKinds[k];
            string expected = DifficultyChoice.MeasuresLogic(kind) ? "Leaves" : (grows[k] ? "Size" : "Level");
            Expect(DifficultyChoice.ChooserLabel(kind) == expected, "ChooserLabel follows the rule for " + kind);
        }

        Deterministic();
        WaterTilesOutOfPlace();
        return assertions;
    }

    // Mean board size at tiers 0, 1 and 2 over seeds 1..200.
    private static double[] MeanSizes(PuzzleKind kind)
    {
        var means = new double[TreePuzzles.Tiers];
        for (int tier = 0; tier < TreePuzzles.Tiers; tier++)
        {
            long sum = 0;
            for (int seed = 1; seed <= Seeds; seed++) sum += DifficultyChoice.SizeOf(kind, seed, tier);
            means[tier] = (double)sum / Seeds;
        }
        return means;
    }

    // The same answers come back from a second call, for the constant table and for sizes.
    private static void Deterministic()
    {
        foreach (PuzzleKind kind in AllKinds)
        {
            Expect(DifficultyChoice.SizeGrowsAtEveryLevel(kind) == DifficultyChoice.SizeGrowsAtEveryLevel(kind),
                "size growth is repeatable for " + kind);
            Expect(DifficultyChoice.ChooserLabel(kind) == DifficultyChoice.ChooserLabel(kind),
                "chooser label is repeatable for " + kind);
            if (DifficultyChoice.MeasuresLogic(kind)) continue;
            for (int seed = 1; seed <= 20; seed++)
                for (int tier = 0; tier < TreePuzzles.Tiers; tier++)
                    Expect(DifficultyChoice.SizeOf(kind, seed, tier) == DifficultyChoice.SizeOf(kind, seed, tier),
                        "size is repeatable for " + kind + " seed " + seed + " tier " + tier);
        }
    }

    // Water's tiles out of place (cells whose start rotation differs from the solution), per tier.
    private static void WaterTilesOutOfPlace()
    {
        var means = new double[TreePuzzles.Tiers];
        for (int tier = 0; tier < TreePuzzles.Tiers; tier++)
        {
            long sum = 0;
            for (int seed = 1; seed <= Seeds; seed++)
            {
                Puzzle puzzle = TreePuzzles.For(seed, tier);
                for (int i = 0; i < puzzle.Initial.Length; i++)
                    if (puzzle.Initial[i] != puzzle.Solution[i]) sum++;
            }
            means[tier] = (double)sum / Seeds;
        }
        Console.WriteLine("Water tiles out of place, mean per tier: tier 0 " + Format(means[0])
            + ", tier 1 " + Format(means[1]) + ", tier 2 " + Format(means[2]));
        Expect(means[2] > means[1] && means[1] > means[0], "water tiles out of place rise with tier");
    }

    private static string Format(double value)
    {
        return value.ToString("0.###", CultureInfo.InvariantCulture);
    }
}

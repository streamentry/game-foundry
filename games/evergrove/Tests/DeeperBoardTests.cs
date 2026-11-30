using System;
using System.Globalization;
using Evergrove.Core;

/// <summary>
/// Vision run 20261201-0401 idea 5: the weekly "deeper board" really is deeper. For every kind with
/// WeeklyBoard.HasWeekly, over gardens 1..3 and ISO weeks 1..52 of 2026, each weekly seed is measured
/// at tier 0, tier 1 and WeeklyBoard.Tier using that same seed. The primary measure (leaves for logic
/// kinds, tiles out of place for Water, size otherwise) must average strictly higher at the weekly
/// tier than at tier 0, and not below tier 1.
/// Runtime: about 6.4 s measured on the Release build (slightly over the ~5 s target). The cost is the
/// logic generators (Sudoku, Sums, Doorstep), each built once for SizeOf and again for LeavesOf per
/// seed and tier. No seeds are capped, so the full 156 boards per kind are checked; capping would
/// trade coverage for time and is left to the owner.
/// </summary>
internal static class DeeperBoardTests
{
    private static readonly int[] Gardens = { 1, 2, 3 };
    private const int Year = 2026;
    private const int Weeks = 52;

    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("DeeperBoardTests failed: " + message);
    }

    public static int Run()
    {
        Expect(WeeklyBoard.Tier == TreePuzzles.Tiers - 1, "weekly boards are dealt at the deepest tier");
        Expect(WeeklyBoard.Tier == DifficultyChoice.TierFor(PuzzleKind.Sudoku, DifficultyChoice.Levels),
            "the deepest level deals the weekly tier");

        int kinds = 0;
        foreach (PuzzleKind kind in Enum.GetValues(typeof(PuzzleKind)))
        {
            if (!WeeklyBoard.HasWeekly(kind)) continue;
            kinds++;
            CheckKind(kind);
        }
        Expect(kinds == 6, "six kinds offer weekly boards");

        // Printed, not asserted: a player who chose level 3 already has the weekly tier.
        Console.WriteLine("Deeper boards: a player who chose level " + DifficultyChoice.LevelOfTier(WeeklyBoard.Tier)
            + " (tier " + WeeklyBoard.Tier + ") already gets the weekly board at the same tier.");
        return assertions;
    }

    // ---- measures ------------------------------------------------------------------------

    // Tiles out of place for Water: cells whose initial tile differs from the solved tile.
    private static int TilesOutOfPlace(int seed, int tier)
    {
        Puzzle board = TreePuzzles.For(seed, tier);
        int count = 0;
        for (int i = 0; i < board.Initial.Length; i++)
            if (board.Initial[i] != board.Solution[i]) count++;
        return count;
    }

    private static void CheckKind(PuzzleKind kind)
    {
        bool logic = DifficultyChoice.MeasuresLogic(kind);
        bool water = kind == PuzzleKind.Water;
        int weekly = WeeklyBoard.Tier;
        int[] tiers = { 0, 1, weekly };

        var size = new long[3];
        var leaves = new long[3];
        var outOfPlace = new long[3];
        int boards = 0;

        foreach (int garden in Gardens)
        {
            for (int week = 1; week <= Weeks; week++)
            {
                int seed = WeeklyBoard.SeedFor(garden, kind, WeeklyBoard.Week(Year, week));
                boards++;
                for (int t = 0; t < tiers.Length; t++)
                {
                    size[t] += DifficultyChoice.SizeOf(kind, seed, tiers[t]);
                    if (logic) leaves[t] += DifficultyChoice.LeavesOf(kind, seed, tiers[t]);
                    if (water) outOfPlace[t] += TilesOutOfPlace(seed, tiers[t]);
                }
            }
        }

        double[] sizeMean = Means(size, boards);
        double[] leavesMean = Means(leaves, boards);
        double[] outMean = Means(outOfPlace, boards);

        string line = "Deeper boards " + kind + " (" + boards + " boards): size t0/t1/weekly = "
            + Fmt(sizeMean);
        if (logic) line += ", leaves = " + Fmt(leavesMean);
        if (water) line += ", tiles out of place = " + Fmt(outMean);
        Console.WriteLine(line);

        double[] primary = logic ? leavesMean : water ? outMean : sizeMean;
        string name = logic ? "leaves" : water ? "tiles out of place" : "size";
        Expect(primary[2] > primary[0],
            kind + " weekly " + name + " mean " + Fmt1(primary[2]) + " is above tier 0 mean " + Fmt1(primary[0]));
        Expect(primary[2] >= primary[1],
            kind + " weekly " + name + " mean " + Fmt1(primary[2]) + " is not below tier 1 mean " + Fmt1(primary[1]));
    }

    private static double[] Means(long[] sums, int count)
    {
        var means = new double[sums.Length];
        for (int i = 0; i < sums.Length; i++) means[i] = (double)sums[i] / count;
        return means;
    }

    private static string Fmt(double[] values)
    {
        return Fmt1(values[0]) + " / " + Fmt1(values[1]) + " / " + Fmt1(values[2]);
    }

    private static string Fmt1(double value)
    {
        return value.ToString("F2", CultureInfo.InvariantCulture);
    }
}
